import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/auth/data/models/user_profile.dart';
import '../../features/auth/domain/auth_service.dart';
import '../../features/business/data/models/business_model.dart';
import '../../features/business/domain/business_service.dart';

part 'session_state.dart';

class SessionCubit extends Cubit<SessionState> {
  SessionCubit({
    required this.authService,
    required this.businessService,
    this.beforeSignOut = const [],
  }) : super(const SessionState.initial());

  final AuthService authService;
  final BusinessService businessService;

  /// Runs while the session is still valid, for example to drop a device token.
  final List<Future<void> Function()> beforeSignOut;

  Future<void> refresh() async {
    if (!authService.isSignedIn) {
      emit(const SessionState.unauthenticated());
      return;
    }

    emit(state.copyWith(status: SessionStatus.loading));
    try {
      final profile = await authService.getCurrentProfile();
      final userId = authService.currentUserId!;
      final businesses = await businessService.listBusinesses(userId);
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
    await authService.signOut();
    emit(const SessionState.unauthenticated());
  }
}
