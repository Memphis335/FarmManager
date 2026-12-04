import '../../features/tasks/data/models/task_completion_model.dart';
import '../../features/tasks/data/models/task_model.dart';
import '../database/local_cache_models.dart';
import '../domain/domain_enums.dart';

abstract final class LocalTaskMapper {
  static CachedTask fromRemote(TaskModel task) {
    return CachedTask(
      remoteId: task.id,
      businessId: task.businessId,
      title: task.title,
      description: task.description,
      assigneeId: task.assigneeId,
      priority: task.priority.toJson(),
      recurrenceRule: task.recurrenceRule.toJson(),
      proofRequired: task.proofRequired.map((e) => e.toJson()).toList(),
      dueDate: task.dueDate,
      createdBy: task.createdBy,
      recurrenceParentId: task.recurrenceParentId,
      updatedAtRemote: task.updatedAt ?? task.createdAt ?? DateTime.now(),
    );
  }

  static TaskModel toRemote(CachedTask task) {
    return TaskModel(
      id: task.remoteId,
      businessId: task.businessId,
      title: task.title,
      description: task.description,
      assigneeId: task.assigneeId,
      priority: TaskPriority.fromJson(task.priority),
      recurrenceRule: TaskRecurrence.fromJson(task.recurrenceRule),
      proofRequired: task.proofRequired.map(ProofType.fromJson).toList(),
      dueDate: task.dueDate,
      createdBy: task.createdBy,
      recurrenceParentId: task.recurrenceParentId,
      updatedAt: task.updatedAtRemote,
    );
  }

  static QueuedCompletion fromRemoteCompletion(
    TaskCompletionModel model, {
    String? businessId,
  }) {
    return QueuedCompletion(
      localId: model.id,
      remoteId: model.id,
      taskRemoteId: model.taskId,
      businessId: businessId,
      notes: model.notes,
      completedBy: model.completedBy,
      completedAt: model.completedAt,
      photoUrl: model.photoUrl,
      signatureUrl: model.signatureUrl,
      gpsLat: model.gpsLat,
      gpsLng: model.gpsLng,
      syncStatus: model.syncStatus.toJson(),
    );
  }

  static TaskCompletionModel toRemotePayload(QueuedCompletion completion) {
    return TaskCompletionModel(
      id: completion.remoteId ?? completion.localId,
      taskId: completion.taskRemoteId,
      completedBy: completion.completedBy,
      completedAt: completion.completedAt,
      photoUrl: completion.photoUrl,
      signatureUrl: completion.signatureUrl,
      gpsLat: completion.gpsLat,
      gpsLng: completion.gpsLng,
      notes: completion.notes,
      syncStatus: SyncStatus.fromJson(completion.syncStatus),
    );
  }
}
