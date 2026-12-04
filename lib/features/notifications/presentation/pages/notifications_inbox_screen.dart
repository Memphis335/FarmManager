import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/presentation/widgets/surface_card.dart';
import '../../../../core/theme/web_palette.dart';
import '../../data/models/app_notification.dart';
import '../../domain/notification_logic.dart';
import '../bloc/notifications_cubit.dart';

class NotificationsInboxScreen extends StatelessWidget {
  const NotificationsInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        final cubit = context.read<NotificationsCubit>();
        return ListView(
          padding: const EdgeInsets.all(28),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SurfaceCard(
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Notifications',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Assignments, reviews, and reminders',
                                  style: TextStyle(color: WebPalette.muted),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: state.unreadCount == 0
                                ? null
                                : cubit.markAllRead,
                            child: const Text('Mark all read'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (state.status == NotificationsStatus.loading &&
                        state.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (state.status == NotificationsStatus.failure &&
                        state.items.isEmpty)
                      SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(state.error ?? 'Could not load notifications'),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: cubit.refresh,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      )
                    else if (state.items.isEmpty)
                      const SurfaceCard(
                        child: Text(
                          'You are caught up. New assignments and reminders will show up here.',
                          style: TextStyle(color: WebPalette.muted),
                        ),
                      )
                    else
                      for (final item in state.items) ...[
                        _NotificationTile(item: item),
                        const SizedBox(height: 8),
                      ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item});

  final AppNotification item;

  @override
  Widget build(BuildContext context) {
    final unread = item.isUnread;
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: unread ? WebPalette.navSelected : WebPalette.field,
          child: Icon(
            _iconFor(item.type),
            color: unread ? WebPalette.primaryDeep : WebPalette.muted,
            size: 20,
          ),
        ),
        title: Text(
          item.title,
          style: TextStyle(
            fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        subtitle: Text(
          [
            if (item.body != null && item.body!.trim().isNotEmpty)
              item.body!.trim(),
            formatNotificationTime(item.createdAt),
          ].join(' · '),
        ),
        trailing: unread
            ? const Icon(Icons.circle, size: 10, color: WebPalette.primary)
            : null,
        onTap: () async {
          final taskId = await context.read<NotificationsCubit>().open(item);
          if (!context.mounted || taskId == null || taskId.isEmpty) return;
          context.go('/tasks/$taskId');
        },
      ),
    );
  }
}

IconData _iconFor(String type) {
  switch (type) {
    case 'task_due_soon':
    case 'task_overdue':
      return Icons.schedule;
    case 'task_approved':
      return Icons.check_circle_outline;
    case 'task_rejected':
      return Icons.replay;
    case 'daily_summary':
      return Icons.wb_sunny_outlined;
    case 'task_assigned':
      return Icons.assignment_outlined;
    default:
      return Icons.notifications_outlined;
  }
}
