import '../data/models/app_notification.dart';

class NotificationChange {
  const NotificationChange.upsert(this.notification) : removedId = null;

  const NotificationChange.remove(this.removedId) : notification = null;

  final AppNotification? notification;
  final String? removedId;
}

List<AppNotification> applyNotificationChange(
  List<AppNotification> current,
  NotificationChange change,
) {
  final incoming = change.notification;
  if (incoming != null) {
    final next = [
      for (final item in current)
        if (item.id != incoming.id) item,
      incoming,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next;
  }
  final removedId = change.removedId;
  if (removedId == null) return current;
  return [
    for (final item in current)
      if (item.id != removedId) item,
  ];
}

int unreadCountOf(Iterable<AppNotification> items) {
  var count = 0;
  for (final item in items) {
    if (item.isUnread) count++;
  }
  return count;
}

/// Task detail route when the row points at a task. Daily summaries return null.
String? taskPathFor(AppNotification notification) {
  final taskId = notification.taskId;
  if (taskId == null || taskId.isEmpty) return null;
  return '/tasks/$taskId';
}

NotificationChange? notificationChangeFromPayload({
  required String event,
  required Map<String, dynamic> newRecord,
  required Map<String, dynamic> oldRecord,
}) {
  try {
    switch (event) {
      case 'insert':
      case 'update':
        if (newRecord['id'] == null) return null;
        return NotificationChange.upsert(AppNotification.fromJson(newRecord));
      case 'delete':
        final id = (oldRecord['id'] ?? newRecord['id']) as String?;
        if (id == null || id.isEmpty) return null;
        return NotificationChange.remove(id);
      default:
        return null;
    }
  } catch (_) {
    return null;
  }
}

String formatNotificationTime(DateTime created, {DateTime? now}) {
  final local = created.toLocal();
  final clock = now ?? DateTime.now();
  final time =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  final sameDay =
      local.year == clock.year &&
      local.month == clock.month &&
      local.day == clock.day;
  if (sameDay) return time;
  return '${local.month}/${local.day} $time';
}
