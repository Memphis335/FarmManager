part of 'my_tasks_cubit.dart';

enum MyTasksStatus { initial, loading, ready, failure }

class MyTasksState extends Equatable {
  const MyTasksState({
    required this.status,
    this.grouped = const {},
    this.tasks = const [],
    this.completions = const [],
    this.error,
  });

  const MyTasksState.initial() : this(status: MyTasksStatus.initial);

  factory MyTasksState.ready({
    required Map<TaskWorkflowTab, List<TaskModel>> grouped,
    required List<TaskModel> tasks,
    required List<TaskCompletionModel> completions,
  }) {
    return MyTasksState(
      status: MyTasksStatus.ready,
      grouped: grouped,
      tasks: tasks,
      completions: completions,
    );
  }

  factory MyTasksState.failure(String error) {
    return MyTasksState(status: MyTasksStatus.failure, error: error);
  }

  final MyTasksStatus status;
  final Map<TaskWorkflowTab, List<TaskModel>> grouped;
  final List<TaskModel> tasks;
  final List<TaskCompletionModel> completions;
  final String? error;

  MyTasksState copyWith({
    MyTasksStatus? status,
    Map<TaskWorkflowTab, List<TaskModel>>? grouped,
    List<TaskModel>? tasks,
    List<TaskCompletionModel>? completions,
    String? error,
  }) {
    return MyTasksState(
      status: status ?? this.status,
      grouped: grouped ?? this.grouped,
      tasks: tasks ?? this.tasks,
      completions: completions ?? this.completions,
      error: error,
    );
  }

  @override
  List<Object?> get props => [status, grouped, tasks, completions, error];
}
