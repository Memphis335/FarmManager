import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/auth/data/models/user_profile.dart';
import '../../features/auth/domain/auth_service.dart';
import '../../features/business/data/models/business_model.dart';
import '../../features/business/domain/business_service.dart';

part 'session_state.dart';

class SessionCubit extends Cubit<SessionState> {
  factory SessionCubit({
    required AuthService authService,
    required BusinessService businessService,
    List<Future<void> Function()> beforeSignOut = const [],
  }) {
    return SessionCubit._(
      authService: authService,
      businessService: businessService,
      beforeSignOut: beforeSignOut,
    );
  }

  SessionCubit._({
    required this._authService,
    required this._businessService,
    this.beforeSignOut = const [],
  }) : super(const SessionState.initial());

  /// Already-authenticated session for widget tests, with no auth client.
  @visibleForTesting
  SessionCubit.seeded(super.initialState)
    : _authService = null,
      _businessService = null,
      beforeSignOut = const [];

  final AuthService? _authService;
  final BusinessService? _businessService;

  /// Runs while the session is still valid, for example to drop a device token.
  final List<Future<void> Function()> beforeSignOut;

  AuthService get _auth {
    final service = _authService;
    if (service == null) {
      throw StateError('This session has no auth client');
    }
    return service;
  }

  BusinessService get _business {
    final service = _businessService;
    if (service == null) {
      throw StateError('This session has no business client');
    }
    return service;
  }

  Future<void> refresh() async {
    final authService = _auth;
    if (!authService.isSignedIn) {
      emit(const SessionState.unauthenticated());
      return;
    }

    emit(state.copyWith(status: SessionStatus.loading));
    try {
      final profile = await authService.getCurrentProfile();
      final userId = authService.currentUserId!;
      final businesses = await _business.listBusinesses(userId);
      BusinessModel? selected = state.selectedBusiness;
      if (selected != null && !businesses.any((b) => b.id == selected!.id)) {
        selected = null;
      }
      selected ??= businesses.isNotEmpty ? businesses.first : null;

      emit(
        SessionState.authenticated(
          profile: profile,
          businesses: businesses,
          selectedBusiness: selected,
        ),
      );
    } catch (e) {
      emit(SessionState.failure(e.toString()));
    }
  }

  void selectBusiness(BusinessModel business) {
    if (state.status != SessionStatus.authenticated) return;
    emit(state.copyWith(selectedBusiness: business));
  }

  Future<void> signOut() async {
    for (final hook in beforeSignOut) {
      try {
        await hook();
      } catch (_) {
        // Sign-out still proceeds if a side effect fails.
      }
    }
    await _auth.signOut();
    emit(const SessionState.unauthenticated());
  }
}
