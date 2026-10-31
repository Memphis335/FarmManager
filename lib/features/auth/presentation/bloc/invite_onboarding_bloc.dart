import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/invitation_preview.dart';
import '../../domain/invite_service.dart';

part 'invite_onboarding_event.dart';
part 'invite_onboarding_state.dart';

class InviteOnboardingBloc
    extends Bloc<InviteOnboardingEvent, InviteOnboardingState> {
  InviteOnboardingBloc(this._inviteService) : super(const InviteOnboardingInitial()) {
    on<InviteOnboardingStarted>(_onStarted);
    on<InviteOnboardingAcceptRequested>(_onAccept);
  }

  final InviteService _inviteService;

  Future<void> _onStarted(
    InviteOnboardingStarted event,
    Emitter<InviteOnboardingState> emit,
  ) async {
    emit(const InviteOnboardingLoading());
    try {
      final preview = await _inviteService.previewInvitation(event.token);
      if (preview == null) {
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

    emit(InviteOnboardingAccepting(preview: current.preview, token: current.token));
    try {
      final membershipId = await _inviteService.completeInviteOnboarding(
        token: current.token,
        fullName: event.fullName,
        password: event.password,
      );
      emit(InviteOnboardingAccepted(
        preview: current.preview,
        membershipId: membershipId,
      ));
    } catch (e) {
      emit(InviteOnboardingFailure(e.toString()));
    }
  }
}
