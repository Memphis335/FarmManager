import 'local_cache_models.dart';

abstract class LocalDatabaseStore {
  Future<void> dispose();

  Future<void> putTasks(Iterable<CachedTask> tasks);

  Future<List<CachedTask>> tasksForBusiness(String businessId);

  Future<void> putCompletion(QueuedCompletion completion);

  Future<List<QueuedCompletion>> completionsWithSyncStatus(String syncStatus);

  Future<void> updateCompletion(QueuedCompletion completion);
}
