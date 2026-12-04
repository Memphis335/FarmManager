import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../features/business/presentation/widgets/business_switcher_dropdown.dart';
import '../../../features/notifications/presentation/bloc/notifications_cubit.dart';
import '../../../features/notifications/presentation/widgets/notification_bell.dart';
import '../../session/session_cubit.dart';
import '../../theme/web_palette.dart';

enum WebNav { overview, myDay, tasks, team, inbox, settings }

class WebWorkspaceFrame extends StatelessWidget {
  const WebWorkspaceFrame({
    super.key,
    required this.child,
    required this.current,
    required this.isManager,
    this.workspaceName = 'Workspace',
    this.userLabel,
  });

  final Widget child;
  final WebNav current;
  final bool isManager;
  final String workspaceName;
  final String? userLabel;

  static WebNav fromPath(String path) {
    if (path.startsWith('/my-day') || path.startsWith('/tasks/')) {
      if (path.startsWith('/tasks/new')) return WebNav.tasks;
      return WebNav.myDay;
    }
    if (path.startsWith('/team')) return WebNav.team;
    if (path.startsWith('/inbox')) return WebNav.inbox;
    if (path.startsWith('/settings')) return WebNav.settings;
    return WebNav.overview;
  }

  void _go(BuildContext context, WebNav nav) {
    switch (nav) {
      case WebNav.overview:
        context.go('/home');
      case WebNav.myDay:
        context.go('/my-day');
      case WebNav.tasks:
        context.go('/tasks/new');
      case WebNav.team:
        context.go('/team');
      case WebNav.inbox:
        context.go('/inbox');
      case WebNav.settings:
        context.go('/settings');
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationsCubit>().state.unreadCount;
    final initial = (userLabel ?? workspaceName).trim();
    final letter = initial.isEmpty
        ? 'W'
        : initial.characters.first.toUpperCase();

    return Scaffold(
      backgroundColor: WebPalette.canvas,
      body: Row(
        children: [
          SizedBox(
            width: 232,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: WebPalette.card,
                border: Border(right: BorderSide(color: WebPalette.border)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.task_alt,
                          color: WebPalette.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            workspaceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: WebPalette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    _NavItem(
                      icon: Icons.home_outlined,
                      label: 'Overview',
                      selected: current == WebNav.overview,
                      onTap: () => _go(context, WebNav.overview),
                    ),
                    _NavItem(
                      icon: Icons.wb_sunny_outlined,
                      label: 'My Day',
                      selected: current == WebNav.myDay,
                      onTap: () => _go(context, WebNav.myDay),
                    ),
                    if (isManager)
                      _NavItem(
                        icon: Icons.check_circle_outline,
                        label: 'Tasks',
                        selected: current == WebNav.tasks,
                        onTap: () => _go(context, WebNav.tasks),
                      ),
                    if (isManager)
                      _NavItem(
                        icon: Icons.group_outlined,
                        label: 'Team',
                        selected: current == WebNav.team,
                        onTap: () => _go(context, WebNav.team),
                      ),
                    _NavItem(
                      icon: Icons.notifications_outlined,
                      label: unread > 0 ? 'Inbox ($unread)' : 'Inbox',
                      selected: current == WebNav.inbox,
                      onTap: () => _go(context, WebNav.inbox),
                    ),
                    _NavItem(
                      icon: Icons.settings_outlined,
                      label: 'Settings',
                      selected: current == WebNav.settings,
                      onTap: () => _go(context, WebNav.settings),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: const BoxDecoration(
                    color: WebPalette.card,
                    border: Border(
                      bottom: BorderSide(color: WebPalette.border),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 220,
                        child: BusinessSwitcherDropdown(),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: SizedBox(
                          height: 40,
                          child: TextField(
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: WebPalette.field,
                              hintText:
                                  'Search tasks, people, or operations...',
                              prefixIcon: Icon(Icons.search, size: 20),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(20),
                                ),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const NotificationBellButton(),
                      IconButton(
                        tooltip: 'Sign out',
                        onPressed: () => context.read<SessionCubit>().signOut(),
                        icon: const Icon(Icons.logout),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        backgroundColor: WebPalette.primary,
                        child: Text(
                          letter,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? WebPalette.navSelected : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? WebPalette.primaryDeep : WebPalette.muted,
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? WebPalette.primaryDeep : WebPalette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
