import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';
import 'task_assignment_model.dart';

class TaskModel extends Equatable {
  const TaskModel({
    required this.id,
    required this.businessId,
    required this.title,
    this.description,
    this.assigneeId,
    this.assigneeIds = const [],
    this.assignments = const [],
    this.priority = TaskPriority.medium,
    this.recurrenceRule = TaskRecurrence.none,
    this.proofRequired = const [],
    this.dueDate,
    this.startAt,
    this.requiresApproval = false,
    this.cancelledAt,
    required this.createdBy,
    this.recurrenceParentId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String businessId;
  final String title;
  final String? description;
  final String? assigneeId;
  final List<String> assigneeIds;
  final List<TaskAssignmentModel> assignments;
  final TaskPriority priority;
  final TaskRecurrence recurrenceRule;
  final List<ProofType> proofRequired;
  final DateTime? dueDate;
  final DateTime? startAt;
  final bool requiresApproval;
  final DateTime? cancelledAt;
  final String createdBy;
  final String? recurrenceParentId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isRecurrenceTemplate =>
      recurrenceRule != TaskRecurrence.none && recurrenceParentId == null;

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    final embedded = json['task_assignments'];
    final assignments = <TaskAssignmentModel>[];
    if (embedded is List) {
      for (final row in embedded) {
        if (row is Map) {
          assignments.add(
            TaskAssignmentModel.fromJson(Map<String, dynamic>.from(row)),
          );
        }
      }
    }
    final ids = {
      ...assignments.map((a) => a.employeeId),
      if (json['assignee_id'] is String) json['assignee_id'] as String,
    };
    return TaskModel(
      id: json['id'] as String,
      businessId: json['business_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      assigneeId: json['assignee_id'] as String? ??
          (ids.isEmpty ? null : ids.first),
      assigneeIds: ids.toList(),
      assignments: assignments,
      priority: TaskPriority.fromJson(json['priority'] as String? ?? 'medium'),
      recurrenceRule: TaskRecurrence.fromJson(
        json['recurrence_rule'] as String? ?? 'none',
      ),
      proofRequired: proofTypesFromJson(json['proof_required'] as List?),
      dueDate: json['due_date'] != null
          ? DateTime.parse(json['due_date'] as String)
          : null,
      startAt: json['start_at'] != null
          ? DateTime.parse(json['start_at'] as String)
          : null,
      requiresApproval: json['requires_approval'] as bool? ?? false,
      cancelledAt: json['cancelled_at'] != null
          ? DateTime.parse(json['cancelled_at'] as String)
          : null,
      createdBy: json['created_by'] as String,
      recurrenceParentId: json['recurrence_parent_id'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'business_id': businessId,
      'title': title,
      'description': description,
      'assignee_id': assigneeId ??
          (assigneeIds.isEmpty ? null : assigneeIds.first),
      'priority': priority.toJson(),
      'recurrence_rule': recurrenceRule.toJson(),
      'proof_required': proofTypesToJson(proofRequired),
      if (dueDate != null) 'due_date': dueDate!.toIso8601String(),
      if (startAt != null) 'start_at': startAt!.toIso8601String(),
      'requires_approval': requiresApproval,
      'created_by': createdBy,
      'recurrence_parent_id': recurrenceParentId,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  TaskModel copyWith({
    String? id,
    String? businessId,
    String? title,
    String? description,
    String? assigneeId,
    List<String>? assigneeIds,
    List<TaskAssignmentModel>? assignments,
    TaskPriority? priority,
    TaskRecurrence? recurrenceRule,
    List<ProofType>? proofRequired,
    DateTime? dueDate,
    DateTime? startAt,
    bool? requiresApproval,
    DateTime? cancelledAt,
    String? createdBy,
    String? recurrenceParentId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskModel(
      id: id ?? this.id,
      businessId: businessId ?? this.businessId,
      title: title ?? this.title,
      description: description ?? this.description,
      assigneeId: assigneeId ?? this.assigneeId,
      assigneeIds: assigneeIds ?? this.assigneeIds,
      assignments: assignments ?? this.assignments,
      priority: priority ?? this.priority,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      proofRequired: proofRequired ?? this.proofRequired,
      dueDate: dueDate ?? this.dueDate,
      startAt: startAt ?? this.startAt,
      requiresApproval: requiresApproval ?? this.requiresApproval,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      createdBy: createdBy ?? this.createdBy,
      recurrenceParentId: recurrenceParentId ?? this.recurrenceParentId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        businessId,
        title,
        description,
        assigneeId,
        assigneeIds,
        assignments,
        priority,
        recurrenceRule,
        proofRequired,
        dueDate,
        startAt,
        requiresApproval,
        cancelledAt,
        createdBy,
        recurrenceParentId,
        createdAt,
        updatedAt,
      ];
}
