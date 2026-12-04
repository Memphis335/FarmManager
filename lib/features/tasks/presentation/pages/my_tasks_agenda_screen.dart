import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../../../core/presentation/widgets/surface_card.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../auth/domain/auth_service.dart';
import '../../../../core/theme/web_palette.dart';
import '../../data/models/task_model.dart';
import '../../domain/task_workflow.dart';
import '../bloc/my_tasks_cubit.dart';
import '../widgets/task_detail_panel.dart';
import '../widgets/task_list_card.dart';
import '../widgets/task_navigation.dart';

class MyTasksAgendaScreen extends StatefulWidget {
  const MyTasksAgendaScreen({super.key});

  @override
  State<MyTasksAgendaScreen> createState() => _MyTasksAgendaScreenState();
}

class _MyTasksAgendaScreenState extends State<MyTasksAgendaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  TaskWorkflowTab _desktopTab = TaskWorkflowTab.todo;
  String? _loadedFor;
  TaskModel? _selected;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (id != null && id != _loadedFor) {
      _loadedFor = id;
      _load();
    }
  }

  void _load() {
    final session = context.read<SessionCubit>().state;
    final businessId = session.selectedBusiness?.id;
    final userId =
        context.read<AuthService>().currentUserId ?? session.profile?.id;
    if (businessId != null && userId != null) {
      context.read<MyTasksCubit>().load(
        businessId: businessId,
        assigneeId: userId,
      );
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.isDesktop(context)) {
      return BlocBuilder<MyTasksCubit, MyTasksState>(
        builder: (context, state) {
          if (state.status == MyTasksStatus.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          final todo = state.grouped[TaskWorkflowTab.todo] ?? [];
          final progress = state.grouped[TaskWorkflowTab.inProgress] ?? [];
          final done = state.grouped[TaskWorkflowTab.completed] ?? [];
          final open = [...todo, ...progress];
          final visible = _tasksFor(_desktopTab, todo, progress, done);
          final selected = visible
              .where((t) => t.id == _selected?.id)
              .cast<TaskModel?>()
              .firstWhere((_) => true, orElse: () => null);
          final total = open.length + done.length;
          final percent = total == 0
              ? 0
              : ((done.length / total) * 100).round();

          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(32),
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'My Day',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '$percent% done',
                          style: const TextStyle(color: WebPalette.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${open.length} tasks remaining',
                      style: const TextStyle(color: WebPalette.muted),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      children: [
                        _FilterChip(
                          label: 'To Do ${todo.length}',
                          selected: _desktopTab == TaskWorkflowTab.todo,
                          onSelected: () => setState(
                            () => _desktopTab = TaskWorkflowTab.todo,
                          ),
                        ),
                        _FilterChip(
                          label: 'In Progress ${progress.length}',
                          selected: _desktopTab == TaskWorkflowTab.inProgress,
                          onSelected: () => setState(
                            () => _desktopTab = TaskWorkflowTab.inProgress,
                          ),
                        ),
                        _FilterChip(
                          label: 'Completed ${done.length}',
                          selected: _desktopTab == TaskWorkflowTab.completed,
                          onSelected: () => setState(
                            () => _desktopTab = TaskWorkflowTab.completed,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (visible.isEmpty)
                      const Text(
                        'Nothing here',
                        style: TextStyle(color: WebPalette.muted),
                      )
                    else
                      ...visible.map(
                        (task) => TaskListCard(
                          task: task,
                          selected: task.id == selected?.id,
                          statusLabel: _statusLabel(context, task),
                          onTap: () => setState(() => _selected = task),
                        ),
                      ),
                  ],
                ),
              ),
              if (selected != null)
                SizedBox(
                  width: 420,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: WebPalette.card,
                      border: Border(
                        left: BorderSide(color: WebPalette.border),
                      ),
                    ),
                    child: TaskDetailPanel(
                      key: ValueKey(selected.id),
                      task: selected,
                      onClose: () => setState(() => _selected = null),
                      onCompleted: () {
                        setState(() => _selected = null);
                        _load();
                      },
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'To Do'),
            Tab(text: 'In Progress'),
            Tab(text: 'Completed'),
          ],
        ),
        Expanded(
          child: BlocBuilder<MyTasksCubit, MyTasksState>(
            builder: (context, state) {
              if (state.status == MyTasksStatus.loading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (state.status == MyTasksStatus.failure) {
                return Center(child: Text(state.error ?? 'Error'));
              }

              return TabBarView(
                controller: _tabs,
                children: [
                  _TaskList(
                    tasks: state.grouped[TaskWorkflowTab.todo] ?? [],
                    userId: _currentUserId(context),
                    onRefresh: _load,
                  ),
                  _TaskList(
                    tasks: state.grouped[TaskWorkflowTab.inProgress] ?? [],
                    userId: _currentUserId(context),
                    onRefresh: _load,
                  ),
                  _TaskList(
                    tasks: state.grouped[TaskWorkflowTab.completed] ?? [],
                    userId: _currentUserId(context),
                    onRefresh: _load,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

String? _currentUserId(BuildContext context) {
  return context.read<AuthService>().currentUserId ??
      context.read<SessionCubit>().state.profile?.id;
}

String? _statusLabel(BuildContext context, TaskModel task) {
  final userId = _currentUserId(context);
  if (userId == null) return null;
  return assignmentStatusCaption(task: task, assigneeId: userId);
}

List<TaskModel> _tasksFor(
  TaskWorkflowTab tab,
  List<TaskModel> todo,
  List<TaskModel> progress,
  List<TaskModel> done,
) {
  return switch (tab) {
    TaskWorkflowTab.todo => todo,
    TaskWorkflowTab.inProgress => progress,
    TaskWorkflowTab.completed => done,
  };
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: WebPalette.navSelected,
      side: BorderSide.none,
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList({required this.tasks, required this.onRefresh, this.userId});

  final List<TaskModel> tasks;
  final VoidCallback onRefresh;
  final String? userId;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Center(child: Text('Nothing here'));
    }
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: tasks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final task = tasks[index];
          final caption = userId == null
              ? null
              : assignmentStatusCaption(task: task, assigneeId: userId!);
          final due = task.dueDate?.toLocal().toString() ?? 'No due date';
          return SurfaceCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              title: Text(task.title),
              subtitle: Text(caption == null ? due : '$due\n$caption'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openTaskDetail(context, task),
            ),
          );
        },
      ),
    );
  }
}
