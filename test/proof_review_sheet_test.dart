import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/tasks/data/models/task_assignment_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_completion_model.dart';
import 'package:farm_manager/features/tasks/data/models/task_model.dart';
import 'package:farm_manager/features/tasks/data/task_repository.dart';
import 'package:farm_manager/features/tasks/domain/assignment_review.dart';
import 'package:farm_manager/features/tasks/domain/task_service.dart';
import 'package:farm_manager/features/tasks/presentation/bloc/manager_dashboard_cubit.dart';
import 'package:farm_manager/features/tasks/presentation/widgets/proof_review_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final item = PendingReviewItem(
    task: const TaskModel(
      id: 'fence',
      businessId: 'biz',
      title: 'Check the north fence',
      createdBy: 'mara',
      requiresApproval: true,
    ),
    assignment: const TaskAssignmentModel(
      id: 'a1',
      taskId: 'fence',
      employeeId: 'sam',
      status: AssignmentStatus.submitted,
      employeeName: 'Sam Fields',
    ),
    completion: TaskCompletionModel(
      id: 'c1',
      taskId: 'fence',
      assignmentId: 'a1',
      completedBy: 'sam',
      completedAt: DateTime.utc(2026, 4, 2, 15, 30),
      photoUrl: 'biz/fence/sam/photo/a.jpg',
      gpsLat: 41.123456,
      gpsLng: -93.654321,
      notes: 'North post is down',
    ),
  );

  Future<ManagerDashboardCubit> pump(
    WidgetTester tester, {
    required bool online,
    _SheetRepo? repo,
  }) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = repo ?? _SheetRepo();
    final cubit = ManagerDashboardCubit(
      taskService: TaskService(taskRepository: repository),
      taskRepository: repository,
      isOnline: () async => online,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: ProofReviewSheet(
              item: item,
              businessId: 'biz',
              signProofUrl: (_) async => null,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
  }

  testWidgets('shows proof details and keeps approve local while offline', (
    tester,
  ) async {
    final repo = _SheetRepo();
    final cubit = await pump(tester, online: false, repo: repo);

    expect(find.text('Check the north fence'), findsOneWidget);
    expect(find.text('Submitted by Sam Fields'), findsOneWidget);
    expect(find.text('North post is down'), findsOneWidget);
    expect(find.textContaining('41.123456'), findsOneWidget);
    expect(find.text('Open in maps'), findsOneWidget);
    expect(find.textContaining('Could not load the photo'), findsOneWidget);

    await tester.ensureVisible(find.text('Approve'));
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('review-error')), findsOneWidget);
    expect(find.textContaining('offline'), findsOneWidget);
    expect(repo.reviews, isEmpty);
    await cubit.close();
  });

  testWidgets('reject requires a reason before it closes', (tester) async {
    final cubit = await pump(tester, online: true);

    await tester.ensureVisible(find.text('Reject'));
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Reject proof'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a reason so the employee knows what to fix.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Reject proof'), findsOneWidget);
    await cubit.close();
  });
}

class _SheetRepo extends TaskRepository {
  _SheetRepo() : super.forTest();

  final List<AssignmentStatus> reviews = [];

  @override
  Future<List<TaskModel>> fetchTasksForBusiness(String businessId) async {
    return const [];
  }

  @override
  Future<List<TaskCompletionModel>> fetchCompletionsForBusiness(
    String businessId,
  ) async {
    return const [];
  }

  @override
  Future<TaskAssignmentModel> reviewAssignment({
    required String assignmentId,
    required AssignmentStatus decision,
    String? rejectionReason,
  }) async {
    reviews.add(decision);
    return TaskAssignmentModel(
      id: assignmentId,
      taskId: 'fence',
      employeeId: 'sam',
      status: decision,
    );
  }
}
