import 'package:farm_manager/core/theme/app_spacing.dart';
import 'package:farm_manager/core/theme/app_theme.dart';
import 'package:farm_manager/features/auth/domain/login_auth.dart';
import 'package:farm_manager/features/auth/presentation/bloc/login_bloc.dart';
import 'package:farm_manager/features/auth/presentation/pages/login_screen.dart';
import 'package:farm_manager/features/auth/presentation/widgets/google_sign_in_button.dart';
import 'package:farm_manager/features/auth/presentation/widgets/svg_path.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('light theme carries the farm palette and control themes', () {
    final theme = AppTheme.light();
    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.primary, const Color(0xFF1B4332));
    expect(theme.colorScheme.onPrimary, const Color(0xFFF7F4EC));
    expect(theme.colorScheme.secondary, const Color(0xFF8A5A2B));
    expect(theme.textTheme.bodyLarge?.fontFamily, AppFonts.body);
    expect(theme.textTheme.headlineSmall?.fontFamily, AppFonts.display);
    expect(theme.inputDecorationTheme.filled, isTrue);
    expect(
      theme.filledButtonTheme.style?.minimumSize?.resolve({}),
      const Size(64, 48),
    );
    expect(
      theme.outlinedButtonTheme.style?.minimumSize?.resolve({}),
      const Size(64, 48),
    );
    expect(AppSpacing.x1, 8);
    expect(AppSpacing.x4, 32);
  });

  test('Google mark paths stay inside the 48 view box', () {
    const sources = [
      'M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z',
      'M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z',
      'M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z',
      'M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z',
    ];
    for (final source in sources) {
      final bounds = parseSvgPath(source).getBounds();
      expect(bounds.width, greaterThan(10));
      expect(bounds.height, greaterThan(10));
      expect(bounds.left, greaterThanOrEqualTo(-1));
      expect(bounds.top, greaterThanOrEqualTo(-1));
      expect(bounds.right, lessThanOrEqualTo(49));
      expect(bounds.bottom, lessThanOrEqualTo(49));
    }
  });

  testWidgets('login screen rejects a bad email before calling auth', (
    tester,
  ) async {
    final auth = _FakeLoginAuth();
    await _pumpLogin(tester, auth, google: false);
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'not-an-email',
    );
    await tester.ensureVisible(find.byKey(const Key('login-send')));
    await tester.tap(find.byKey(const Key('login-send')));
    await tester.pump();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(auth.emails, isEmpty);
    expect(find.text('SMS'), findsNothing);
    expect(find.text('Mobile number'), findsNothing);
  });

  testWidgets('login screen sends an email code and reveals the OTP field', (
    tester,
  ) async {
    final auth = _FakeLoginAuth();
    await _pumpLogin(tester, auth, google: true);
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'sam@farm.test',
    );
    await tester.ensureVisible(find.byKey(const Key('login-send')));
    await tester.tap(find.byKey(const Key('login-send')));
    await _settle(tester);

    expect(auth.emails, ['sam@farm.test']);
    expect(find.byKey(const Key('login-otp')), findsOneWidget);
    expect(
      find.text('Check your email for a code or magic link'),
      findsOneWidget,
    );
    expect(find.byType(GoogleLogo), findsOneWidget);
    expect(find.text('or'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('login-verify')));
    await tester.tap(find.byKey(const Key('login-verify')));
    await tester.pump();
    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(auth.verifiedEmails, isEmpty);

    await tester.enterText(find.byKey(const Key('login-otp')), '12345');
    await tester.tap(find.byKey(const Key('login-verify')));
    await tester.pump();
    expect(find.text('The code is 6 digits'), findsOneWidget);
    expect(auth.verifiedEmails, isEmpty);
  });

  testWidgets('Google button asks the bloc and can be cancelled', (
    tester,
  ) async {
    final auth = _FakeLoginAuth()..googleResult = GoogleSignInResult.cancelled;
    final bloc = LoginBloc(auth);
    addTearDown(bloc.close);
    await _pumpLogin(tester, auth, google: true, bloc: bloc);
    await tester.ensureVisible(find.byKey(const Key('login-google')));
    await tester.tap(find.byKey(const Key('login-google')));
    await _settle(tester);

    expect(auth.googleRedirects, [isNull]);
    expect(bloc.state.status, LoginStatus.idle);
    expect(bloc.state.error, isNull);
  });

  testWidgets(
    'desktop login shows the hero and mobile keeps a compact header',
    (tester) async {
      final auth = _FakeLoginAuth();
      await _pumpLogin(tester, auth, google: true, size: const Size(1440, 900));
      expect(
        find.text('The calm command center for a working farm.'),
        findsOneWidget,
      );
      expect(
        find.text('Tasks, crews, and proof in one workspace'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('auth-brand-header')), findsNothing);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('auth-capture'))),
        const Size(1440, 900),
      );

      await tester.enterText(
        find.byKey(const Key('login-email')),
        'sam@farm.test',
      );
      await tester.ensureVisible(find.byKey(const Key('login-send')));
      await tester.tap(find.byKey(const Key('login-send')));
      await _settle(tester);
      expect(find.byKey(const Key('login-otp')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _pumpLogin(tester, auth, google: true, size: const Size(390, 844));
      expect(find.byKey(const Key('auth-brand-header')), findsOneWidget);
      expect(find.text('Field operations, in one place'), findsOneWidget);
      expect(
        find.text('The calm command center for a working farm.'),
        findsNothing,
      );
      expect(find.text('Sign in'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('auth-capture'))),
        const Size(390, 844),
      );
    },
  );
}

Future<void> _pumpLogin(
  WidgetTester tester,
  _FakeLoginAuth auth, {
  required bool google,
  LoginBloc? bloc,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final loginBloc = bloc ?? LoginBloc(auth);
  if (bloc == null) addTearDown(loginBloc.close);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        scrollbars: false,
      ),
      home: BlocProvider.value(
        value: loginBloc,
        child: LoginScreen(googleSignInEnabled: google),
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 400));
}

class _FakeLoginAuth implements LoginAuth {
  GoogleSignInResult googleResult = GoogleSignInResult.signedIn;

  final emails = <String>[];
  final googleRedirects = <String?>[];
  final verifiedEmails = <(String, String)>[];

  @override
  Future<void> requestEmailLogin({
    required String email,
    String? redirectAfterAuth,
  }) async {
    emails.add(email);
  }

  @override
  Future<GoogleSignInResult> requestGoogleLogin({
    String? redirectAfterAuth,
  }) async {
    googleRedirects.add(redirectAfterAuth);
    return googleResult;
  }

  @override
  Future<void> verifyEmailLogin({
    required String email,
    required String otp,
  }) async {
    verifiedEmails.add((email, otp));
  }
}
