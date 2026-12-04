import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../../../core/presentation/widgets/surface_card.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../../core/theme/web_palette.dart';
import '../../data/models/task_model.dart';
import '../../domain/assignment_review.dart';
import '../bloc/manager_dashboard_cubit.dart';
import '../widgets/proof_review_sheet.dart';
import '../widgets/task_detail_panel.dart';
import '../widgets/task_list_card.dart';
import '../widgets/task_navigation.dart';

class ManagerDashboardScreen extends StatefulWidget {
  const ManagerDashboardScreen({super.key});

  @override
  State<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends State<ManagerDashboardScreen> {
  String? _loadedFor;
  TaskModel? _selected;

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
    final businessId = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (businessId != null) {
      context.read<ManagerDashboardCubit>().load(businessId);
    }
  }

  List<TaskModel> _visibleTasks(ManagerDashboardState state) {
    return state.tasks.where((t) => !t.isRecurrenceTemplate).toList();
  }

  void _openReview(PendingReviewItem item) {
    final businessId = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (businessId == null) return;
    showProofReview(context: context, item: item, businessId: businessId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<ManagerDashboardCubit, ManagerDashboardState>(
      builder: (context, state) {
        if (state.status == ManagerDashboardStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.status == ManagerDashboardStatus.failure) {
          return Center(child: Text(state.error ?? 'Failed to load'));
        }

        final tasks = _visibleTasks(state);
        final selected = tasks
            .where((t) => t.id == _selected?.id)
            .cast<TaskModel?>()
            .firstWhere((_) => true, orElse: () => null);

        if (Breakpoints.isDesktop(context)) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _WebOverview(
                  state: state,
                  tasks: tasks,
                  selectedId: selected?.id,
                  onNewTask: () => context.go('/tasks/new'),
                  onOpenTask: (task) => setState(() => _selected = task),
                  onOpenReview: _openReview,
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
        }

        return RefreshIndicator(
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Overview', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Active tasks',
                      value: '${state.activeTasks}',
                      icon: Icons.pending_actions_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      label: 'Completed (7d)',
                      value: '${state.completionsThisWeek}',
                      icon: Icons.task_alt_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text('Tasks', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (tasks.isEmpty)
                const Text('No tasks yet')
              else
                ...tasks.map(
                  (task) => TaskListCard(
                    task: task,
                    onTap: () => openTaskDetail(context, task),
                  ),
                ),
              const SizedBox(height: 16),
              Text('Pending review', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _PendingReviewList(
                items: state.pendingReviews,
                onOpen: _openReview,
              ),
              const SizedBox(height: 16),
              Text('Proof activity', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (state.recentCompletions.isEmpty)
                const Text('No recent completions')
              else
                ...state.recentCompletions.map((c) {
                  final taskById = {for (final t in state.tasks) t.id: t};
                  final task = taskById[c.taskId];
                  return SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      leading: const Icon(Icons.verified_outlined),
                      title: Text(task?.title ?? 'Task ${c.taskId}'),
                      subtitle: Text(
                        '${c.completedAt.toLocal()} · '
                        '${c.photoUrl != null ? 'Photo ' : ''}'
                        '${c.signatureUrl != null ? 'Signature ' : ''}'
                        '${c.gpsLat != null ? 'GPS' : ''}',
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(value, style: theme.textTheme.headlineMedium),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _WebOverview extends StatelessWidget {
  const _WebOverview({
    required this.state,
    required this.tasks,
    required this.selectedId,
    required this.onNewTask,
    required this.onOpenTask,
    required this.onOpenReview,
  });

  final ManagerDashboardState state;
  final List<TaskModel> tasks;
  final String? selectedId;
  final VoidCallback onNewTask;
  final ValueChanged<TaskModel> onOpenTask;
  final ValueChanged<PendingReviewItem> onOpenReview;

  @override
  Widget build(BuildContext context) {
    final total = tasks.length;
    final done = (total - state.activeTasks).clamp(0, total);
    final percent = total == 0 ? 0 : ((done / total) * 100).round();
    final taskById = {for (final t in state.tasks) t.id: t};

    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WORKSPACE',
                    style: TextStyle(
                      color: WebPalette.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Text(
                    'Overview',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Everything looks on track today',
                    style: TextStyle(color: WebPalette.muted),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: onNewTask,
              style: FilledButton.styleFrom(
                backgroundColor: WebPalette.primary,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('New Task'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Tasks Done',
                value: '$done/$total',
                detail: '$percent% complete',
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _StatCard(
                label: 'Active Tasks',
                value: '${state.activeTasks}',
                detail: 'Open right now',
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _StatCard(
                label: 'On Track',
                value: '$percent%',
                detail: '${state.completionsThisWeek} completed this week',
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const Text(
          'Tasks',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        if (tasks.isEmpty)
          const Text('No tasks yet', style: TextStyle(color: WebPalette.muted))
        else
          ...tasks.map(
            (task) => TaskListCard(
              task: task,
              selected: task.id == selectedId,
              onTap: () => onOpenTask(task),
            ),
          ),
        const SizedBox(height: 16),
        Text(
          'Pending review (${state.pendingReviews.length})',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        _PendingReviewList(items: state.pendingReviews, onOpen: onOpenReview),
        const SizedBox(height: 16),
        const Text(
          'Recent Activity',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        if (state.recentCompletions.isEmpty)
          const Text(
            'No recent completions',
            style: TextStyle(color: WebPalette.muted),
          )
        else
          ...state.recentCompletions.map((c) {
            final task = taskById[c.taskId];
            return SurfaceCard(
              margin: const EdgeInsets.only(bottom: 12),
              padding: EdgeInsets.zero,
              child: ListTile(
                title: Text(task?.title ?? 'Completed task'),
                subtitle: Text(c.completedAt.toLocal().toString()),
                trailing: const Text(
                  'Completed',
                  style: TextStyle(
                    color: WebPalette.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _PendingReviewList extends StatelessWidget {
  const _PendingReviewList({required this.items, required this.onOpen});

  final List<PendingReviewItem> items;
  final ValueChanged<PendingReviewItem> onOpen;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Text(
        'No proofs waiting for review',
        style: TextStyle(color: WebPalette.muted),
      );
    }
    return Column(
      children: [
        for (final item in items)
          SurfaceCard(
            margin: const EdgeInsets.only(bottom: 8),
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.rate_review_outlined),
              title: Text(item.task.title),
              subtitle: Text(_subtitle(item)),
              trailing: const Text(
                'Review',
                style: TextStyle(
                  color: WebPalette.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () => onOpen(item),
            ),
          ),
      ],
    );
  }

  String _subtitle(PendingReviewItem item) {
    final who = item.assignment.employeeName ?? 'Employee';
    final when = item.completion?.completedAt.toLocal();
    if (when == null) return who;
    final hour = when.hour.toString().padLeft(2, '0');
    final minute = when.minute.toString().padLeft(2, '0');
    return '$who · ${when.month}/${when.day} $hour:$minute';
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: WebPalette.muted)),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(detail, style: const TextStyle(color: WebPalette.primary)),
        ],
      ),
    );
  }
}
