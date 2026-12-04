part of 'manager_dashboard_cubit.dart';

enum ManagerDashboardStatus { initial, loading, ready, failure }

class ManagerDashboardState extends Equatable {
  const ManagerDashboardState({
    required this.status,
    this.activeTasks = 0,
    this.completionsThisWeek = 0,
    this.recentCompletions = const [],
    this.tasks = const [],
    this.pendingReviews = const [],
    this.error,
  });

  const ManagerDashboardState.initial()
    : this(status: ManagerDashboardStatus.initial);

  factory ManagerDashboardState.ready({
    required int activeTasks,
    required int completionsThisWeek,
    required List<TaskCompletionModel> recentCompletions,
    required List<TaskModel> tasks,
    List<PendingReviewItem> pendingReviews = const [],
  }) {
    return ManagerDashboardState(
      status: ManagerDashboardStatus.ready,
      activeTasks: activeTasks,
      completionsThisWeek: completionsThisWeek,
      recentCompletions: recentCompletions,
      tasks: tasks,
      pendingReviews: pendingReviews,
    );
  }

  factory ManagerDashboardState.failure(String error) {
    return ManagerDashboardState(
      status: ManagerDashboardStatus.failure,
      error: error,
    );
  }

  final ManagerDashboardStatus status;
  final int activeTasks;
  final int completionsThisWeek;
  final List<TaskCompletionModel> recentCompletions;
  final List<TaskModel> tasks;
  final List<PendingReviewItem> pendingReviews;
  final String? error;

  ManagerDashboardState copyWith({
    ManagerDashboardStatus? status,
    int? activeTasks,
    int? completionsThisWeek,
    List<TaskCompletionModel>? recentCompletions,
    List<TaskModel>? tasks,
    List<PendingReviewItem>? pendingReviews,
    String? error,
  }) {
    return ManagerDashboardState(
      status: status ?? this.status,
      activeTasks: activeTasks ?? this.activeTasks,
      completionsThisWeek: completionsThisWeek ?? this.completionsThisWeek,
      recentCompletions: recentCompletions ?? this.recentCompletions,
      tasks: tasks ?? this.tasks,
      pendingReviews: pendingReviews ?? this.pendingReviews,
      error: error,
    );
  }

  @override
  List<Object?> get props => [
    status,
    activeTasks,
    completionsThisWeek,
    recentCompletions,
    tasks,
    pendingReviews,
    error,
  ];
}
