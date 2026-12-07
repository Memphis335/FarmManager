part of 'login_bloc.dart';

enum LoginStatus {
  idle,
  sending,
  otpSent,
  verifying,
  awaitingGoogle,
  success,
  failure,
}

class LoginState extends Equatable {
  const LoginState({
    this.contact = '',
    this.otp = '',
    this.status = LoginStatus.idle,
    this.message,
    this.error,
  });

  final String contact;
  final String otp;
  final LoginStatus status;
  final String? message;
  final String? error;

  LoginState copyWith({
    String? contact,
    String? otp,
    LoginStatus? status,
    String? message,
    String? error,
  }) {
    return LoginState(
      contact: contact ?? this.contact,
      otp: otp ?? this.otp,
      status: status ?? this.status,
      message: message,
      error: error,
    );
  }

  @override
  List<Object?> get props => [contact, otp, status, message, error];
}
