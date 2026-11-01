import 'local_cache_models.dart';
import 'local_database_store.dart';

class MemoryLocalDatabaseStore implements LocalDatabaseStore {
  final List<CachedTask> _tasks = [];
  final List<QueuedCompletion> _completions = [];

  @override
  Future<void> dispose() async {}

  @override
  Future<void> putTasks(Iterable<CachedTask> tasks) async {
    for (final task in tasks) {
      _tasks.removeWhere((t) => t.remoteId == task.remoteId);
      _tasks.add(task);
    }
  }

  @override
  Future<List<CachedTask>> tasksForBusiness(String businessId) async {
    return _tasks.where((t) => t.businessId == businessId).toList();
  }

  @override
  Future<void> putCompletion(QueuedCompletion completion) async {
    _completions.removeWhere((c) => c.localId == completion.localId);
    _completions.add(completion);
  }

  @override
  Future<List<QueuedCompletion>> completionsWithSyncStatus(
    String syncStatus,
  ) async {
    return _completions.where((c) => c.syncStatus == syncStatus).toList();
  }

  @override
  Future<void> updateCompletion(QueuedCompletion completion) async {
    await putCompletion(completion);
  }
}
