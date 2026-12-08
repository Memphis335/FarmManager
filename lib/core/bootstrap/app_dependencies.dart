import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import '../database/local_database_store.dart';
import '../database/open_local_database.dart';
import '../router/auth_refresh_notifier.dart';
import '../sync/offline_sync_service.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/google_identity.dart';
import '../../features/auth/data/invite_repository.dart';
import '../../features/auth/domain/auth_service.dart';
import '../../features/auth/domain/invite_service.dart';
import '../../features/auth/domain/pending_invite_store.dart';
import '../../features/business/data/business_repository.dart';
import '../../features/business/domain/business_service.dart';
import '../../features/notifications/data/notification_repository.dart';
import '../../features/notifications/data/push_notification_service.dart';
import '../../features/tasks/data/task_repository.dart';
import '../../features/tasks/domain/task_service.dart';

class AppDependencies {
  AppDependencies._({
    required this.localDatabaseStore,
    required this.authRepository,
    required this.inviteRepository,
    required this.businessRepository,
    required this.authService,
    required this.inviteService,
    required this.pendingInvites,
    required this.businessService,
    required this.taskRepository,
    required this.taskService,
    required this.notificationRepository,
    required this.pushNotificationService,
    required this.offlineSyncService,
    required this.authRefreshNotifier,
  });

  final LocalDatabaseStore localDatabaseStore;
  final AuthRepository authRepository;
  final InviteRepository inviteRepository;
  final BusinessRepository businessRepository;
  final AuthService authService;
  final InviteService inviteService;
  final PendingInviteStore pendingInvites;
  final BusinessService businessService;
  final TaskRepository taskRepository;
  final TaskService taskService;
  final NotificationRepository notificationRepository;
  final PushNotificationService pushNotificationService;
  final OfflineSyncService offlineSyncService;
  final AuthRefreshNotifier authRefreshNotifier;

  static Future<AppDependencies> create({
    PendingInviteStore? pendingInvites,
  }) async {
    AppConstants.assertConfigured();
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      publishableKey: AppConstants.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        detectSessionInUri: true,
      ),
    );

    if (kIsWeb) {
      await _recoverWebAuthSessionIfNeeded();
    }

    await GoogleIdentity.prepare();

    final client = Supabase.instance.client;
    final localStore = await openLocalDatabase();

    final authRepository = AuthRepository(client);
    final inviteRepository = InviteRepository(client);
    final businessRepository = BusinessRepository(client);
    final authService = AuthService(authRepository);
    final inviteService = InviteService(
      inviteRepository: inviteRepository,
      authService: authService,
    );
    final invites = pendingInvites ?? PendingInviteStore();
    final businessService = BusinessService(businessRepository);
    final taskRepository = TaskRepository(client);
    final taskService = TaskService(taskRepository: taskRepository);
    final notificationRepository = SupabaseNotificationRepository(client);
    final pushNotificationService = PushNotificationService(
      repository: notificationRepository,
      client: client,
    );
    await pushNotificationService.start();
    final offlineSync = OfflineSyncService(
      localStore: localStore,
      taskRepository: taskRepository,
      supabase: client,
    );
    offlineSync.startConnectivityListener();
    final authRefresh = AuthRefreshNotifier(authRepository);

    return AppDependencies._(
      localDatabaseStore: localStore,
      authRepository: authRepository,
      inviteRepository: inviteRepository,
      businessRepository: businessRepository,
      authService: authService,
      inviteService: inviteService,
      pendingInvites: invites,
      businessService: businessService,
      taskRepository: taskRepository,
      taskService: taskService,
      notificationRepository: notificationRepository,
      pushNotificationService: pushNotificationService,
      offlineSyncService: offlineSync,
      authRefreshNotifier: authRefresh,
    );
  }

  Future<void> dispose() async {
    authRefreshNotifier.dispose();
    await pushNotificationService.dispose();
    await offlineSyncService.dispose();
    await localDatabaseStore.dispose();
  }

  static Future<void> _recoverWebAuthSessionIfNeeded() async {
    final uri = Uri.base;
    final hasAuthParams =
        uri.queryParameters.containsKey('code') ||
        uri.fragment.contains('access_token') ||
        uri.queryParameters.containsKey('error');
    if (!hasAuthParams) return;

    try {
      await Supabase.instance.client.auth.getSessionFromUrl(uri);
    } on AuthException {
      // Invalid or expired link; login screen will show errors on retry.
    }
  }
}
