import 'package:equatable/equatable.dart';

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.businessId,
    required this.userId,
    required this.title,
    required this.type,
    required this.eventKey,
    required this.createdAt,
    this.taskId,
    this.assignmentId,
    this.body,
    this.payload = const {},
    this.readAt,
  });

  final String id;
  final String businessId;
  final String userId;
  final String? taskId;
  final String? assignmentId;
  final String title;
  final String? body;
  final String type;
  final String eventKey;
  final Map<String, dynamic> payload;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final payloadRaw = json['payload'];
    return AppNotification(
      id: json['id'] as String,
      businessId: json['business_id'] as String,
      userId: json['user_id'] as String,
      taskId: json['task_id'] as String?,
      assignmentId: json['assignment_id'] as String?,
      title: json['title'] as String? ?? '',
      body: json['body'] as String?,
      type: json['type'] as String? ?? 'team_update',
      eventKey: json['event_key'] as String? ?? '',
      payload: payloadRaw is Map
          ? Map<String, dynamic>.from(payloadRaw)
          : const {},
      readAt: _date(json['read_at']),
      createdAt: _date(json['created_at']) ?? DateTime.now().toUtc(),
    );
  }

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      businessId: businessId,
      userId: userId,
      taskId: taskId,
      assignmentId: assignmentId,
      title: title,
      body: body,
      type: type,
      eventKey: eventKey,
      payload: payload,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    businessId,
    userId,
    taskId,
    assignmentId,
    title,
    body,
    type,
    eventKey,
    payload,
    readAt,
    createdAt,
  ];
}

DateTime? _date(Object? value) {
  if (value is DateTime) return value.toUtc();
  if (value is String && value.isNotEmpty) return DateTime.parse(value).toUtc();
  return null;
}
