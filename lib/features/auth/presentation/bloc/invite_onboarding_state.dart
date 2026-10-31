part of 'invite_onboarding_bloc.dart';

sealed class InviteOnboardingState extends Equatable {
  const InviteOnboardingState();

  @override
  List<Object?> get props => [];
}

final class InviteOnboardingInitial extends InviteOnboardingState {
  const InviteOnboardingInitial();
}

final class InviteOnboardingLoading extends InviteOnboardingState {
  const InviteOnboardingLoading();
}

final class InviteOnboardingLoaded extends InviteOnboardingState {
  const InviteOnboardingLoaded({required this.preview, required this.token});

  final InvitationPreview preview;
  final String token;

  @override
  List<Object?> get props => [preview, token];
}

final class InviteOnboardingAccepting extends InviteOnboardingState {
  const InviteOnboardingAccepting({required this.preview, required this.token});

  final InvitationPreview preview;
  final String token;

  @override
  List<Object?> get props => [preview, token];
}

final class InviteOnboardingAccepted extends InviteOnboardingState {
  const InviteOnboardingAccepted({
    required this.preview,
    required this.membershipId,
  });

  final InvitationPreview preview;
  final String membershipId;

  @override
  List<Object?> get props => [preview, membershipId];
}

final class InviteOnboardingFailure extends InviteOnboardingState {
  const InviteOnboardingFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
