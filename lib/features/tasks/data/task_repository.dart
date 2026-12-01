import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../data/models/task_completion_model.dart';
import '../data/models/task_model.dart';

class TaskRepository {
  TaskRepository(this._client, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final SupabaseClient _client;
  final Uuid _uuid;

  static const _taskSelect = '*, task_assignments(*)';

  Future<List<TaskModel>> fetchTasksForBusiness(String businessId) async {
    final rows = await _client
        .from('tasks')
        .select(_taskSelect)
        .eq('business_id', businessId)
        .order('due_date');
    final tasks = rows
        .map((e) => TaskModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return _hydrateAssigneeProfiles(tasks);
  }

  Future<List<TaskModel>> _hydrateAssigneeProfiles(List<TaskModel> tasks) async {
    final ids = {
      for (final t in tasks) ...t.assigneeIds,
    };
    if (ids.isEmpty) return tasks;
    final profiles = await _client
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
            : [
                if (task.assigneeId != null) task.assigneeId!,
              ]);
    payload['assignee_id'] = ids.isEmpty ? null : ids.first;
    if (task.id.isEmpty) {
      payload['id'] = _uuid.v4();
    } else {
      payload['id'] = task.id;
    }
    final row = await _client.from('tasks').insert(payload).select().single();
    final created = TaskModel.fromJson(Map<String, dynamic>.from(row));
    await replaceAssignees(created.id, ids);
    try {
      await _client.rpc('record_audit', params: {
        'p_business_id': created.businessId,
        'p_task_id': created.id,
        'p_assignment_id': null,
        'p_event': 'task_created',
        'p_previous': null,
        'p_new': {'title': created.title, 'assignees': ids},
      });
      for (final employeeId in ids) {
        await _client.rpc('notify_user', params: {
          'p_business_id': created.businessId,
          'p_user_id': employeeId,
          'p_task_id': created.id,
          'p_assignment_id': null,
          'p_title': 'New task assigned',
          'p_body': created.title,
          'p_event_key': 'task-assigned-${created.id}-$employeeId',
        });
      }
    } catch (_) {
      // Audit/notify RPCs must not block task creation.
    }
    return await fetchTaskById(created.id) ?? created;
  }

  Future<void> replaceAssignees(String taskId, List<String> employeeIds) async {
    await _client.from('task_assignments').delete().eq('task_id', taskId);
    if (employeeIds.isEmpty) return;
    await _client.from('task_assignments').insert([
      for (final id in employeeIds)
        {
          'id': _uuid.v4(),
          'task_id': taskId,
          'employee_id': id,
        },
    ]);
    await _client.from('tasks').update({
      'assignee_id': employeeIds.first,
    }).eq('id', taskId);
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
      final assignment = await _client
          .from('task_assignments')
          .select('id')
          .eq('task_id', completion.taskId)
          .eq('employee_id', completion.completedBy)
          .maybeSingle();
      if (assignment != null) {
        payload['assignment_id'] = assignment['id'];
      }
    }
    final row =
        await _client.from('task_completions').insert(payload).select().single();
    final saved = TaskCompletionModel.fromJson(Map<String, dynamic>.from(row));
    final assignmentId = saved.assignmentId ?? payload['assignment_id'] as String?;
    if (assignmentId != null) {
      final task = await fetchTaskById(saved.taskId);
      final nextStatus = (task?.requiresApproval ?? false)
          ? 'submitted'
          : 'completed';
      await _client.from('task_assignments').update({
        'status': nextStatus,
        if (nextStatus == 'completed')
          'completed_at': saved.completedAt.toIso8601String(),
      }).eq('id', assignmentId);
    }
    return saved;
  }

  Future<List<TaskCompletionModel>> fetchPendingCompletions() async {
    final rows = await _client
        .from('task_completions')
        .select()
        .eq('sync_status', 'pending');
    return rows
        .map((e) => TaskCompletionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> markCompletionSynced(String completionId) async {
    await _client
        .from('task_completions')
        .update({'sync_status': 'synced'})
        .eq('id', completionId);
  }

  Future<TaskModel?> fetchTaskById(String taskId) async {
    final row = await _client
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
    final rows = await _client
        .from('task_completions')
        .select()
        .inFilter('task_id', taskIds)
        .order('completed_at', ascending: false);
    return rows
        .map((e) => TaskCompletionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<TaskCompletionModel>> fetchCompletionsForTask(String taskId) async {
    final rows = await _client
        .from('task_completions')
        .select()
        .eq('task_id', taskId)
        .order('completed_at', ascending: false);
    return rows
        .map((e) => TaskCompletionModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> setAssignmentStatus({
    required String assignmentId,
    required String status,
    String? rejectionReason,
  }) async {
    await _client.from('task_assignments').update({
      'status': status,
      'rejection_reason': ?rejectionReason,
    }).eq('id', assignmentId);
  }
}
