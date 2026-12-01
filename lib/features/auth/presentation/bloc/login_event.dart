part of 'login_bloc.dart';

enum LoginMethod { email, phone }

sealed class LoginEvent extends Equatable {
  const LoginEvent();

  @override
  List<Object?> get props => [];
}

final class LoginMethodChanged extends LoginEvent {
  const LoginMethodChanged(this.method);

  final LoginMethod method;

  @override
  List<Object?> get props => [method];
}

final class LoginContactChanged extends LoginEvent {
  const LoginContactChanged(this.contact);

  final String contact;

  @override
  List<Object?> get props => [contact];
}

final class LoginOtpChanged extends LoginEvent {
  const LoginOtpChanged(this.otp);

  final String otp;

  @override
  List<Object?> get props => [otp];
}

final class LoginSendOtpRequested extends LoginEvent {
  const LoginSendOtpRequested();
}

final class LoginVerifyOtpRequested extends LoginEvent {
  const LoginVerifyOtpRequested();
}

final class LoginGoogleRequested extends LoginEvent {
  const LoginGoogleRequested();
}
