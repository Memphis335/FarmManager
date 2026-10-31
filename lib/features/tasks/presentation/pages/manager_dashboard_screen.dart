import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/session_cubit.dart';
import '../bloc/manager_dashboard_cubit.dart';

class ManagerDashboardScreen extends StatefulWidget {
  const ManagerDashboardScreen({super.key});

  @override
  State<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends State<ManagerDashboardScreen> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final businessId = context.read<SessionCubit>().state.selectedBusiness?.id;
    if (businessId != null) {
      context.read<ManagerDashboardCubit>().load(businessId);
    }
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
              Text('Proof activity', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (state.recentCompletions.isEmpty)
                const Text('No recent completions')
              else
                ...state.recentCompletions.map((c) {
                  final taskById = {
                    for (final t in state.tasks) t.id: t,
                  };
                  final task = taskById[c.taskId];
                  return Card(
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
