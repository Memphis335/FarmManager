import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../bootstrap/app_dependencies.dart';
import '../../features/auth/presentation/pages/invite_onboarding_page.dart';
import '../../features/business/presentation/pages/placeholder_business_page.dart';
import '../../features/tasks/presentation/pages/placeholder_tasks_page.dart';

abstract final class AppRouter {
  static const invitePath = '/invite';

  static GoRouter create(AppDependencies deps) {
    return GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          name: 'home',
          builder: (context, state) => _HomeShell(deps: deps),
        ),
        GoRoute(
          path: invitePath,
          name: 'invite',
          builder: (context, state) {
            final token = state.uri.queryParameters['token'] ?? '';
            return InviteOnboardingPage(
              token: token,
              inviteService: deps.inviteService,
            );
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
  const _HomeShell({required this.deps});

  final AppDependencies deps;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Farm Manager')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Backend services ready',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              deps.authService.isSignedIn ? 'Signed in' : 'Signed out',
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
