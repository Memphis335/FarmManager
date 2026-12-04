import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';

class TaskCompletionModel extends Equatable {
  const TaskCompletionModel({
    required this.id,
    required this.taskId,
    required this.completedBy,
    required this.completedAt,
    this.assignmentId,
    this.photoUrl,
    this.signatureUrl,
    this.gpsLat,
    this.gpsLng,
    this.notes,
    this.syncStatus = SyncStatus.pending,
  });

  final String id;
  final String taskId;
  final String? assignmentId;
  final String completedBy;
  final DateTime completedAt;
  final String? photoUrl;
  final String? signatureUrl;
  final double? gpsLat;
  final double? gpsLng;
  final String? notes;
  final SyncStatus syncStatus;

  factory TaskCompletionModel.fromJson(Map<String, dynamic> json) {
    return TaskCompletionModel(
      id: json['id'] as String,
      taskId: json['task_id'] as String,
      assignmentId: json['assignment_id'] as String?,
      completedBy: json['completed_by'] as String,
      completedAt: DateTime.parse(json['completed_at'] as String),
      photoUrl: json['photo_url'] as String?,
      signatureUrl: json['signature_url'] as String?,
      gpsLat: (json['gps_lat'] as num?)?.toDouble(),
      gpsLng: (json['gps_lng'] as num?)?.toDouble(),
      notes: json['notes'] as String?,
      syncStatus: SyncStatus.fromJson(
        json['sync_status'] as String? ?? 'pending',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'task_id': taskId,
      if (assignmentId != null) 'assignment_id': assignmentId,
      'completed_by': completedBy,
      'completed_at': completedAt.toIso8601String(),
      'photo_url': photoUrl,
      'signature_url': signatureUrl,
      'gps_lat': gpsLat,
      'gps_lng': gpsLng,
      'notes': notes,
      'sync_status': syncStatus.toJson(),
    };
  }

  TaskCompletionModel copyWith({
    String? id,
    String? taskId,
    String? assignmentId,
    String? completedBy,
    DateTime? completedAt,
    String? photoUrl,
    String? signatureUrl,
    double? gpsLat,
    double? gpsLng,
    String? notes,
    SyncStatus? syncStatus,
  }) {
    return TaskCompletionModel(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      assignmentId: assignmentId ?? this.assignmentId,
      completedBy: completedBy ?? this.completedBy,
      completedAt: completedAt ?? this.completedAt,
      photoUrl: photoUrl ?? this.photoUrl,
      signatureUrl: signatureUrl ?? this.signatureUrl,
      gpsLat: gpsLat ?? this.gpsLat,
      gpsLng: gpsLng ?? this.gpsLng,
      notes: notes ?? this.notes,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  @override
  List<Object?> get props => [
    id,
    taskId,
    assignmentId,
    completedBy,
    completedAt,
    photoUrl,
    signatureUrl,
    gpsLat,
    gpsLng,
    notes,
    syncStatus,
  ];
}
