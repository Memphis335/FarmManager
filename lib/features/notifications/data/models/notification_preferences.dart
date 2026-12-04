import 'package:equatable/equatable.dart';

/// Server copy of the account settings toggles.
///
/// Missing rows use the same defaults as the settings screen: reminders and
/// team updates on, daily summary off. [allowsType] matches
/// `public.notification_allowed`.
class NotificationPreferences extends Equatable {
  const NotificationPreferences({
    required this.userId,
    this.taskReminders = true,
    this.teamUpdates = true,
    this.dailySummary = false,
  });

  final String userId;
  final bool taskReminders;
  final bool teamUpdates;
  final bool dailySummary;

  factory NotificationPreferences.defaults(String userId) {
    return NotificationPreferences(userId: userId);
  }

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences(
      userId: json['user_id'] as String,
      taskReminders: json['task_reminders'] as bool? ?? true,
      teamUpdates: json['team_updates'] as bool? ?? true,
      dailySummary: json['daily_summary'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'task_reminders': taskReminders,
      'team_updates': teamUpdates,
      'daily_summary': dailySummary,
    };
  }

  bool allowsType(String type) {
    switch (type) {
      case 'task_due_soon':
      case 'task_overdue':
        return taskReminders;
      case 'daily_summary':
        return dailySummary;
      default:
        return teamUpdates;
    }
  }

  NotificationPreferences copyWith({
    bool? taskReminders,
    bool? teamUpdates,
    bool? dailySummary,
  }) {
    return NotificationPreferences(
      userId: userId,
      taskReminders: taskReminders ?? this.taskReminders,
      teamUpdates: teamUpdates ?? this.teamUpdates,
      dailySummary: dailySummary ?? this.dailySummary,
    );
  }

  @override
  List<Object?> get props => [userId, taskReminders, teamUpdates, dailySummary];
}
