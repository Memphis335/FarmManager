import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/auth_redirect.dart';
import '../../domain/auth_service.dart';

part 'login_event.dart';
part 'login_state.dart';

class LoginBloc extends Bloc<LoginEvent, LoginState> {
  LoginBloc(this._authService) : super(const LoginState()) {
    on<LoginMethodChanged>(_onMethodChanged);
    on<LoginContactChanged>(_onContactChanged);
    on<LoginOtpChanged>(_onOtpChanged);
    on<LoginSendOtpRequested>(_onSendOtp);
    on<LoginVerifyOtpRequested>(_onVerifyOtp);
    on<LoginGoogleRequested>(_onGoogle);
  }

  final AuthService _authService;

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
        await _authService.requestEmailLogin(
          email: state.contact.trim(),
          redirectAfterAuth: AuthRedirect.resolve(),
        );
      } else {
        await _authService.requestPhoneLogin(phone: state.contact.trim());
      }
      final hint = state.method == LoginMethod.email
          ? (kIsWeb
              ? 'Open Inbucket, then use the 6-digit code here or click the magic link'
              : 'Check your email for a code or magic link')
          : 'Check your phone for a code';
      emit(state.copyWith(
        status: LoginStatus.otpSent,
        message: hint,
      ));
    } catch (e) {
      emit(state.copyWith(status: LoginStatus.failure, error: e.toString()));
    }
  }

  Future<void> _onVerifyOtp(
    LoginVerifyOtpRequested event,
    Emitter<LoginState> emit,
  ) async {
    emit(state.copyWith(status: LoginStatus.verifying, error: null));
    try {
      if (state.method == LoginMethod.email) {
        await _authService.verifyEmailLogin(
          email: state.contact.trim(),
          otp: state.otp.trim(),
        );
      } else {
        await _authService.verifyPhoneLogin(
          phone: state.contact.trim(),
          otp: state.otp.trim(),
        );
      }
      emit(state.copyWith(status: LoginStatus.success));
    } catch (e) {
      emit(state.copyWith(status: LoginStatus.failure, error: e.toString()));
    }
  }

  Future<void> _onGoogle(
    LoginGoogleRequested event,
    Emitter<LoginState> emit,
  ) async {
    emit(state.copyWith(status: LoginStatus.sending, error: null));
    try {
      await _authService.requestGoogleLogin();
      emit(state.copyWith(
        status: LoginStatus.otpSent,
        message: 'Continue with Google in the opened window, then return here.',
      ));
    } catch (e) {
      emit(state.copyWith(status: LoginStatus.failure, error: e.toString()));
    }
  }
}
