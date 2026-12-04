import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../bootstrap/app_dependencies.dart';
import '../layout/breakpoints.dart';
import '../session/session_cubit.dart';
import 'web/web_workspace_frame.dart';
import 'widgets/offline_banner_widget.dart';
import '../../features/business/presentation/widgets/business_switcher_dropdown.dart';
import '../../features/notifications/presentation/widgets/notification_bell.dart';

class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.deps,
    required this.navigationShell,
  });

  final AppDependencies deps;
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    final isManager = session.isManager;
    final path = GoRouterState.of(context).uri.path;
    final body = Column(
      children: [
        OfflineBannerWidget(syncService: deps.offlineSyncService),
        Expanded(child: navigationShell),
      ],
    );

    if (Breakpoints.isDesktop(context)) {
      return WebWorkspaceFrame(
        current: WebWorkspaceFrame.fromPath(path),
        isManager: isManager,
        workspaceName: session.selectedBusiness?.name ?? 'Workspace',
        userLabel: session.profile?.fullName,
        child: body,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const BusinessSwitcherDropdown(),
        actions: [
          const NotificationBellButton(),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.go('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => context.read<SessionCubit>().signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _mobileIndex(navigationShell.currentIndex, isManager),
        onDestinationSelected: (index) {
          if (!isManager) {
            navigationShell.goBranch(index == 0 ? 0 : 4);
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
                NavigationDestination(
                  icon: Icon(Icons.wb_sunny_outlined),
                  selectedIcon: Icon(Icons.wb_sunny),
                  label: 'My Day',
                ),
              ]
            : const [
                NavigationDestination(
                  icon: Icon(Icons.checklist_outlined),
                  selectedIcon: Icon(Icons.checklist),
                  label: 'My tasks',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings',
                ),
              ],
      ),
    );
  }

  int _mobileIndex(int branch, bool isManager) {
    if (isManager) {
      // Settings (4) and inbox (5) are opened from the app bar, not the bar tabs.
      if (branch > 3) return 0;
      return branch;
    }
    if (branch == 4) return 1;
    return 0;
  }
}
