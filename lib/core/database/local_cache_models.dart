/// Platform-agnostic local cache records (Isar on IO, in-memory on web).
class CachedTask {
  CachedTask({
    required this.remoteId,
    required this.businessId,
    required this.title,
    this.description,
    this.assigneeId,
    required this.priority,
    required this.recurrenceRule,
    this.proofRequired = const [],
    this.dueDate,
    required this.createdBy,
    this.recurrenceParentId,
    required this.updatedAtRemote,
    this.deleted = false,
  });

  final String remoteId;
  final String businessId;
  final String title;
  final String? description;
  final String? assigneeId;
  final String priority;
  final String recurrenceRule;
  final List<String> proofRequired;
  final DateTime? dueDate;
  final String createdBy;
  final String? recurrenceParentId;
  final DateTime updatedAtRemote;
  final bool deleted;
}

class QueuedCompletion {
  QueuedCompletion({
    required this.localId,
    this.remoteId,
    required this.taskRemoteId,
    required this.completedBy,
    required this.completedAt,
    this.businessId,
    this.notes,
    this.photoUrl,
    this.signatureUrl,
    this.localPhotoPath,
    this.localSignaturePath,
    this.localPhotoBytes,
    this.localSignatureBytes,
    this.gpsLat,
    this.gpsLng,
    required this.syncStatus,
  });

  final String localId;
  String? remoteId;
  final String taskRemoteId;
  final String completedBy;
  final DateTime completedAt;
  String? businessId;
  String? notes;
  String? photoUrl;
  String? signatureUrl;
  String? localPhotoPath;
  String? localSignaturePath;
  List<int>? localPhotoBytes;
  List<int>? localSignatureBytes;
  double? gpsLat;
  double? gpsLng;
  String syncStatus;
}
