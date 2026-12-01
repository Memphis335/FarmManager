import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';

class TaskAssignmentModel extends Equatable {
  const TaskAssignmentModel({
    required this.id,
    required this.taskId,
    required this.employeeId,
    this.status = AssignmentStatus.pending,
    this.assignedAt,
    this.startedAt,
    this.completedAt,
    this.notes,
    this.rejectionReason,
    this.employeeName,
    this.employeeAvatarUrl,
  });

  final String id;
  final String taskId;
  final String employeeId;
  final AssignmentStatus status;
  final DateTime? assignedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? notes;
  final String? rejectionReason;
  final String? employeeName;
  final String? employeeAvatarUrl;

  factory TaskAssignmentModel.fromJson(Map<String, dynamic> json) {
    return TaskAssignmentModel(
      id: json['id'] as String,
      taskId: json['task_id'] as String,
      employeeId: json['employee_id'] as String,
      status: AssignmentStatus.fromJson(json['status'] as String? ?? 'pending'),
      assignedAt: json['assigned_at'] != null
          ? DateTime.parse(json['assigned_at'] as String)
          : null,
      startedAt: json['started_at'] != null
          ? DateTime.parse(json['started_at'] as String)
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      notes: json['notes'] as String?,
      rejectionReason: json['rejection_reason'] as String?,
      employeeName: json['employee_name'] as String?,
      employeeAvatarUrl: json['employee_avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'task_id': taskId,
      'employee_id': employeeId,
      'status': status.toJson(),
    };
  }

  TaskAssignmentModel copyWith({
    AssignmentStatus? status,
    String? employeeName,
    String? employeeAvatarUrl,
    String? notes,
    String? rejectionReason,
    DateTime? completedAt,
  }) {
    return TaskAssignmentModel(
      id: id,
      taskId: taskId,
      employeeId: employeeId,
      status: status ?? this.status,
      assignedAt: assignedAt,
      startedAt: startedAt,
      completedAt: completedAt ?? this.completedAt,
      notes: notes ?? this.notes,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      employeeName: employeeName ?? this.employeeName,
      employeeAvatarUrl: employeeAvatarUrl ?? this.employeeAvatarUrl,
    );
  }

  @override
  List<Object?> get props => [
        id,
        taskId,
        employeeId,
        status,
        assignedAt,
        startedAt,
        completedAt,
        notes,
        rejectionReason,
        employeeName,
        employeeAvatarUrl,
      ];
}
