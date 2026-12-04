import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/firebase/firebase_bootstrap.dart';
import 'notification_repository.dart';
import 'push_message.dart';

@pragma('vm:entry-point')
Future<void> farmManagerBackgroundMessage(RemoteMessage message) async {}

/// Registers an FCM token when Firebase dart-defines are present.
/// Missing or broken Firebase config leaves the in-app inbox working.
class PushNotificationService {
  PushNotificationService({
    required NotificationRepository repository,
    required SupabaseClient client,
  }) : _repository = repository,
       _client = client;

  final NotificationRepository _repository;
  final SupabaseClient _client;

  final _foreground = StreamController<PushMessage>.broadcast();
  StreamSubscription<AuthState>? _authSub;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<RemoteMessage>? _messageSub;

  String? _token;
  int _generation = 0;
  bool _ready = false;
  bool _started = false;

  void Function(String taskId)? onOpenTask;
  String? pendingTaskId;

  Stream<PushMessage> get foregroundMessages => _foreground.stream;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _authSub = _client.auth.onAuthStateChange.listen((state) {
      final userId = state.session?.user.id;
      if (userId == null) return;
      unawaited(syncForSession(userId));
    });
    final current = _client.auth.currentUser?.id;
    if (current != null) {
      await syncForSession(current);
    }
  }

  void attachOpenHandler(void Function(String taskId) handler) {
    onOpenTask = handler;
    final pending = pendingTaskId;
    if (pending != null) {
      pendingTaskId = null;
      handler(pending);
    }
  }

  Future<void> syncForSession(String userId) async {
    final generation = ++_generation;
    final ready = await _ensureReady();
    if (!ready || generation != _generation) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      final vapid = FirebaseBootstrap.vapidKey;
      // HTTP v1 addresses a registration token. register() returns an
      // installation id, which is not the send target.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken(
        vapidKey: vapid.isEmpty ? null : vapid,
      );
      if (generation != _generation || token == null || token.isEmpty) return;
      _token = token;
      await _repository.registerDeviceToken(
        token: token,
        platform: currentPushPlatform(),
      );
      if (generation != _generation) {
        await _repository.deleteDeviceToken(token);
      }
    } catch (error, stack) {
      debugPrint('Push registration skipped: $error\n$stack');
    }
  }

  /// Deletes this device row while the session is still valid.
  Future<void> deleteCurrentToken() async {
    _generation++;
    final token = _token;
    _token = null;
    if (token != null) {
      try {
        await _repository.deleteDeviceToken(token);
      } catch (error) {
        debugPrint('Could not delete device token: $error');
      }
    }
    if (!_ready) return;
    try {
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    } catch (error) {
      debugPrint('Could not delete the local FCM token: $error');
    }
  }

  Future<bool> _ensureReady() async {
    if (_ready) return true;
    final options = FirebaseBootstrap.options;
    if (options == null) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      FirebaseMessaging.onBackgroundMessage(farmManagerBackgroundMessage);
      _messageSub ??= FirebaseMessaging.onMessage.listen((message) {
        _foreground.add(_fromRemote(message));
      });
      _openedSub ??= FirebaseMessaging.onMessageOpenedApp.listen(_openRemote);
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _openRemote(initial);
      // ignore: deprecated_member_use
      _tokenRefreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((
        token,
      ) {
        final userId = _client.auth.currentUser?.id;
        if (userId == null) return;
        _token = token;
        unawaited(
          _repository.registerDeviceToken(
            token: token,
            platform: currentPushPlatform(),
          ),
        );
      });
      _ready = true;
      return true;
    } catch (error, stack) {
      debugPrint('Firebase push is unavailable: $error\n$stack');
      return false;
    }
  }

  void _openRemote(RemoteMessage message) {
    final parsed = _fromRemote(message);
    final notificationId = parsed.notificationId;
    if (notificationId != null) {
      unawaited(_repository.markRead(notificationId));
    }
    final taskId = parsed.taskId;
    if (taskId == null || taskId.isEmpty) return;
    final handler = onOpenTask;
    if (handler == null) {
      pendingTaskId = taskId;
      return;
    }
    handler(taskId);
  }

  PushMessage _fromRemote(RemoteMessage message) {
    final data = message.data;
    return PushMessage(
      title: message.notification?.title ?? _string(data['title']),
      body: message.notification?.body ?? _string(data['body']),
      taskId: _string(data['task_id']),
      notificationId: _string(data['notification_id']),
    );
  }

  String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> dispose() async {
    await _authSub?.cancel();
    await _tokenRefreshSub?.cancel();
    await _openedSub?.cancel();
    await _messageSub?.cancel();
    await _foreground.close();
  }
}

String currentPushPlatform() {
  if (kIsWeb) return 'web';
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      return 'ios';
    case TargetPlatform.android:
      return 'android';
    case TargetPlatform.macOS:
      return 'macos';
    default:
      return defaultTargetPlatform.name;
  }
}
