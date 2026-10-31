import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/task_completion_model.dart';
import '../../data/models/task_model.dart';
import '../../data/task_repository.dart';
import '../../domain/task_service.dart';

part 'manager_dashboard_state.dart';

class ManagerDashboardCubit extends Cubit<ManagerDashboardState> {
  ManagerDashboardCubit({
    required this.taskService,
    required this.taskRepository,
  }) : super(const ManagerDashboardState.initial());

  final TaskService taskService;
  final TaskRepository taskRepository;

  Future<void> load(String businessId) async {
    emit(state.copyWith(status: ManagerDashboardStatus.loading));
    try {
      await taskService.materializeDueRecurrences(businessId: businessId);
      final tasks = await taskRepository.fetchTasksForBusiness(businessId);
      final completions =
          await taskRepository.fetchCompletionsForBusiness(businessId);

      final active = tasks.where((t) {
        if (t.isRecurrenceTemplate) return false;
        return !completions.any((c) => c.taskId == t.id);
      }).length;

      final weekAgo = DateTime.now().subtract(const Duration(days: 7));
      final completedThisWeek =
          completions.where((c) => c.completedAt.isAfter(weekAgo)).length;

      emit(ManagerDashboardState.ready(
        activeTasks: active,
        completionsThisWeek: completedThisWeek,
        recentCompletions: completions.take(12).toList(),
        tasks: tasks,
      ));
    } catch (e) {
      emit(ManagerDashboardState.failure(e.toString()));
    }
  }
}
