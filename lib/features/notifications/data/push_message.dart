class PushMessage {
  const PushMessage({this.title, this.body, this.taskId, this.notificationId});

  final String? title;
  final String? body;
  final String? taskId;
  final String? notificationId;

  String get display {
    final headline = title?.trim();
    final detail = body?.trim();
    if (headline != null &&
        headline.isNotEmpty &&
        detail != null &&
        detail.isNotEmpty) {
      return '$headline — $detail';
    }
    if (headline != null && headline.isNotEmpty) return headline;
    if (detail != null && detail.isNotEmpty) return detail;
    return 'New notification';
  }
}
