import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/session/session_cubit.dart';
import '../data/push_message.dart';
import '../data/push_notification_service.dart';
import 'bloc/notifications_cubit.dart';

/// Starts the inbox subscription when a session is ready and shows foreground pushes.
class NotificationsBinder extends StatefulWidget {
  const NotificationsBinder({
    super.key,
    required this.push,
    required this.child,
  });

  final PushNotificationService push;
  final Widget child;

  @override
  State<NotificationsBinder> createState() => _NotificationsBinderState();
}

class _NotificationsBinderState extends State<NotificationsBinder> {
  StreamSubscription<PushMessage>? _foregroundSub;

  @override
  void initState() {
    super.initState();
    widget.push.attachOpenHandler((taskId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.go('/tasks/$taskId');
      });
    });
    _foregroundSub = widget.push.foregroundMessages.listen(_showForeground);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sync(context.read<SessionCubit>().state);
    });
  }

  @override
  void dispose() {
    _foregroundSub?.cancel();
    super.dispose();
  }

  void _sync(SessionState state) {
    final cubit = context.read<NotificationsCubit>();
    final userId = state.profile?.id;
    if (state.status == SessionStatus.authenticated && userId != null) {
      cubit.start(userId);
    } else if (state.status == SessionStatus.unauthenticated) {
      cubit.reset();
    }
  }

  void _showForeground(PushMessage message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message.display),
          action: message.taskId == null
              ? null
              : SnackBarAction(
                  label: 'Open',
                  onPressed: () => context.go('/tasks/${message.taskId}'),
                ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SessionCubit, SessionState>(
      listenWhen: (previous, next) =>
          previous.status != next.status ||
          previous.profile?.id != next.profile?.id,
      listener: (context, state) => _sync(state),
      child: widget.child,
    );
  }
}
