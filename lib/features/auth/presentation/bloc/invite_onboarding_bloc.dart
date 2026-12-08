import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/invitation_preview.dart';
import '../../domain/invite_service.dart';
import '../../domain/pending_invite_store.dart';

part 'invite_onboarding_event.dart';
part 'invite_onboarding_state.dart';

class InviteOnboardingBloc
    extends Bloc<InviteOnboardingEvent, InviteOnboardingState> {
  InviteOnboardingBloc(
    this._inviteService, {
    PendingInviteStore? pendingInvites,
  }) : _pendingInvites = pendingInvites, // ignore: prefer_initializing_formals
       super(const InviteOnboardingInitial()) {
    on<InviteOnboardingStarted>(_onStarted);
    on<InviteOnboardingAcceptRequested>(_onAccept);
  }

  final InviteService _inviteService;
  final PendingInviteStore? _pendingInvites;

  Future<void> _onStarted(
    InviteOnboardingStarted event,
    Emitter<InviteOnboardingState> emit,
  ) async {
    emit(const InviteOnboardingLoading());
    // Keep the link token while the preview is in flight. A dead token is
    // rejected below so the guard can move on. A successful accept leaves the
    // token in place until the new membership is loaded; clearing it first
    // would send a still-membership-less user to company onboarding.
    _pendingInvites?.hold(event.token);
    try {
      final preview = await _inviteService.previewInvitation(event.token);
      if (preview == null) {
        _pendingInvites?.reject(event.token);
        emit(const InviteOnboardingFailure('Invitation invalid or expired'));
        return;
      }
      emit(InviteOnboardingLoaded(preview: preview, token: event.token));
    } catch (e) {
      emit(InviteOnboardingFailure(e.toString()));
    }
  }

  Future<void> _onAccept(
    InviteOnboardingAcceptRequested event,
    Emitter<InviteOnboardingState> emit,
  ) async {
    final current = state;
    if (current is! InviteOnboardingLoaded) return;

    emit(
      InviteOnboardingAccepting(preview: current.preview, token: current.token),
    );
    try {
      final membershipId = await _inviteService.completeInviteOnboarding(
        token: current.token,
        fullName: event.fullName,
        password: event.password,
      );
      emit(
        InviteOnboardingAccepted(
          preview: current.preview,
          membershipId: membershipId,
        ),
      );
    } catch (e) {
      emit(InviteOnboardingFailure(e.toString()));
    }
  }
}
