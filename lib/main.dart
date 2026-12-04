import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/bootstrap/app_dependencies.dart';
import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/session/session_cubit.dart';
import 'core/theme/app_theme.dart';
import 'features/business/presentation/bloc/employee_directory_cubit.dart';
import 'features/notifications/data/notification_repository.dart';
import 'features/notifications/presentation/bloc/notifications_cubit.dart';
import 'features/notifications/presentation/notifications_binder.dart';
import 'features/tasks/presentation/bloc/manager_dashboard_cubit.dart';
import 'features/tasks/presentation/bloc/my_tasks_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final deps = await AppDependencies.create();
  runApp(FarmManagerApp(deps: deps));
}

class FarmManagerApp extends StatefulWidget {
  const FarmManagerApp({super.key, required this.deps});

  final AppDependencies deps;

  @override
  State<FarmManagerApp> createState() => _FarmManagerAppState();
}

class _FarmManagerAppState extends State<FarmManagerApp> {
  late final SessionCubit _sessionCubit;
  late final GoRouter _router;
  late final StreamSubscription<SessionState> _sessionSubscription;

  @override
  void initState() {
    super.initState();
    _sessionCubit = SessionCubit(
      authService: widget.deps.authService,
      businessService: widget.deps.businessService,
      beforeSignOut: [widget.deps.pushNotificationService.deleteCurrentToken],
    )..refresh();
    widget.deps.authRefreshNotifier.addListener(_onAuthChanged);
    _router = AppRouter.create(
      deps: widget.deps,
      refreshListenable: widget.deps.authRefreshNotifier,
    );
    // Auth restores before this widget listens. Refresh the router after the
    // session loads businesses so a new account reaches /onboard, and an
    // invite return path is left alone.
    _sessionSubscription = _sessionCubit.stream.listen((_) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _router.refresh();
      });
    });
  }

  void _onAuthChanged() {
    _sessionCubit.refresh();
  }

  @override
  void dispose() {
    unawaited(_sessionSubscription.cancel());
    widget.deps.authRefreshNotifier.removeListener(_onAuthChanged);
    _sessionCubit.close();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: deps.authService),
        RepositoryProvider.value(value: deps.inviteService),
        RepositoryProvider.value(value: deps.businessService),
        RepositoryProvider.value(value: deps.taskService),
        RepositoryProvider.value(value: deps.taskRepository),
        RepositoryProvider<NotificationRepository>.value(
          value: deps.notificationRepository,
        ),
        RepositoryProvider.value(value: deps.offlineSyncService),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _sessionCubit),
          BlocProvider(
            create: (_) => ManagerDashboardCubit(
              taskService: deps.taskService,
              taskRepository: deps.taskRepository,
              isOnline: deps.offlineSyncService.isOnline,
            ),
          ),
          BlocProvider(
            create: (_) => EmployeeDirectoryCubit(deps.businessService),
          ),
          BlocProvider(
            create: (_) => MyTasksCubit(
              taskService: deps.taskService,
              taskRepository: deps.taskRepository,
            ),
          ),
          BlocProvider(
            create: (_) => NotificationsCubit(deps.notificationRepository),
          ),
        ],
        child: MaterialApp.router(
          title: AppConstants.appName,
          theme: AppTheme.light(),
          routerConfig: _router,
          builder: (context, child) {
            return Scaffold(
              body: NotificationsBinder(
                push: deps.pushNotificationService,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
        ),
      ),
    );
  }
}
