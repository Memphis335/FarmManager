import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/domain/domain_enums.dart';
import '../domain/assignment_review.dart';
import '../domain/proof_object_path.dart';
import '../data/models/task_assignment_model.dart';
import '../data/models/task_completion_model.dart';
import '../data/models/task_model.dart';

class TaskRepository {
  TaskRepository(SupabaseClient client, {Uuid? uuid})
    : _client = client,
      _uuid = uuid ?? const Uuid();

  /// Network methods are overridden in tests. They never touch a client.
  @visibleForTesting
  TaskRepository.forTest({Uuid? uuid})
    : _client = null,
      _uuid = uuid ?? const Uuid();

  final SupabaseClient? _client;
  final Uuid _uuid;

  static const _taskSelect = '*, task_assignments(*)';

  SupabaseClient get _db {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase client is not configured');
    }
    return client;
  }

  Future<List<TaskModel>> fetchTasksForBusiness(String businessId) async {
    final rows = await _db
        .from('tasks')
        .select(_taskSelect)
        .eq('business_id', businessId)
        .order('due_date');
    final tasks = rows
        .map((e) => TaskModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return _hydrateAssigneeProfiles(tasks);
  }

  Future<List<TaskModel>> _hydrateAssigneeProfiles(
    List<TaskModel> tasks,
  ) async {
    final ids = {for (final t in tasks) ...t.assigneeIds};
    if (ids.isEmpty) return tasks;
    final profiles = await _db
        .from('users_profiles')
        .select('id, full_name, avatar_url')
        .inFilter('id', ids.toList());
    final byId = {
      for (final row in profiles)
        row['id'] as String: Map<String, dynamic>.from(row),
    };
    return [
      for (final task in tasks)
        task.copyWith(
          assignments: [
            for (final a in task.assignments)
              a.copyWith(
                employeeName: byId[a.employeeId]?['full_name'] as String?,
                employeeAvatarUrl: byId[a.employeeId]?['avatar_url'] as String?,
              ),
          ],
        ),
    ];
  }

  Future<TaskModel> insertTask(
    TaskModel task, {
    List<String> assigneeIds = const [],
  }) async {
    final payload = task.toJson()
      ..remove('id')
      ..remove('created_at')
      ..remove('updated_at')
      ..remove('cancelled_at');
    final ids = assigneeIds.isNotEmpty
        ? assigneeIds
        : (task.assigneeIds.isNotEmpty
              ? task.assigneeIds
              : [if (task.assigneeId != null) task.assigneeId!]);
    payload['assignee_id'] = ids.isEmpty ? null : ids.first;
    if (task.id.isEmpty) {
      payload['id'] = _uuid.v4();
    } else {
      payload['id'] = task.id;
    }
    final row = await _db.from('tasks').insert(payload).select().single();
    final created = TaskModel.fromJson(Map<String, dynamic>.from(row));
    await replaceAssignees(created.id, ids);
    try {
      await _db.rpc(
        'record_audit',
        params: {
          'p_business_id': created.businessId,
          'p_task_id': created.id,
          'p_assignment_id': null,
          'p_event': 'task_created',
          'p_previous': null,
          'p_new': {'title': created.title, 'assignees': ids},
        },
      );
      for (final employeeId in ids) {
        await _db.rpc(
          'notify_user',
          params: {
            'p_business_id': created.businessId,
            'p_user_id': employeeId,
            'p_task_id': created.id,
            'p_assignment_id': null,
            'p_title': 'New task assigned',
            'p_body': created.title,
            'p_event_key': 'task-assigned-${created.id}-$employeeId',
            'p_type': 'task_assigned',
            'p_payload': {'title': created.title},
          },
        );
      }
    } catch (_) {
      // Audit/notify RPCs must not block task creation.
    }
    return await fetchTaskById(created.id) ?? created;
  }

  Future<void> replaceAssignees(String taskId, List<String> employeeIds) async {
    await _db.from('task_assignments').delete().eq('task_id', taskId);
    if (employeeIds.isEmpty) return;
    await _db.from('task_assignments').insert([
      for (final id in employeeIds)
        {'id': _uuid.v4(), 'task_id': taskId, 'employee_id': id},
    ]);
    await _db
        .from('tasks')
        .update({'assignee_id': employeeIds.first})
        .eq('id', taskId);
  }

  Future<List<TaskModel>> insertTaskInstances(List<TaskModel> instances) async {
    if (instances.isEmpty) return [];
    final created = <TaskModel>[];
    for (final task in instances) {
      created.add(await insertTask(task, assigneeIds: task.assigneeIds));
    }
    return created;
  }

  Future<TaskCompletionModel> insertCompletion(
    TaskCompletionModel completion,
  ) async {
    final payload = completion.toJson()..remove('id');
    if (completion.id.isEmpty) {
      payload['id'] = _uuid.v4();
    } else {
      payload['id'] = completion.id;
    }
    if (completion.assignmentId == null) {
      final assignment = await _db
          .from('task_assignments')
          .select('id')
          .eq('task_id', completion.taskId)
          .eq('employee_id', completion.completedBy)
          .maybeSingle();
      if (assignment != null) {
        payload['assignment_id'] = assignment['id'];
      }
    }
    final row = await _db
        .from('task_completions')
        .insert(payload)
        .select()
        .single();
    final saved = TaskCompletionModel.fromJson(Map<String, dynamic>.from(row));
    final assignmentId =
        saved.assignmentId ?? payload['assignment_id'] as String?;
    if (assignmentId != null) {
      final task = await fetchTaskById(saved.taskId);
      final nextStatus = statusAfterProofSubmit(
        requiresApproval: task?.requiresApproval ?? false,
      );
      await _db
          .from('task_assignments')
          .update({
            'status': nextStatus.toJson(),
            'rejection_reason': null,
            'completed_at': nextStatus == AssignmentStatus.completed
                ? saved.completedAt.toIso8601String()
                : null,
          })
          .eq('id', assignmentId);
    }
    return saved;
  }

  /// Owners and managers move a submitted assignment to completed or rejected.
  ///
  /// The database trigger records the audit event and notifies the employee.
  Future<TaskAssignmentModel> reviewAssignment({
    required String assignmentId,
    required AssignmentStatus decision,
    String? rejectionReason,
  }) async {
    final params = reviewAssignmentParams(
      assignmentId: assignmentId,
      decision: decision,
      rejectionReason: rejectionReason,
    );
    final raw = await _db.rpc('review_assignment', params: params);
    if (raw is! Map) {
      throw StateError('review_assignment returned no assignment');
    }
    return TaskAssignmentModel.fromJson(Map<String, dynamic>.from(raw));
  }

  /// Signed URL for a stored object path or a legacy public URL.
  ///
  /// Returns null when there is no object or the device cannot reach Storage.
  Future<String?> signedProofUrl(
    String? stored, {
    int expiresInSeconds = 3600,
  }) async {
    final key = ProofObjectPath.keyFromStored(stored);
    if (key == null) return null;
    try {
      final signed = await _db.storage
          .from(AppConstants.taskProofsBucket)
          .createSignedUrl(key, expiresInSeconds);
      if (signed.isEmpty) return null;
      return signed;
    } catch (_) {
      return null;
    }
  }

  Future<List<TaskCompletionModel>> fetchPendingCompletions() async {
    final rows = await _db
        .from('task_completions')
        .select()
        .eq('sync_status', 'pending');
    return rows
        .map((e) => TaskCompletionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> markCompletionSynced(String completionId) async {
    await _db
        .from('task_completions')
        .update({'sync_status': 'synced'})
        .eq('id', completionId);
  }

  Future<TaskModel?> fetchTaskById(String taskId) async {
    final row = await _db
        .from('tasks')
        .select(_taskSelect)
        .eq('id', taskId)
        .maybeSingle();
    if (row == null) return null;
    final hydrated = await _hydrateAssigneeProfiles([
      TaskModel.fromJson(Map<String, dynamic>.from(row)),
    ]);
    return hydrated.first;
  }

  Future<List<TaskCompletionModel>> fetchCompletionsForBusiness(
    String businessId,
  ) async {
    final tasks = await fetchTasksForBusiness(businessId);
    if (tasks.isEmpty) return [];
    final taskIds = tasks.map((t) => t.id).toList();
    final rows = await _db
        .from('task_completions')
        .select()
        .inFilter('task_id', taskIds)
        .order('completed_at', ascending: false);
    return rows
        .map((e) => TaskCompletionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<TaskCompletionModel>> fetchCompletionsForTask(
    String taskId,
  ) async {
    final rows = await _db
        .from('task_completions')
        .select()
        .eq('task_id', taskId)
        .order('completed_at', ascending: false);
    return rows
        .map((e) => TaskCompletionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Review decisions go through [reviewAssignment]. Other statuses update
  /// the assignment row directly.
  Future<void> setAssignmentStatus({
    required String assignmentId,
    required String status,
    String? rejectionReason,
  }) async {
    final parsed = AssignmentStatus.fromJson(status);
    if (parsed == AssignmentStatus.completed ||
        parsed == AssignmentStatus.rejected) {
      await reviewAssignment(
        assignmentId: assignmentId,
        decision: parsed,
        rejectionReason: rejectionReason,
      );
      return;
    }
    await _db
        .from('task_assignments')
        .update({'status': status, 'rejection_reason': ?rejectionReason})
        .eq('id', assignmentId);
  }
}
