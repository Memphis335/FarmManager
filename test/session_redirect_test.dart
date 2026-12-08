import 'package:farm_manager/core/router/session_redirect.dart';
import 'package:farm_manager/core/session/session_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  const token = 'abc';
  const invite = '/invite?token=abc';

  String? redirect({
    required bool signedIn,
    required String location,
    SessionStatus status = SessionStatus.authenticated,
    bool hasBusinesses = false,
    String? pendingInviteToken,
  }) {
    return SessionRedirect.resolve(
      signedIn: signedIn,
      uri: Uri.parse(location),
      sessionStatus: status,
      hasBusinesses: hasBusinesses,
      pendingInviteToken: pendingInviteToken,
    );
  }

  test(
    'membership-less user with a pending invite skips company onboarding',
    () {
      expect(
        redirect(signedIn: true, location: '/home', pendingInviteToken: token),
        invite,
      );
      expect(
        redirect(
          signedIn: true,
          location: '/onboard',
          pendingInviteToken: token,
        ),
        invite,
      );
      expect(
        redirect(
          signedIn: true,
          location: '/settings',
          pendingInviteToken: token,
        ),
        invite,
      );
    },
  );

  test('membership-less user without an invite still creates a business', () {
    expect(redirect(signedIn: true, location: '/home'), '/onboard');
    expect(redirect(signedIn: true, location: '/onboard'), isNull);
  });

  test('a member is not pulled back into an old invite', () {
    expect(
      redirect(
        signedIn: true,
        location: '/home',
        hasBusinesses: true,
        pendingInviteToken: token,
      ),
      isNull,
    );
    expect(
      redirect(signedIn: true, location: '/onboard', hasBusinesses: true),
      '/home',
    );
  });

  test('invite route stays put while the token is in the URL', () {
    expect(
      redirect(signedIn: true, location: invite, pendingInviteToken: token),
      isNull,
    );
    expect(
      redirect(signedIn: false, location: invite, pendingInviteToken: token),
      isNull,
    );
    expect(
      redirect(
        signedIn: true,
        location: '/invite?token=',
        pendingInviteToken: token,
      ),
      invite,
    );
  });

  test('signed-out visitors with a stored invite open it before login', () {
    expect(
      redirect(signedIn: false, location: '/home', pendingInviteToken: token),
      invite,
    );
    expect(
      redirect(
        signedIn: false,
        location: '/onboard',
        pendingInviteToken: token,
      ),
      invite,
    );
    expect(
      redirect(signedIn: false, location: '/login', pendingInviteToken: token),
      isNull,
    );
    expect(redirect(signedIn: false, location: '/home'), '/login');
  });

  test('login still honors an explicit return path', () {
    expect(
      redirect(
        signedIn: true,
        location: '/login?redirect=${Uri.encodeComponent(invite)}',
        pendingInviteToken: token,
      ),
      invite,
    );
    expect(
      redirect(signedIn: true, location: '/login', pendingInviteToken: token),
      '/home',
    );
  });

  test('session loading does not guess onboarding', () {
    expect(
      redirect(
        signedIn: true,
        location: '/home',
        status: SessionStatus.loading,
        pendingInviteToken: token,
      ),
      isNull,
    );
  });

  testWidgets('router sends a membership-less invite to accept', (
    tester,
  ) async {
    final router = _router(
      signedIn: true,
      hasBusinesses: false,
      pendingInviteToken: token,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('Join workspace'), findsOneWidget);
    expect(find.text('Set up your business'), findsNothing);
    expect(router.routeInformationProvider.value.uri.path, '/invite');
    expect(
      router.routeInformationProvider.value.uri.queryParameters['token'],
      token,
    );
  });

  testWidgets('router sends a membership-less user with no invite to onboard', (
    tester,
  ) async {
    final router = _router(signedIn: true, hasBusinesses: false);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.text('Set up your business'), findsOneWidget);
    expect(find.text('Join workspace'), findsNothing);
  });
}

GoRouter _router({
  required bool signedIn,
  required bool hasBusinesses,
  String? pendingInviteToken,
}) {
  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      return SessionRedirect.resolve(
        signedIn: signedIn,
        uri: state.uri,
        sessionStatus: SessionStatus.authenticated,
        hasBusinesses: hasBusinesses,
        pendingInviteToken: pendingInviteToken,
      );
    },
    routes: [
      GoRoute(path: '/home', builder: (context, state) => const Text('Home')),
      GoRoute(
        path: '/onboard',
        builder: (context, state) => const Text('Set up your business'),
      ),
      GoRoute(
        path: '/invite',
        builder: (context, state) => const Text('Join workspace'),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const Text('Sign in'),
      ),
    ],
  );
}
