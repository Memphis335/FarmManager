import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../bloc/notifications_cubit.dart';

class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.watch<NotificationsCubit>().state.unreadCount;
    final label = count > 9 ? '9+' : '$count';
    return IconButton(
      tooltip: count == 0 ? 'Notifications' : '$count unread',
      onPressed: () => context.go('/inbox'),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(label),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
