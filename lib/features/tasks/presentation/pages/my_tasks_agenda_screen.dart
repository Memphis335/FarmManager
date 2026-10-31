import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/session/session_cubit.dart';
import '../../data/models/task_model.dart';
import '../../domain/task_workflow.dart';
import '../bloc/my_tasks_cubit.dart';

class MyTasksAgendaScreen extends StatefulWidget {
  const MyTasksAgendaScreen({super.key});

  @override
  State<MyTasksAgendaScreen> createState() => _MyTasksAgendaScreenState();
}

class _MyTasksAgendaScreenState extends State<MyTasksAgendaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  void _load() {
    final session = context.read<SessionCubit>().state;
    final businessId = session.selectedBusiness?.id;
    final userId = session.profile?.id;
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
                    onRefresh: _load,
                  ),
                  _TaskList(
                    tasks: state.grouped[TaskWorkflowTab.inProgress] ?? [],
                    onRefresh: _load,
                  ),
                  _TaskList(
                    tasks: state.grouped[TaskWorkflowTab.completed] ?? [],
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

class _TaskList extends StatelessWidget {
  const _TaskList({required this.tasks, required this.onRefresh});

  final List<TaskModel> tasks;
  final VoidCallback onRefresh;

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
          return ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            title: Text(task.title),
            subtitle: Text(task.dueDate?.toLocal().toString() ?? 'No due date'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/tasks/${task.id}'),
          );
        },
      ),
    );
  }
}
