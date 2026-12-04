import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/app_notification.dart';
import '../../data/notification_repository.dart';
import '../../domain/notification_logic.dart';

part 'notifications_state.dart';

class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(this._repository)
    : super(const NotificationsState.initial());

  final NotificationRepository _repository;
  StreamSubscription<NotificationChange>? _changes;
  String? _userId;

  Future<void> start(String userId) async {
    if (_userId == userId && _changes != null) {
      await refresh();
      return;
    }
    await _changes?.cancel();
    _userId = userId;
    await refresh();
    _changes = _repository
        .watch(userId)
        .listen(
          (change) {
            emit(
              state.copyWith(
                status: NotificationsStatus.ready,
                items: applyNotificationChange(state.items, change),
                clearError: true,
              ),
            );
          },
          onError: (Object error) {
            emit(state.copyWith(error: error.toString()));
          },
        );
  }

  Future<void> refresh() async {
    emit(state.copyWith(status: NotificationsStatus.loading, clearError: true));
    try {
      final items = await _repository.fetchMine();
      emit(
        state.copyWith(
          status: NotificationsStatus.ready,
          items: items,
          clearError: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: NotificationsStatus.failure,
          error: error.toString(),
        ),
      );
    }
  }

  Future<void> markRead(String id) async {
    final current = state.items;
    final index = current.indexWhere((item) => item.id == id);
    if (index < 0 || !current[index].isUnread) return;
    final next = [...current];
    next[index] = current[index].copyWith(readAt: DateTime.now().toUtc());
    emit(
      state.copyWith(
        status: NotificationsStatus.ready,
        items: next,
        clearError: true,
      ),
    );
    try {
      await _repository.markRead(id);
    } catch (error) {
      emit(state.copyWith(items: current, error: error.toString()));
    }
  }

  Future<void> markAllRead() async {
    final userId = _userId;
    if (userId == null || state.unreadCount == 0) return;
    final current = state.items;
    final readAt = DateTime.now().toUtc();
    emit(
      state.copyWith(
        status: NotificationsStatus.ready,
        items: [
          for (final item in current)
            item.isUnread ? item.copyWith(readAt: readAt) : item,
        ],
        clearError: true,
      ),
    );
    try {
      await _repository.markAllRead(userId);
    } catch (error) {
      emit(state.copyWith(items: current, error: error.toString()));
    }
  }

  /// Marks [notification] read. Returns the task id when the row can open one.
  Future<String?> open(AppNotification notification) async {
    if (notification.isUnread) {
      await markRead(notification.id);
    }
    return notification.taskId;
  }

  void reset() {
    _changes?.cancel();
    _changes = null;
    _userId = null;
    emit(const NotificationsState.initial());
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
