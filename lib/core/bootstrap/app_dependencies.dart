import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import '../database/isar_database.dart';
import '../sync/offline_sync_service.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/invite_repository.dart';
import '../../features/auth/domain/auth_service.dart';
import '../../features/auth/domain/invite_service.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/domain/task_service.dart';

class AppDependencies {
  AppDependencies._({
    required this.isar,
    required this.authRepository,
    required this.inviteRepository,
    required this.authService,
    required this.inviteService,
    required this.taskRepository,
    required this.taskService,
    required this.offlineSyncService,
  });

  final Isar isar;
  final AuthRepository authRepository;
  final InviteRepository inviteRepository;
  final AuthService authService;
  final InviteService inviteService;
  final TaskRepository taskRepository;
  final TaskService taskService;
  final OfflineSyncService offlineSyncService;

  static Future<AppDependencies> create() async {
    await Supabase.initialize(
      url: AppConstants.supabaseUrl.isNotEmpty
          ? AppConstants.supabaseUrl
          : 'https://placeholder.supabase.co',
      publishableKey: AppConstants.supabaseAnonKey.isNotEmpty
          ? AppConstants.supabaseAnonKey
          : 'placeholder-anon-key',
    );

    final client = Supabase.instance.client;
    final isar = await openIsarDatabase();

    final authRepository = AuthRepository(client);
    final inviteRepository = InviteRepository(client);
    final authService = AuthService(authRepository);
    final inviteService = InviteService(
      inviteRepository: inviteRepository,
      authRepository: authRepository,
      authService: authService,
    );
    final taskRepository = TaskRepository(client);
    final taskService = TaskService(taskRepository: taskRepository);
    final offlineSync = OfflineSyncService(
      isar: isar,
      taskRepository: taskRepository,
      supabase: client,
    );
    offlineSync.startConnectivityListener();

    return AppDependencies._(
      isar: isar,
      authRepository: authRepository,
      inviteRepository: inviteRepository,
      authService: authService,
      inviteService: inviteService,
      taskRepository: taskRepository,
      taskService: taskService,
      offlineSyncService: offlineSync,
    );
  }

  Future<void> dispose() async {
    await offlineSyncService.dispose();
    await isar.close();
  }
}
