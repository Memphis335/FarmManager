import 'package:equatable/equatable.dart';

import '../../../core/domain/domain_enums.dart';
import '../data/models/task_assignment_model.dart';
import '../data/models/task_completion_model.dart';
import '../data/models/task_model.dart';

/// Status written when an employee submits proof.
AssignmentStatus statusAfterProofSubmit({required bool requiresApproval}) {
  return requiresApproval
      ? AssignmentStatus.submitted
      : AssignmentStatus.completed;
}

/// Parameters for the `review_assignment` RPC.
///
/// The database treats [rejectionReason] as optional. The review screen asks
/// for one before it calls this.
Map<String, dynamic> reviewAssignmentParams({
  required String assignmentId,
  required AssignmentStatus decision,
  String? rejectionReason,
}) {
  if (decision != AssignmentStatus.completed &&
      decision != AssignmentStatus.rejected) {
    throw ArgumentError.value(
      decision,
      'decision',
      'must be completed or rejected',
    );
  }
  if (assignmentId.trim().isEmpty) {
    throw ArgumentError.value(assignmentId, 'assignmentId', 'is required');
  }
  final reason = rejectionReason?.trim();
  return {
    'p_assignment_id': assignmentId,
    'p_decision': decision.toJson(),
    'p_reason': (reason == null || reason.isEmpty) ? null : reason,
  };
}

/// Null when a manager may reject with this reason.
String? rejectionReasonError(String? reason) {
  if (reason == null || reason.trim().isEmpty) {
    return 'Enter a reason so the employee knows what to fix.';
  }
  return null;
}

class PendingReviewItem extends Equatable {
  const PendingReviewItem({
    required this.task,
    required this.assignment,
    this.completion,
  });

  final TaskModel task;
  final TaskAssignmentModel assignment;
  final TaskCompletionModel? completion;

  @override
  List<Object?> get props => [task, assignment, completion];
}

/// Assignments currently waiting for an owner or manager.
List<PendingReviewItem> pendingReviewItems({
  required List<TaskModel> tasks,
  required List<TaskCompletionModel> completions,
}) {
  final items = <PendingReviewItem>[];
  for (final task in tasks) {
    if (task.cancelledAt != null || task.isRecurrenceTemplate) continue;
    for (final assignment in task.assignments) {
      if (assignment.status != AssignmentStatus.submitted) continue;
      items.add(
        PendingReviewItem(
          task: task,
          assignment: assignment,
          completion: _latestCompletion(completions, assignment),
        ),
      );
    }
  }
  items.sort((a, b) {
    final aTime =
        a.completion?.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final bTime =
        b.completion?.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return bTime.compareTo(aTime);
  });
  return items;
}

TaskCompletionModel? _latestCompletion(
  List<TaskCompletionModel> completions,
  TaskAssignmentModel assignment,
) {
  TaskCompletionModel? latest;
  for (final completion in completions) {
    final matchesAssignment = completion.assignmentId != null
        ? completion.assignmentId == assignment.id
        : completion.taskId == assignment.taskId &&
              completion.completedBy == assignment.employeeId;
    if (!matchesAssignment) continue;
    if (latest == null || completion.completedAt.isAfter(latest.completedAt)) {
      latest = completion;
    }
  }
  return latest;
}
