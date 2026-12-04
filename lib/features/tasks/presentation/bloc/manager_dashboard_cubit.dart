import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/domain_enums.dart';
import '../../data/models/task_completion_model.dart';
import '../../data/models/task_model.dart';
import '../../data/task_repository.dart';
import '../../domain/assignment_review.dart';
import '../../domain/task_service.dart';

part 'manager_dashboard_state.dart';

class ManagerDashboardCubit extends Cubit<ManagerDashboardState> {
  ManagerDashboardCubit({
    required this.taskService,
    required this.taskRepository,
    this.isOnline,
  }) : super(const ManagerDashboardState.initial());

  final TaskService taskService;
  final TaskRepository taskRepository;
  final Future<bool> Function()? isOnline;

  Future<void> load(String businessId, {bool silent = false}) async {
    if (!silent) {
      emit(state.copyWith(status: ManagerDashboardStatus.loading));
    }
    try {
      await taskService.materializeDueRecurrences(businessId: businessId);
      final tasks = await taskRepository.fetchTasksForBusiness(businessId);
      final completions = await taskRepository.fetchCompletionsForBusiness(
        businessId,
      );

      final active = tasks.where((t) {
        if (t.isRecurrenceTemplate) return false;
        return !completions.any((c) => c.taskId == t.id);
      }).length;

      final weekAgo = DateTime.now().subtract(const Duration(days: 7));
      final completedThisWeek = completions
          .where((c) => c.completedAt.isAfter(weekAgo))
          .length;

      emit(
        ManagerDashboardState.ready(
          activeTasks: active,
          completionsThisWeek: completedThisWeek,
          recentCompletions: completions.take(12).toList(),
          tasks: tasks,
          pendingReviews: pendingReviewItems(
            tasks: tasks,
            completions: completions,
          ),
        ),
      );
    } catch (e) {
      if (silent && state.status == ManagerDashboardStatus.ready) {
        return;
      }
      emit(ManagerDashboardState.failure(e.toString()));
    }
  }

  /// Null when the review was saved. Otherwise a message to show the manager.
  Future<String?> review({
    required String businessId,
    required String assignmentId,
    required AssignmentStatus decision,
    String? rejectionReason,
  }) async {
    if (decision != AssignmentStatus.completed &&
        decision != AssignmentStatus.rejected) {
      return 'Choose approve or reject.';
    }
    if (decision == AssignmentStatus.rejected) {
      final reasonError = rejectionReasonError(rejectionReason);
      if (reasonError != null) return reasonError;
    }
    final online = isOnline == null ? true : await isOnline!.call();
    if (!online) {
      return 'You are offline. Approve or reject this proof when you are back online.';
    }
    try {
      await taskRepository.reviewAssignment(
        assignmentId: assignmentId,
        decision: decision,
        rejectionReason: rejectionReason,
      );
    } catch (e) {
      return 'Could not save this review. $e';
    }
    await load(businessId, silent: true);
    return null;
  }
}
