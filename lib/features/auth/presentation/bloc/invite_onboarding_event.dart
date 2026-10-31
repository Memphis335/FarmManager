part of 'invite_onboarding_bloc.dart';

sealed class InviteOnboardingEvent extends Equatable {
  const InviteOnboardingEvent();

  @override
  List<Object?> get props => [];
}

final class InviteOnboardingStarted extends InviteOnboardingEvent {
  const InviteOnboardingStarted(this.token);

  final String token;

  @override
  List<Object?> get props => [token];
}

final class InviteOnboardingAcceptRequested extends InviteOnboardingEvent {
  const InviteOnboardingAcceptRequested({this.fullName, this.password});

  final String? fullName;
  final String? password;

  @override
  List<Object?> get props => [fullName, password];
}
