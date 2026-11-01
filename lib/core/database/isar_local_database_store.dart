import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import 'local_cache_models.dart';
import 'local_database_store.dart';
import 'local_task.dart';

class IsarLocalDatabaseStore implements LocalDatabaseStore {
  IsarLocalDatabaseStore(this._isar);

  final Isar _isar;

  static Future<IsarLocalDatabaseStore> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final isar = await Isar.open(
      [LocalTaskSchema, LocalTaskCompletionSchema],
      directory: dir.path,
      name: 'farm_manager',
    );
    return IsarLocalDatabaseStore(isar);
  }

  @override
  Future<void> dispose() async {
    await _isar.close();
  }

  @override
  Future<void> putTasks(Iterable<CachedTask> tasks) async {
    await _isar.writeTxn(() async {
      for (final task in tasks) {
        await _isar.localTasks.put(_toIsarTask(task));
      }
    });
  }

  @override
  Future<List<CachedTask>> tasksForBusiness(String businessId) async {
    final rows =
        await _isar.localTasks.filter().businessIdEqualTo(businessId).findAll();
    return rows.map(_fromIsarTask).toList();
  }

  @override
  Future<void> putCompletion(QueuedCompletion completion) async {
    await _isar.writeTxn(() async {
      await _isar.localTaskCompletions.put(_toIsarCompletion(completion));
    });
  }

  @override
  Future<List<QueuedCompletion>> completionsWithSyncStatus(
    String syncStatus,
  ) async {
    final rows = await _isar.localTaskCompletions
        .filter()
        .syncStatusEqualTo(syncStatus)
        .findAll();
    return rows.map(_fromIsarCompletion).toList();
  }

  @override
  Future<void> updateCompletion(QueuedCompletion completion) async {
    await putCompletion(completion);
  }

  LocalTask _toIsarTask(CachedTask task) {
    return LocalTask()
      ..remoteId = task.remoteId
      ..businessId = task.businessId
      ..title = task.title
      ..description = task.description
      ..assigneeId = task.assigneeId
      ..priority = task.priority
      ..recurrenceRule = task.recurrenceRule
      ..proofRequired = List<String>.from(task.proofRequired)
      ..dueDate = task.dueDate
      ..createdBy = task.createdBy
      ..recurrenceParentId = task.recurrenceParentId
      ..updatedAtRemote = task.updatedAtRemote
      ..deleted = task.deleted;
  }

  CachedTask _fromIsarTask(LocalTask task) {
    return CachedTask(
      remoteId: task.remoteId,
      businessId: task.businessId,
      title: task.title,
      description: task.description,
      assigneeId: task.assigneeId,
      priority: task.priority,
      recurrenceRule: task.recurrenceRule,
      proofRequired: List<String>.from(task.proofRequired),
      dueDate: task.dueDate,
      createdBy: task.createdBy,
      recurrenceParentId: task.recurrenceParentId,
      updatedAtRemote: task.updatedAtRemote,
      deleted: task.deleted,
    );
  }

  LocalTaskCompletion _toIsarCompletion(QueuedCompletion completion) {
    return LocalTaskCompletion()
      ..localId = completion.localId
      ..remoteId = completion.remoteId
      ..taskRemoteId = completion.taskRemoteId
      ..completedBy = completion.completedBy
      ..completedAt = completion.completedAt
      ..photoUrl = completion.photoUrl
      ..signatureUrl = completion.signatureUrl
      ..localPhotoPath = completion.localPhotoPath
      ..localSignaturePath = completion.localSignaturePath
      ..gpsLat = completion.gpsLat
      ..gpsLng = completion.gpsLng
      ..syncStatus = completion.syncStatus;
  }

  QueuedCompletion _fromIsarCompletion(LocalTaskCompletion completion) {
    return QueuedCompletion(
      localId: completion.localId,
      remoteId: completion.remoteId,
      taskRemoteId: completion.taskRemoteId,
      completedBy: completion.completedBy,
      completedAt: completion.completedAt,
      photoUrl: completion.photoUrl,
      signatureUrl: completion.signatureUrl,
      localPhotoPath: completion.localPhotoPath,
      localSignaturePath: completion.localSignaturePath,
      gpsLat: completion.gpsLat,
      gpsLng: completion.gpsLng,
      syncStatus: completion.syncStatus,
    );
  }
}
