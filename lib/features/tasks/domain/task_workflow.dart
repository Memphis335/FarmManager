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
    final completedIds = {
      for (final c in completions)
        if (c.completedBy == assigneeId) c.taskId,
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
