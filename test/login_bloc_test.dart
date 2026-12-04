import 'package:farm_manager/core/constants/app_constants.dart';
import 'package:farm_manager/features/auth/domain/login_auth.dart';
import 'package:farm_manager/features/auth/presentation/bloc/login_bloc.dart';
import 'package:farm_manager/features/auth/presentation/pages/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LoginState defaults to email method', () {
    const state = LoginState();
    expect(state.method, LoginMethod.email);
    expect(state.status, LoginStatus.idle);
  });

  test('Google button stays hidden when client IDs are unset', () {
    expect(AppConstants.googleWebClientId, isEmpty);
    expect(AppConstants.googleIosClientId, isEmpty);
    expect(AppConstants.isGoogleSignInConfigured, isFalse);
  });

  testWidgets('login screen hides Google without client IDs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => LoginBloc(_FakeLoginAuth()),
          child: const LoginScreen(),
        ),
      ),
    );

    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text('Send code / magic link'), findsOneWidget);
    expect(find.text('SMS'), findsOneWidget);
  });

  test('native Google sign-in emits success', () async {
    final auth = _FakeLoginAuth();
    final bloc = LoginBloc(
      auth,
      redirectAfterAuth: 'http://localhost:8080/invite?token=abc',
    );
    final statuses = <LoginStatus>[];
    final sub = bloc.stream.listen((state) => statuses.add(state.status));

    bloc.add(const LoginGoogleRequested());
    await bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.success,
    );

    expect(statuses, [LoginStatus.awaitingGoogle, LoginStatus.success]);
    expect(auth.googleRedirects, ['http://localhost:8080/invite?token=abc']);
    expect(bloc.state.error, isNull);
    await sub.cancel();
    await bloc.close();
  });

  test('web Google sign-in waits instead of finishing', () async {
    final auth = _FakeLoginAuth()
      ..googleResult = GoogleSignInResult.redirectStarted;
    final bloc = LoginBloc(auth);
    final done = bloc.stream.firstWhere(
      (state) => state.message != null || state.status == LoginStatus.failure,
    );

    bloc.add(const LoginGoogleRequested());
    final state = await done;

    expect(state.status, LoginStatus.awaitingGoogle);
    expect(state.message, contains('Continue with Google'));
    expect(auth.googleRedirects, [isNull]);
    await bloc.close();
  });

  test('closing the Google prompt returns to idle', () async {
    final auth = _FakeLoginAuth()..googleResult = GoogleSignInResult.cancelled;
    final bloc = LoginBloc(auth);
    bloc.add(const LoginContactChanged('sam@farm.test'));
    await bloc.stream.firstWhere((state) => state.contact == 'sam@farm.test');

    final done = bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.idle,
    );
    bloc.add(const LoginGoogleRequested());
    final state = await done;

    expect(state.status, LoginStatus.idle);
    expect(state.error, isNull);
    expect(state.contact, 'sam@farm.test');
    await bloc.close();
  });

  test('Google failure is shown and is not success', () async {
    final auth = _FakeLoginAuth()
      ..googleError = StateError(
        'Google sign-in is not set up for this build.',
      );
    final bloc = LoginBloc(auth);
    final done = bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.failure,
    );

    bloc.add(const LoginGoogleRequested());
    final state = await done;

    expect(state.status, LoginStatus.failure);
    expect(state.error, 'Google sign-in is not set up for this build.');
    await bloc.close();
  });

  test('email code keeps the invite redirect and then succeeds', () async {
    final auth = _FakeLoginAuth();
    final bloc = LoginBloc(
      auth,
      redirectAfterAuth: 'http://localhost:8080/invite?token=abc',
    );

    bloc.add(const LoginContactChanged('sam@farm.test'));
    bloc.add(const LoginSendOtpRequested());
    await bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.otpSent,
    );
    expect(auth.emailRedirects, ['http://localhost:8080/invite?token=abc']);
    expect(auth.emails, ['sam@farm.test']);

    bloc.add(const LoginOtpChanged('123456'));
    bloc.add(const LoginVerifyOtpRequested());
    await bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.success,
    );
    expect(auth.verifiedEmails, [('sam@farm.test', '123456')]);
    await bloc.close();
  });

  test('phone code still signs in', () async {
    final auth = _FakeLoginAuth();
    final bloc = LoginBloc(auth);

    bloc.add(const LoginMethodChanged(LoginMethod.phone));
    bloc.add(const LoginContactChanged('+15551212'));
    bloc.add(const LoginSendOtpRequested());
    await bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.otpSent,
    );
    expect(bloc.state.message, 'Check your phone for a code');
    expect(auth.phones, ['+15551212']);

    bloc.add(const LoginOtpChanged('654321'));
    bloc.add(const LoginVerifyOtpRequested());
    await bloc.stream.firstWhere(
      (state) => state.status == LoginStatus.success,
    );
    expect(auth.verifiedPhones, [('+15551212', '654321')]);
    await bloc.close();
  });
}

class _FakeLoginAuth implements LoginAuth {
  GoogleSignInResult googleResult = GoogleSignInResult.signedIn;
  Object? googleError;

  final emails = <String>[];
  final emailRedirects = <String?>[];
  final phones = <String>[];
  final googleRedirects = <String?>[];
  final verifiedEmails = <(String, String)>[];
  final verifiedPhones = <(String, String)>[];

  @override
  Future<void> requestEmailLogin({
    required String email,
    String? redirectAfterAuth,
  }) async {
    emails.add(email);
    emailRedirects.add(redirectAfterAuth);
  }

  @override
  Future<void> requestPhoneLogin({required String phone}) async {
    phones.add(phone);
  }

  @override
  Future<GoogleSignInResult> requestGoogleLogin({
    String? redirectAfterAuth,
  }) async {
    googleRedirects.add(redirectAfterAuth);
    final error = googleError;
    if (error != null) throw error;
    return googleResult;
  }

  @override
  Future<void> verifyEmailLogin({
    required String email,
    required String otp,
  }) async {
    verifiedEmails.add((email, otp));
  }

  @override
  Future<void> verifyPhoneLogin({
    required String phone,
    required String otp,
  }) async {
    verifiedPhones.add((phone, otp));
  }
}
