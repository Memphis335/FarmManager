import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
        await _authService.requestEmailLogin(email: state.contact.trim());
      } else {
        await _authService.requestPhoneLogin(phone: state.contact.trim());
      }
      emit(state.copyWith(
        status: LoginStatus.otpSent,
        message: 'Check your ${state.method.name} for a code or magic link',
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
}
