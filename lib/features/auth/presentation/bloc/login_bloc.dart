import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/login_auth.dart';

part 'login_event.dart';
part 'login_state.dart';

class LoginBloc extends Bloc<LoginEvent, LoginState> {
  LoginBloc(this._auth, {this.redirectAfterAuth}) : super(const LoginState()) {
    on<LoginMethodChanged>(_onMethodChanged);
    on<LoginContactChanged>(_onContactChanged);
    on<LoginOtpChanged>(_onOtpChanged);
    on<LoginSendOtpRequested>(_onSendOtp);
    on<LoginVerifyOtpRequested>(_onVerifyOtp);
    on<LoginGoogleRequested>(_onGoogle);
  }

  final LoginAuth _auth;

  /// Absolute URL to return to after Google or a magic link. Invite acceptance
  /// passes the `/invite?token=` URL. Null keeps the usual app origin.
  final String? redirectAfterAuth;

  void _onMethodChanged(LoginMethodChanged event, Emitter<LoginState> emit) {
    emit(state.copyWith(method: event.method, message: null, error: null));
  }

  void _onContactChanged(LoginContactChanged event, Emitter<LoginState> emit) {
    emit(state.copyWith(contact: event.contact, error: null));
  }

  void _onOtpChanged(LoginOtpChanged event, Emitter<LoginState> emit) {
    emit(state.copyWith(otp: event.otp, error: null));
  }

  Future<void> _onSendOtp(
    LoginSendOtpRequested event,
    Emitter<LoginState> emit,
  ) async {
    emit(state.copyWith(status: LoginStatus.sending, error: null));
    try {
      if (state.method == LoginMethod.email) {
        await _auth.requestEmailLogin(
          email: state.contact.trim(),
          redirectAfterAuth: redirectAfterAuth,
        );
      } else {
        await _auth.requestPhoneLogin(phone: state.contact.trim());
      }
      final hint = state.method == LoginMethod.email
          ? (kIsWeb
                ? 'Open Inbucket, then use the 6-digit code here or click the magic link'
                : 'Check your email for a code or magic link')
          : 'Check your phone for a code';
      emit(state.copyWith(status: LoginStatus.otpSent, message: hint));
    } catch (e) {
      emit(state.copyWith(status: LoginStatus.failure, error: _loginError(e)));
    }
  }

  Future<void> _onVerifyOtp(
    LoginVerifyOtpRequested event,
    Emitter<LoginState> emit,
  ) async {
    emit(state.copyWith(status: LoginStatus.verifying, error: null));
    try {
      if (state.method == LoginMethod.email) {
        await _auth.verifyEmailLogin(
          email: state.contact.trim(),
          otp: state.otp.trim(),
        );
      } else {
        await _auth.verifyPhoneLogin(
          phone: state.contact.trim(),
          otp: state.otp.trim(),
        );
      }
      emit(state.copyWith(status: LoginStatus.success));
    } catch (e) {
      emit(state.copyWith(status: LoginStatus.failure, error: _loginError(e)));
    }
  }

  Future<void> _onGoogle(
    LoginGoogleRequested event,
    Emitter<LoginState> emit,
  ) async {
    emit(state.copyWith(status: LoginStatus.awaitingGoogle, error: null));
    try {
      final result = await _auth.requestGoogleLogin(
        redirectAfterAuth: redirectAfterAuth,
      );
      switch (result) {
        case GoogleSignInResult.signedIn:
          emit(state.copyWith(status: LoginStatus.success));
        case GoogleSignInResult.redirectStarted:
          emit(
            state.copyWith(
              status: LoginStatus.awaitingGoogle,
              message: 'Continue with Google. Farm Manager opens again when sign-in finishes.',
            ),
          );
        case GoogleSignInResult.cancelled:
          emit(state.copyWith(status: LoginStatus.idle));
      }
    } catch (e) {
      emit(state.copyWith(status: LoginStatus.failure, error: _loginError(e)));
    }
  }
}

String _loginError(Object error) {
  if (error is StateError) return error.message;
  return error.toString();
}
