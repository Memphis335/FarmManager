import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../../../core/presentation/web/web_workspace_frame.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../../core/theme/web_palette.dart';
import '../../data/models/task_model.dart';
import '../../data/task_repository.dart';
import '../widgets/task_detail_panel.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  TaskModel? _task;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    TaskModel? task;
    try {
      task = await context.read<TaskRepository>().fetchTaskById(widget.taskId);
    } catch (_) {
      task = null;
    }
    if (!mounted) return;
    setState(() {
      _task = task;
      _loading = false;
    });
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final task = _task;
    if (task == null) {
      return Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: _close)),
        body: const Center(child: Text('Task not found')),
      );
    }

    final panel = TaskDetailPanel(
      key: ValueKey(task.id),
      task: task,
      showClose: Breakpoints.isDesktop(context),
      onClose: _close,
      onCompleted: _close,
    );

    if (Breakpoints.isDesktop(context)) {
      final session = context.watch<SessionCubit>().state;
      return Scaffold(
        body: WebWorkspaceFrame(
          current: WebNav.myDay,
          isManager: session.isManager,
          workspaceName: session.selectedBusiness?.name ?? 'Workspace',
          userLabel: session.profile?.fullName,
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        task.description ??
                            'Use the details panel to review and complete this task.',
                        style: const TextStyle(color: WebPalette.muted),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 420,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: WebPalette.card,
                    border: Border(left: BorderSide(color: WebPalette.border)),
                  ),
                  child: panel,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(task.title),
        leading: BackButton(onPressed: _close),
      ),
      body: panel,
    );
  }
}
