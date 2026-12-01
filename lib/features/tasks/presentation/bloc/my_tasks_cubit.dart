import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/task_completion_model.dart';
import '../../data/models/task_model.dart';
import '../../data/task_repository.dart';
import '../../domain/task_service.dart';
import '../../domain/task_workflow.dart';

part 'my_tasks_state.dart';

class MyTasksCubit extends Cubit<MyTasksState> {
  MyTasksCubit({
    required this.taskService,
    required this.taskRepository,
    TaskWorkflow? taskWorkflow,
  })  : workflow = taskWorkflow ?? const TaskWorkflow(),
        super(const MyTasksState.initial());

  final TaskService taskService;
  final TaskRepository taskRepository;
  final TaskWorkflow workflow;

  Future<void> load({
    required String businessId,
    required String assigneeId,
  }) async {
    emit(state.copyWith(status: MyTasksStatus.loading));
    try {
      try {
        await taskService.materializeDueRecurrences(businessId: businessId);
      } catch (_) {
        // Employees cannot insert recurrence instances; still load assigned work.
      }
      var tasks = await taskRepository.fetchTasksForBusiness(businessId);
      final completions =
          await taskRepository.fetchCompletionsForBusiness(businessId);

      final grouped = workflow.groupForAssignee(
        tasks: tasks,
        completions: completions,
        assigneeId: assigneeId,
      );

      emit(MyTasksState.ready(
        grouped: grouped,
        tasks: tasks,
        completions: completions,
      ));
    } catch (e) {
      emit(MyTasksState.failure(e.toString()));
    }
  }
}
