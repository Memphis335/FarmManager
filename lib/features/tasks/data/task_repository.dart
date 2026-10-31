import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../data/models/task_completion_model.dart';
import '../data/models/task_model.dart';

class TaskRepository {
  TaskRepository(this._client, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final SupabaseClient _client;
  final Uuid _uuid;

  Future<List<TaskModel>> fetchTasksForBusiness(String businessId) async {
    final rows = await _client
        .from('tasks')
        .select()
        .eq('business_id', businessId)
        .order('due_date');
    return rows
        .map((e) => TaskModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<TaskModel> insertTask(TaskModel task) async {
    final payload = task.toJson()
      ..remove('id')
      ..remove('created_at')
      ..remove('updated_at');
    if (task.id.isEmpty) {
      payload['id'] = _uuid.v4();
    } else {
      payload['id'] = task.id;
    }
    final row = await _client.from('tasks').insert(payload).select().single();
    return TaskModel.fromJson(Map<String, dynamic>.from(row));
  }

  Future<List<TaskModel>> insertTaskInstances(List<TaskModel> instances) async {
    if (instances.isEmpty) return [];
    final payloads = instances.map((task) {
      final map = task.toJson()
        ..remove('created_at')
        ..remove('updated_at');
      if (map['id'] == null || (map['id'] as String).isEmpty) {
        map['id'] = _uuid.v4();
      }
      return map;
    }).toList();
    final rows = await _client.from('tasks').insert(payloads).select();
    return rows
        .map((e) => TaskModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<TaskCompletionModel> insertCompletion(
    TaskCompletionModel completion,
  ) async {
    final payload = completion.toJson()
      ..remove('id');
    if (completion.id.isEmpty) {
      payload['id'] = _uuid.v4();
    } else {
      payload['id'] = completion.id;
    }
    final row =
        await _client.from('task_completions').insert(payload).select().single();
    return TaskCompletionModel.fromJson(Map<String, dynamic>.from(row));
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
    final row = await _client.from('tasks').select().eq('id', taskId).maybeSingle();
    if (row == null) return null;
    return TaskModel.fromJson(Map<String, dynamic>.from(row));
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
}
