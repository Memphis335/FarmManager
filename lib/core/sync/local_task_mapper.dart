import '../../features/tasks/data/models/task_completion_model.dart';
import '../../features/tasks/data/models/task_model.dart';
import '../database/local_task.dart';
import '../domain/domain_enums.dart';

extension LocalTaskMapper on LocalTask {
  static LocalTask fromRemote(TaskModel task) {
    return LocalTask()
      ..remoteId = task.id
      ..businessId = task.businessId
      ..title = task.title
      ..description = task.description
      ..assigneeId = task.assigneeId
      ..priority = task.priority.toJson()
      ..recurrenceRule = task.recurrenceRule.toJson()
      ..proofRequired = task.proofRequired.map((e) => e.toJson()).toList()
      ..dueDate = task.dueDate
      ..createdBy = task.createdBy
      ..recurrenceParentId = task.recurrenceParentId
      ..updatedAtRemote = task.updatedAt ?? task.createdAt ?? DateTime.now()
      ..deleted = false;
  }

  TaskModel toRemote() {
    return TaskModel(
      id: remoteId,
      businessId: businessId,
      title: title,
      description: description,
      assigneeId: assigneeId,
      priority: TaskPriority.fromJson(priority),
      recurrenceRule: TaskRecurrence.fromJson(recurrenceRule),
      proofRequired: proofRequired.map(ProofType.fromJson).toList(),
      dueDate: dueDate,
      createdBy: createdBy,
      recurrenceParentId: recurrenceParentId,
      updatedAt: updatedAtRemote,
    );
  }
}

extension LocalCompletionMapper on LocalTaskCompletion {
  static LocalTaskCompletion fromRemote(TaskCompletionModel model) {
    return LocalTaskCompletion()
      ..localId = model.id
      ..remoteId = model.id
      ..taskRemoteId = model.taskId
      ..completedBy = model.completedBy
      ..completedAt = model.completedAt
      ..photoUrl = model.photoUrl
      ..signatureUrl = model.signatureUrl
      ..gpsLat = model.gpsLat
      ..gpsLng = model.gpsLng
      ..syncStatus = model.syncStatus.toJson();
  }

  TaskCompletionModel toRemotePayload() {
    return TaskCompletionModel(
      id: remoteId ?? localId,
      taskId: taskRemoteId,
      completedBy: completedBy,
      completedAt: completedAt,
      photoUrl: photoUrl,
      signatureUrl: signatureUrl,
      gpsLat: gpsLat,
      gpsLng: gpsLng,
      syncStatus: SyncStatus.fromJson(syncStatus),
    );
  }
}
