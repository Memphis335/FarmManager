import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/notification_logic.dart';
import 'models/app_notification.dart';
import 'models/notification_preferences.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> fetchMine();

  Stream<NotificationChange> watch(String userId);

  Future<void> markRead(String id);

  Future<void> markAllRead(String userId);

  Future<NotificationPreferences> fetchPreferences(String userId);

  Future<NotificationPreferences> savePreferences(
    NotificationPreferences preferences,
  );

  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  });

  Future<void> deleteDeviceToken(String token);
}

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<AppNotification>> fetchMine() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];
    final rows = await _client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(100);
    return [
      for (final row in rows)
        AppNotification.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  @override
  Stream<NotificationChange> watch(String userId) {
    late final RealtimeChannel channel;
    final controller = StreamController<NotificationChange>(
      onCancel: () {
        _client.removeChannel(channel);
      },
    );
    channel = _client.channel('notifications:$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            if (controller.isClosed) return;
            final change = notificationChangeFromPayload(
              event: payload.eventType.name,
              newRecord: payload.newRecord,
              oldRecord: payload.oldRecord,
            );
            if (change != null) controller.add(change);
          },
        )
        .subscribe();
    return controller.stream;
  }

  @override
  Future<void> markRead(String id) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }

  @override
  Future<void> markAllRead(String userId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', userId)
        .isFilter('read_at', null);
  }

  @override
  Future<NotificationPreferences> fetchPreferences(String userId) async {
    final row = await _client
        .from('notification_preferences')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return NotificationPreferences.defaults(userId);
    return NotificationPreferences.fromJson(Map<String, dynamic>.from(row));
  }

  @override
  Future<NotificationPreferences> savePreferences(
    NotificationPreferences preferences,
  ) async {
    final row = await _client
        .from('notification_preferences')
        .upsert(preferences.toJson())
        .select()
        .single();
    return NotificationPreferences.fromJson(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) {
    return _client.rpc(
      'register_device_token',
      params: {'p_token': token, 'p_platform': platform},
    );
  }

  @override
  Future<void> deleteDeviceToken(String token) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client
        .from('device_tokens')
        .delete()
        .eq('token', token)
        .eq('user_id', userId);
  }
}
