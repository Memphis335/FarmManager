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
    this.method = LoginMethod.email,
    this.contact = '',
    this.otp = '',
    this.status = LoginStatus.idle,
    this.message,
    this.error,
  });

  final LoginMethod method;
  final String contact;
  final String otp;
  final LoginStatus status;
  final String? message;
  final String? error;

  LoginState copyWith({
    LoginMethod? method,
    String? contact,
    String? otp,
    LoginStatus? status,
    String? message,
    String? error,
  }) {
    return LoginState(
      method: method ?? this.method,
      contact: contact ?? this.contact,
      otp: otp ?? this.otp,
      status: status ?? this.status,
      message: message,
      error: error,
    );
  }

  @override
  List<Object?> get props => [method, contact, otp, status, message, error];
}
