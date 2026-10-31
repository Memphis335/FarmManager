import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/session_cubit.dart';
import 'manager_dashboard_screen.dart';
import 'my_tasks_agenda_screen.dart';

/// Branch 0: manager dashboard or employee agenda based on role.
class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isManager = context.watch<SessionCubit>().state.isManager;
    return isManager
        ? const ManagerDashboardScreen()
        : const MyTasksAgendaScreen();
  }
}
