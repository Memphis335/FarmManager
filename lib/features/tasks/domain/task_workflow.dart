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
    final completedTaskIds = {
      for (final c in completions) c.taskId,
    };

    final mine = tasks
        .where((t) => t.assigneeId == assigneeId && !t.isRecurrenceTemplate)
        .toList();

    final todo = <TaskModel>[];
    final inProgress = <TaskModel>[];
    final completed = <TaskModel>[];

    for (final task in mine) {
      if (completedTaskIds.contains(task.id)) {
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
