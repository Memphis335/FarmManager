import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/pages/placeholder_auth_page.dart';
import '../../features/business/presentation/pages/placeholder_business_page.dart';
import '../../features/tasks/presentation/pages/placeholder_tasks_page.dart';

abstract final class AppRouter {
  static const invitePath = '/invite';

  static GoRouter create() {
    return GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          name: 'home',
          builder: (context, state) => const _HomeShell(),
        ),
        GoRoute(
          path: invitePath,
          name: 'invite',
          builder: (context, state) {
            final token = state.uri.queryParameters['token'];
            // TODO(milestone-2): validate token via Supabase RPC get_invitation_by_token
            return PlaceholderAuthPage(inviteToken: token);
          },
        ),
        GoRoute(
          path: '/business',
          name: 'business',
          builder: (context, state) => const PlaceholderBusinessPage(),
        ),
        GoRoute(
          path: '/tasks',
          name: 'tasks',
          builder: (context, state) => const PlaceholderTasksPage(),
        ),
      ],
    );
  }
}

class _HomeShell extends StatelessWidget {
  const _HomeShell();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Farm Manager')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Milestone 1 scaffold',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => context.go('/business'),
              child: const Text('Business (stub)'),
            ),
            FilledButton(
              onPressed: () => context.go('/tasks'),
              child: const Text('Tasks (stub)'),
            ),
          ],
        ),
      ),
    );
  }
}
