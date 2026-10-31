import 'package:equatable/equatable.dart';

import '../../../../core/domain/domain_enums.dart';

class TaskModel extends Equatable {
  const TaskModel({
    required this.id,
    required this.businessId,
    required this.title,
    this.description,
    this.assigneeId,
    this.priority = TaskPriority.medium,
    this.recurrenceRule = TaskRecurrence.none,
    this.proofRequired = const [],
    this.dueDate,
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
  final TaskPriority priority;
  final TaskRecurrence recurrenceRule;
  final List<ProofType> proofRequired;
  final DateTime? dueDate;
  final String createdBy;
  final String? recurrenceParentId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isRecurrenceTemplate =>
      recurrenceRule != TaskRecurrence.none && recurrenceParentId == null;

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    return TaskModel(
      id: json['id'] as String,
      businessId: json['business_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      assigneeId: json['assignee_id'] as String?,
      priority: TaskPriority.fromJson(json['priority'] as String? ?? 'medium'),
      recurrenceRule: TaskRecurrence.fromJson(
        json['recurrence_rule'] as String? ?? 'none',
      ),
      proofRequired: proofTypesFromJson(json['proof_required'] as List?),
      dueDate: json['due_date'] != null
          ? DateTime.parse(json['due_date'] as String)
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
      'assignee_id': assigneeId,
      'priority': priority.toJson(),
      'recurrence_rule': recurrenceRule.toJson(),
      'proof_required': proofTypesToJson(proofRequired),
      if (dueDate != null) 'due_date': dueDate!.toIso8601String(),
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
    TaskPriority? priority,
    TaskRecurrence? recurrenceRule,
    List<ProofType>? proofRequired,
    DateTime? dueDate,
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
      priority: priority ?? this.priority,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      proofRequired: proofRequired ?? this.proofRequired,
      dueDate: dueDate ?? this.dueDate,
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
        priority,
        recurrenceRule,
        proofRequired,
        dueDate,
        createdBy,
        recurrenceParentId,
        createdAt,
        updatedAt,
      ];
}
