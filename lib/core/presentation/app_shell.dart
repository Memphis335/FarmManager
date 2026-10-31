import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../bootstrap/app_dependencies.dart';
import '../session/session_cubit.dart';
import 'widgets/offline_banner_widget.dart';
import '../../features/business/presentation/widgets/business_switcher_dropdown.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.deps, required this.navigationShell});

  final AppDependencies deps;
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    final isManager = session.isManager;

    return Scaffold(
      appBar: AppBar(
        title: const BusinessSwitcherDropdown(),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => context.read<SessionCubit>().signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          OfflineBannerWidget(syncService: deps.offlineSyncService),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: isManager ? navigationShell.currentIndex : 0,
        onDestinationSelected: (index) {
          if (!isManager) {
            navigationShell.goBranch(0);
            return;
          }
          navigationShell.goBranch(index);
        },
        destinations: isManager
            ? const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.group_outlined),
                  selectedIcon: Icon(Icons.group),
                  label: 'Team',
                ),
                NavigationDestination(
                  icon: Icon(Icons.add_task_outlined),
                  selectedIcon: Icon(Icons.add_task),
                  label: 'New task',
                ),
              ]
            : const [
                NavigationDestination(
                  icon: Icon(Icons.checklist_outlined),
                  selectedIcon: Icon(Icons.checklist),
                  label: 'My tasks',
                ),
              ],
      ),
    );
  }
}
