import '../../../core/domain/domain_enums.dart';
import '../data/models/task_completion_model.dart';
import '../data/models/task_model.dart';

enum TaskWorkflowTab { todo, inProgress, completed }

class TaskWorkflow {
  const TaskWorkflow();

  Map<TaskWorkflowTab, List<TaskModel>> groupForAssignee({
    required List<TaskModel> tasks,
    required List<TaskCompletionModel> completions,
    required String assigneeId,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final rejectedIds = {
      for (final t in tasks)
        for (final a in t.assignments)
          if (a.employeeId == assigneeId &&
              a.status == AssignmentStatus.rejected)
            t.id,
    };
    final completedIds = {
      for (final c in completions)
        if (c.completedBy == assigneeId && !rejectedIds.contains(c.taskId))
          c.taskId,
      for (final t in tasks)
        for (final a in t.assignments)
          if (a.employeeId == assigneeId &&
              (a.status == AssignmentStatus.completed ||
                  a.status == AssignmentStatus.submitted))
            t.id,
    };

    final mine = tasks.where((t) {
      if (t.isRecurrenceTemplate || t.cancelledAt != null) return false;
      if (t.assigneeIds.contains(assigneeId)) return true;
      return t.assigneeId == assigneeId;
    }).toList();

    final todo = <TaskModel>[];
    final inProgress = <TaskModel>[];
    final completed = <TaskModel>[];

    for (final task in mine) {
      if (completedIds.contains(task.id)) {
        completed.add(task);
        continue;
      }
      final due = task.dueDate;
      if (due != null && due.isBefore(clock) && !due.isAtSameMomentAs(clock)) {
        inProgress.add(task);
      } else {
        todo.add(task);
      }
    }

    return {
      TaskWorkflowTab.todo: todo,
      TaskWorkflowTab.inProgress: inProgress,
      TaskWorkflowTab.completed: completed,
    };
  }
}

/// Short status line for the signed-in assignee. Null when there is nothing
/// extra to explain.
String? assignmentStatusCaption({
  required TaskModel task,
  required String assigneeId,
}) {
  for (final assignment in task.assignments) {
    if (assignment.employeeId != assigneeId) continue;
    switch (assignment.status) {
      case AssignmentStatus.rejected:
        final reason = assignment.rejectionReason?.trim();
        if (reason == null || reason.isEmpty) {
          return 'Rejected — resubmit your proof';
        }
        return 'Rejected — $reason';
      case AssignmentStatus.submitted:
        return 'Waiting for review';
      case AssignmentStatus.completed:
      case AssignmentStatus.pending:
      case AssignmentStatus.inProgress:
      case AssignmentStatus.cancelled:
        return null;
    }
  }
  return null;
}
