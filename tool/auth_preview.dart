import 'package:farm_manager/core/theme/app_theme.dart';
import 'package:farm_manager/features/auth/domain/login_auth.dart';
import 'package:farm_manager/features/auth/presentation/bloc/login_bloc.dart';
import 'package:farm_manager/features/auth/presentation/pages/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Screenshot harness for the sign-in screen.
///
/// `flutter build web -t tool/auth_preview.dart`
/// Open `/?step=code` to show the one-time-code step.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bloc = LoginBloc(_PreviewAuth());
  if (Uri.base.queryParameters['step'] == 'code') {
    bloc
      ..add(const LoginContactChanged('sam@farm.test'))
      ..add(const LoginOtpChanged('482913'))
      ..add(const LoginSendOtpRequested());
    await bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.otpSent,
    );
  }
  runApp(AuthPreviewApp(bloc: bloc));
}

class AuthPreviewApp extends StatelessWidget {
  const AuthPreviewApp({super.key, required this.bloc});

  final LoginBloc bloc;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Farm Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: BlocProvider.value(
        value: bloc,
        child: const LoginScreen(googleSignInEnabled: true),
      ),
    );
  }
}

class _PreviewAuth implements LoginAuth {
  @override
  Future<void> requestEmailLogin({
    required String email,
    String? redirectAfterAuth,
  }) async {}

  @override
  Future<GoogleSignInResult> requestGoogleLogin({
    String? redirectAfterAuth,
  }) async {
    return GoogleSignInResult.redirectStarted;
  }

  @override
  Future<void> verifyEmailLogin({
    required String email,
    required String otp,
  }) async {}
}
