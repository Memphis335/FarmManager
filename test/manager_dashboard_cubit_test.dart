import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/tasks/data/models/task_assignment_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_completion_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_model.dart';
import 'package:farm_manager/features/tasks/data/task_repository.dart';
import 'package:farm_manager/features/tasks/domain/task_service.dart';
import 'package:farm_manager/features/tasks/presentation/bloc/manager_dashboard_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TaskModel fence({AssignmentStatus status = AssignmentStatus.submitted}) {
    return TaskModel(
      id: 'fence',
      businessId: 'biz',
      title: 'Check the north fence',
      createdBy: 'mara',
      requiresApproval: true,
      assignments: [
        TaskAssignmentModel(
          id: 'a1',
          taskId: 'fence',
          employeeId: 'sam',
          status: status,
          employeeName: 'Sam Fields',
        ),
      ],
    );
  }

  test('load exposes submitted assignments as pending review', () async {
    final repo = _FakeTaskRepository()
      ..tasks = [fence()]
      ..completions = [
        TaskCompletionModel(
          id: 'c1',
          taskId: 'fence',
          assignmentId: 'a1',
          completedBy: 'sam',
          completedAt: DateTime.utc(2026, 4, 2, 15),
          photoUrl: 'biz/fence/sam/photo/a.jpg',
          notes: 'North post is down',
        ),
      ];
    final cubit = ManagerDashboardCubit(
      taskService: TaskService(taskRepository: repo),
      taskRepository: repo,
    );

    await cubit.load('biz');

    expect(cubit.state.status, ManagerDashboardStatus.ready);
    expect(cubit.state.pendingReviews, hasLength(1));
    expect(
      cubit.state.pendingReviews.single.assignment.employeeName,
      'Sam Fields',
    );
    expect(
      cubit.state.pendingReviews.single.completion?.notes,
      'North post is down',
    );
    await cubit.close();
  });

  test(
    'approve updates the assignment and drops it from pending review',
    () async {
      final repo = _FakeTaskRepository()..tasks = [fence()];
      final cubit = ManagerDashboardCubit(
        taskService: TaskService(taskRepository: repo),
        taskRepository: repo,
        isOnline: () async => true,
      );
      await cubit.load('biz');

      final error = await cubit.review(
        businessId: 'biz',
        assignmentId: 'a1',
        decision: AssignmentStatus.completed,
      );

      expect(error, isNull);
      expect(repo.reviews.single.decision, AssignmentStatus.completed);
      expect(cubit.state.pendingReviews, isEmpty);
      expect(cubit.state.status, ManagerDashboardStatus.ready);
      await cubit.close();
    },
  );

  test('reject without a reason does not call the repository', () async {
    final repo = _FakeTaskRepository()..tasks = [fence()];
    final cubit = ManagerDashboardCubit(
      taskService: TaskService(taskRepository: repo),
      taskRepository: repo,
      isOnline: () async => true,
    );

    final error = await cubit.review(
      businessId: 'biz',
      assignmentId: 'a1',
      decision: AssignmentStatus.rejected,
      rejectionReason: '   ',
    );

    expect(error, 'Enter a reason so the employee knows what to fix.');
    expect(repo.reviews, isEmpty);
    await cubit.close();
  });

  test('review stays local when the manager is offline', () async {
    final repo = _FakeTaskRepository()..tasks = [fence()];
    final cubit = ManagerDashboardCubit(
      taskService: TaskService(taskRepository: repo),
      taskRepository: repo,
      isOnline: () async => false,
    );
    await cubit.load('biz');

    final error = await cubit.review(
      businessId: 'biz',
      assignmentId: 'a1',
      decision: AssignmentStatus.rejected,
      rejectionReason: 'Photo is blurry',
    );

    expect(error, contains('offline'));
    expect(repo.reviews, isEmpty);
    expect(cubit.state.pendingReviews, hasLength(1));
    await cubit.close();
  });
}

class _ReviewCall {
  _ReviewCall(this.assignmentId, this.decision, this.reason);

  final String assignmentId;
  final AssignmentStatus decision;
  final String? reason;
}

class _FakeTaskRepository extends TaskRepository {
  _FakeTaskRepository() : super.forTest();

  List<TaskModel> tasks = [];
  List<TaskCompletionModel> completions = [];
  final List<_ReviewCall> reviews = [];

  @override
  Future<List<TaskModel>> fetchTasksForBusiness(String businessId) async {
    return tasks.where((task) => task.businessId == businessId).toList();
  }

  @override
  Future<List<TaskCompletionModel>> fetchCompletionsForBusiness(
    String businessId,
  ) async {
    final ids = tasks
        .where((task) => task.businessId == businessId)
        .map((task) => task.id)
        .toSet();
    return completions
        .where((completion) => ids.contains(completion.taskId))
        .toList();
  }

  @override
  Future<TaskAssignmentModel> reviewAssignment({
    required String assignmentId,
    required AssignmentStatus decision,
    String? rejectionReason,
  }) async {
    reviews.add(_ReviewCall(assignmentId, decision, rejectionReason));
    tasks = [
      for (final task in tasks)
        task.copyWith(
          assignments: [
            for (final assignment in task.assignments)
              if (assignment.id == assignmentId)
                assignment.copyWith(
                  status: decision,
                  rejectionReason: rejectionReason,
                )
              else
                assignment,
          ],
        ),
    ];
    return TaskAssignmentModel(
      id: assignmentId,
      taskId: 'fence',
      employeeId: 'sam',
      status: decision,
      rejectionReason: rejectionReason,
    );
  }
}
