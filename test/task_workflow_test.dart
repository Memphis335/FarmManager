import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/tasks/data/models/task_assignment_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_completion_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_model.dart';
import 'package:farm_manager/features/tasks/domain/task_workflow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const workflow = TaskWorkflow();

  TaskModel task({
    required String id,
    List<String> assignees = const [],
    List<TaskAssignmentModel> assignments = const [],
  }) {
    return TaskModel(
      id: id,
      businessId: 'biz',
      title: id,
      assigneeIds: assignees,
      assignments: assignments,
      createdBy: 'admin',
    );
  }

  test(
    'employee sees only their assigned tasks among a multi-assignee set',
    () {
      final shared = task(
        id: 'clean-storage',
        assignees: const ['sam', 'jordan'],
        assignments: const [
          TaskAssignmentModel(
            id: 'a1',
            taskId: 'clean-storage',
            employeeId: 'sam',
          ),
          TaskAssignmentModel(
            id: 'a2',
            taskId: 'clean-storage',
            employeeId: 'jordan',
          ),
        ],
      );
      final other = task(id: 'other', assignees: const ['jordan']);

      final sam = workflow.groupForAssignee(
        tasks: [shared, other],
        completions: const [],
        assigneeId: 'sam',
      );
      expect(sam[TaskWorkflowTab.todo]!.map((t) => t.id), ['clean-storage']);
      expect(sam[TaskWorkflowTab.completed], isEmpty);

      final jordan = workflow.groupForAssignee(
        tasks: [shared, other],
        completions: const [],
        assigneeId: 'jordan',
      );
      expect(jordan[TaskWorkflowTab.todo]!.map((t) => t.id).toSet(), {
        'clean-storage',
        'other',
      });
    },
  );

  test('one employee completion does not complete another assignment', () {
    final shared = task(
      id: 'clean-storage',
      assignees: const ['sam', 'jordan'],
      assignments: const [
        TaskAssignmentModel(
          id: 'a1',
          taskId: 'clean-storage',
          employeeId: 'sam',
          status: AssignmentStatus.completed,
        ),
        TaskAssignmentModel(
          id: 'a2',
          taskId: 'clean-storage',
          employeeId: 'jordan',
        ),
      ],
    );
    final completion = TaskCompletionModel(
      id: 'c1',
      taskId: 'clean-storage',
      completedBy: 'sam',
      completedAt: DateTime.utc(2026, 1, 1),
    );

    final sam = workflow.groupForAssignee(
      tasks: [shared],
      completions: [completion],
      assigneeId: 'sam',
    );
    final jordan = workflow.groupForAssignee(
      tasks: [shared],
      completions: [completion],
      assigneeId: 'jordan',
    );

    expect(sam[TaskWorkflowTab.completed]!.single.id, 'clean-storage');
    expect(jordan[TaskWorkflowTab.todo]!.single.id, 'clean-storage');
  });

  test('a rejected assignment stays open so the employee can resubmit', () {
    final shared = task(
      id: 'clean-storage',
      assignees: const ['sam'],
      assignments: const [
        TaskAssignmentModel(
          id: 'a1',
          taskId: 'clean-storage',
          employeeId: 'sam',
          status: AssignmentStatus.rejected,
          rejectionReason: 'Photo is too dark',
        ),
      ],
    );
    final completion = TaskCompletionModel(
      id: 'c1',
      taskId: 'clean-storage',
      completedBy: 'sam',
      completedAt: DateTime.utc(2026, 1, 1),
    );

    final grouped = workflow.groupForAssignee(
      tasks: [shared],
      completions: [completion],
      assigneeId: 'sam',
    );

    expect(grouped[TaskWorkflowTab.completed], isEmpty);
    expect(grouped[TaskWorkflowTab.todo]!.single.id, 'clean-storage');
    expect(
      assignmentStatusCaption(task: shared, assigneeId: 'sam'),
      'Rejected — Photo is too dark',
    );
  });

  test('submitted work is labeled as waiting for review', () {
    final waiting = task(
      id: 'fence',
      assignees: const ['sam'],
      assignments: const [
        TaskAssignmentModel(
          id: 'a1',
          taskId: 'fence',
          employeeId: 'sam',
          status: AssignmentStatus.submitted,
        ),
      ],
    );
    expect(
      assignmentStatusCaption(task: waiting, assigneeId: 'sam'),
      'Waiting for review',
    );
  });
}
