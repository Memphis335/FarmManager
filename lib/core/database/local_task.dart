import 'package:isar/isar.dart';

part 'local_task.g.dart';

@Collection()
class LocalTask {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String remoteId;

  late String businessId;
  late String title;
  String? description;
  String? assigneeId;
  late String priority;
  late String recurrenceRule;
  List<String> proofRequired = [];
  DateTime? dueDate;
  late String createdBy;
  String? recurrenceParentId;
  late DateTime updatedAtRemote;
  late bool deleted;
}

@Collection()
class LocalTaskCompletion {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String localId;

  String? remoteId;
  late String taskRemoteId;
  String? businessId;
  String? notes;
  late String completedBy;
  late DateTime completedAt;
  String? photoUrl;
  String? signatureUrl;
  String? localPhotoPath;
  String? localSignaturePath;
  double? gpsLat;
  double? gpsLng;
  late String syncStatus;
}
