import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/auth/data/models/user_profile.dart';
import '../../features/auth/domain/auth_service.dart';
import '../../features/auth/domain/pending_invite_store.dart';
import '../../features/business/data/models/business_model.dart';
import '../../features/business/domain/business_service.dart';

part 'session_state.dart';

class SessionCubit extends Cubit<SessionState> {
  factory SessionCubit({
    required AuthService authService,
    required BusinessService businessService,
    List<Future<void> Function()> beforeSignOut = const [],
    PendingInviteStore? pendingInvites,
    Future<String?> Function()? pendingInviteForCurrentUser,
  }) {
    return SessionCubit._(
      authService: authService,
      businessService: businessService,
      beforeSignOut: beforeSignOut,
      pendingInvites: pendingInvites,
      pendingInviteForCurrentUser: pendingInviteForCurrentUser,
    );
  }

  SessionCubit._({
    required this._authService,
    required this._businessService,
    this.beforeSignOut = const [],
    this.pendingInvites,
    this.pendingInviteForCurrentUser,
  }) : super(const SessionState.initial());

  /// Already-authenticated session for widget tests, with no auth client.
  @visibleForTesting
  SessionCubit.seeded(super.initialState)
    : _authService = null,
      _businessService = null,
      beforeSignOut = const [],
      pendingInvites = null,
      pendingInviteForCurrentUser = null;

  final AuthService? _authService;
  final BusinessService? _businessService;

  /// Runs while the session is still valid, for example to drop a device token.
  final List<Future<void> Function()> beforeSignOut;

  /// Set while a membership-less user still has an invitation to accept.
  final PendingInviteStore? pendingInvites;

  /// Looks up a pending invitation for the signed-in email.
  final Future<String?> Function()? pendingInviteForCurrentUser;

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
      await _syncPendingInvite(hasBusiness: businesses.isNotEmpty);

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

  /// Drops a stored invite once the user is in a workspace. Otherwise fills it
  /// from the signed-in email when this visit did not open an invite link.
  Future<void> _syncPendingInvite({required bool hasBusiness}) async {
    final store = pendingInvites;
    if (store == null) return;
    if (hasBusiness) {
      store.clear();
      return;
    }
    if (store.capturedFromLaunch && store.token != null) return;
    final lookup = pendingInviteForCurrentUser;
    if (lookup == null) return;
    try {
      final token = await lookup();
      if (token != null && token.isNotEmpty) store.remember(token);
    } catch (_) {
      // The link token, when one was stored, still blocks company onboarding.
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
