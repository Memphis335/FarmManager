import 'dart:async';

import 'package:farm_manager/features/notifications/data/models/app_notification.dart';
import 'package:farm_manager/features/notifications/data/models/notification_preferences.dart';
import 'package:farm_manager/features/notifications/data/notification_repository.dart';
import 'package:farm_manager/features/notifications/domain/notification_logic.dart';
import 'package:farm_manager/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('notification rules', () {
    const prefs = NotificationPreferences(
      userId: 'user-1',
      taskReminders: false,
      teamUpdates: true,
      dailySummary: false,
    );

    test('fromJson reads task id, type, and payload', () {
      final notification = AppNotification.fromJson({
        'id': 'n1',
        'business_id': 'b1',
        'user_id': 'user-1',
        'task_id': 'task-1',
        'assignment_id': null,
        'title': 'Task due soon',
        'body': 'Check the fence',
        'type': 'task_due_soon',
        'event_key': 'task-due-soon:task-1',
        'payload': {'title': 'Check the fence'},
        'read_at': null,
        'created_at': '2026-06-15T15:00:00Z',
      });

      expect(notification.isUnread, isTrue);
      expect(notification.taskId, 'task-1');
      expect(taskPathFor(notification), '/tasks/task-1');
      expect(notification.payload['title'], 'Check the fence');
    });

    test('daily summary has no task route', () {
      final notification = _notification(
        id: 'n2',
        taskId: null,
        type: 'daily_summary',
      );
      expect(taskPathFor(notification), isNull);
    });

    test('preferences match notification_allowed categories', () {
      expect(prefs.allowsType('task_due_soon'), isFalse);
      expect(prefs.allowsType('task_overdue'), isFalse);
      expect(prefs.allowsType('task_assigned'), isTrue);
      expect(prefs.allowsType('task_approved'), isTrue);
      expect(prefs.allowsType('daily_summary'), isFalse);
      expect(
        prefs.copyWith(dailySummary: true).allowsType('daily_summary'),
        isTrue,
      );
    });

    test('realtime payload upserts, replaces, and removes', () {
      final first = _notification(id: 'n1');
      final read = first.copyWith(readAt: DateTime.utc(2026, 6, 15, 16));
      final applied = applyNotificationChange(
        [first],
        notificationChangeFromPayload(
          event: 'update',
          newRecord: {
            'id': 'n1',
            'business_id': 'b1',
            'user_id': 'user-1',
            'title': first.title,
            'type': first.type,
            'event_key': first.eventKey,
            'created_at': first.createdAt.toIso8601String(),
            'read_at': read.readAt!.toIso8601String(),
          },
          oldRecord: const {},
        )!,
      );
      expect(applied, hasLength(1));
      expect(applied.single.isUnread, isFalse);

      final withInsert = applyNotificationChange(
        applied,
        NotificationChange.upsert(
          _notification(id: 'n2', createdAt: DateTime.utc(2026, 6, 15, 18)),
        ),
      );
      expect(withInsert.map((item) => item.id), ['n2', 'n1']);
      expect(
        applyNotificationChange(
          withInsert,
          const NotificationChange.remove('n2'),
        ),
        [applied.single],
      );
    });

    test('malformed realtime payload is ignored', () {
      expect(
        notificationChangeFromPayload(
          event: 'insert',
          newRecord: const {'title': 'missing id'},
          oldRecord: const {},
        ),
        isNull,
      );
    });
  });

  group('NotificationsCubit', () {
    late _FakeNotificationRepository repository;
    late NotificationsCubit cubit;

    setUp(() {
      repository = _FakeNotificationRepository([
        _notification(id: 'unread'),
        _notification(id: 'read', readAt: DateTime.utc(2026, 6, 15, 12)),
      ]);
      cubit = NotificationsCubit(repository);
    });

    tearDown(() async {
      await cubit.close();
      await repository.changes.close();
    });

    test('load exposes the unread badge count', () async {
      await cubit.start('user-1');
      expect(cubit.state.status, NotificationsStatus.ready);
      expect(cubit.state.unreadCount, 1);
    });

    test(
      'opening a task notification marks it read and returns the task id',
      () async {
        await cubit.start('user-1');
        final taskId = await cubit.open(
          cubit.state.items.firstWhere((item) => item.id == 'unread'),
        );
        expect(taskId, 'task-1');
        expect(repository.marked, ['unread']);
        expect(cubit.state.unreadCount, 0);
      },
    );

    test('mark all read clears the badge and a failure restores it', () async {
      await cubit.start('user-1');
      await cubit.markAllRead();
      expect(repository.markedAll, ['user-1']);
      expect(cubit.state.unreadCount, 0);

      repository.failNext = true;
      repository.items = [_notification(id: 'unread')];
      await cubit.refresh();
      await cubit.markAllRead();
      expect(cubit.state.unreadCount, 1);
      expect(cubit.state.error, contains('save failed'));
    });

    test('realtime insert raises the unread count', () async {
      await cubit.start('user-1');
      final pending = cubit.stream.first;
      repository.changes.add(
        NotificationChange.upsert(
          _notification(id: 'live', createdAt: DateTime.utc(2026, 6, 15, 18)),
        ),
      );
      final next = await pending;
      expect(next.unreadCount, 2);
      expect(next.items.first.id, 'live');
    });

    test('fetch failure keeps the cubit usable', () async {
      repository.failFetch = true;
      await cubit.start('user-1');
      expect(cubit.state.status, NotificationsStatus.failure);
      expect(cubit.state.items, isEmpty);
    });
  });
}

AppNotification _notification({
  required String id,
  String? taskId = 'task-1',
  String type = 'task_assigned',
  DateTime? readAt,
  DateTime? createdAt,
}) {
  return AppNotification(
    id: id,
    businessId: 'b1',
    userId: 'user-1',
    taskId: taskId,
    title: 'New task assigned',
    body: 'Check the fence',
    type: type,
    eventKey: 'event-$id',
    createdAt: createdAt ?? DateTime.utc(2026, 6, 15, 15),
    readAt: readAt,
  );
}

class _FakeNotificationRepository implements NotificationRepository {
  _FakeNotificationRepository(this.items);

  List<AppNotification> items;
  final changes = StreamController<NotificationChange>.broadcast();
  final marked = <String>[];
  final markedAll = <String>[];
  bool failNext = false;
  bool failFetch = false;

  @override
  Future<List<AppNotification>> fetchMine() async {
    if (failFetch) throw StateError('offline');
    return List<AppNotification>.of(items);
  }

  @override
  Stream<NotificationChange> watch(String userId) => changes.stream;

  @override
  Future<void> markRead(String id) async {
    marked.add(id);
  }

  @override
  Future<void> markAllRead(String userId) async {
    if (failNext) {
      failNext = false;
      throw StateError('save failed');
    }
    markedAll.add(userId);
  }

  @override
  Future<NotificationPreferences> fetchPreferences(String userId) async {
    return NotificationPreferences.defaults(userId);
  }

  @override
  Future<NotificationPreferences> savePreferences(
    NotificationPreferences preferences,
  ) async {
    return preferences;
  }

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) async {}

  @override
  Future<void> deleteDeviceToken(String token) async {}
}
