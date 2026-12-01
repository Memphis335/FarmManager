import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../data/models/task_model.dart';

void openTaskDetail(
  BuildContext context,
  TaskModel task, {
  ValueChanged<TaskModel>? onSelectDesktop,
}) {
  if (Breakpoints.isDesktop(context) && onSelectDesktop != null) {
    onSelectDesktop(task);
    return;
  }
  context.push('/tasks/${task.id}');
}
