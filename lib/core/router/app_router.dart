import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../bootstrap/app_dependencies.dart';
import '../constants/auth_redirect.dart';
import '../presentation/app_shell.dart';
import '../session/session_cubit.dart';
import 'auth_refresh_notifier.dart';
import 'post_login_redirect.dart';
import 'session_redirect.dart';
import '../../features/auth/presentation/bloc/login_bloc.dart';
import '../../features/auth/presentation/pages/account_settings_screen.dart';
import '../../features/auth/presentation/pages/invite_onboarding_page.dart';
import '../../features/auth/presentation/pages/login_screen.dart';
import '../../features/business/presentation/pages/business_onboarding_screen.dart';
import '../../features/business/presentation/pages/employee_directory_screen.dart';
import '../../features/notifications/presentation/pages/notifications_inbox_screen.dart';
import '../../features/tasks/presentation/pages/my_tasks_agenda_screen.dart';
import '../../features/tasks/presentation/pages/role_home_screen.dart';
import '../../features/tasks/presentation/pages/task_builder_screen.dart';
import '../../features/tasks/presentation/pages/task_detail_screen.dart';

abstract final class AppRouter {
  static const invitePath = '/invite';

  static GoRouter create({
    required AppDependencies deps,
    required AuthRefreshNotifier refreshListenable,
  }) {
    final pendingInvites = deps.pendingInvites;
    return GoRouter(
      initialLocation: '/home',
      refreshListenable: Listenable.merge([refreshListenable, pendingInvites]),
      redirect: (context, state) {
        final session = context.read<SessionCubit>().state;
        return SessionRedirect.resolve(
          signedIn: deps.authService.isSignedIn,
          uri: state.uri,
          sessionStatus: session.status,
          hasBusinesses: session.businesses.isNotEmpty,
          pendingInviteToken: pendingInvites.token,
        );
      },
      routes: [
        GoRoute(
          path: '/login',
          name: 'login',
          builder: (context, state) {
            final next = PostLoginRedirect.location(state.uri);
            return BlocProvider(
              create: (_) => LoginBloc(
                deps.authService,
                redirectAfterAuth: next == null
                    ? null
                    : AuthRedirect.withPath(next),
              ),
              child: const LoginScreen(),
            );
          },
        ),
        GoRoute(
          path: '/onboard',
          name: 'onboard',
          builder: (context, state) => const BusinessOnboardingScreen(),
        ),
        GoRoute(
          path: invitePath,
          name: 'invite',
          builder: (context, state) {
            final token = state.uri.queryParameters['token'] ?? '';
            return InviteOnboardingScreen(
              token: token,
              inviteService: deps.inviteService,
              pendingInvites: pendingInvites,
            );
          },
        ),
        GoRoute(
          // UUID only, so `/tasks/new` stays on the task builder route.
          path: '/tasks/:taskId([0-9a-fA-F-]{36})',
          name: 'task-detail',
          builder: (context, state) =>
              TaskDetailScreen(taskId: state.pathParameters['taskId']!),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return AppShell(deps: deps, navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/home',
                  name: 'home',
                  builder: (context, state) => const RoleHomeScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/team',
                  name: 'team',
                  redirect: (context, state) {
                    final isManager = context
                        .read<SessionCubit>()
                        .state
                        .isManager;
                    return isManager ? null : '/home';
                  },
                  builder: (context, state) => const EmployeeDirectoryScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tasks/new',
                  name: 'task-new',
                  redirect: (context, state) {
                    final isManager = context
                        .read<SessionCubit>()
                        .state
                        .isManager;
                    return isManager ? null : '/home';
                  },
                  builder: (context, state) => const TaskBuilderScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/my-day',
                  name: 'my-day',
                  builder: (context, state) => const MyTasksAgendaScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/settings',
                  name: 'settings',
                  builder: (context, state) => const AccountSettingsScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/inbox',
                  name: 'inbox',
                  builder: (context, state) => const NotificationsInboxScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
