import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/auth_redirect.dart';
import '../domain/login_auth.dart';
import 'auth_repository.dart';

/// Google sign-in for Supabase.
///
/// Android and iOS use [google_sign_in] and `signInWithIdToken`. Web and
/// desktop use `signInWithOAuth`. No nonce is sent: the iOS SDK can embed a
/// nonce the app cannot read back, so Auth must run with skip nonce check.
class GoogleIdentity {
  GoogleIdentity(this._repository);

  final AuthRepository _repository;

  static const _scopes = ['email', 'profile'];
  static bool _prepared = false;

  static bool get _usesNativeSdk {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Initializes the native SDK when the dart-defines are present.
  ///
  /// Web, desktop, and builds without client IDs skip this. Safe to call twice.
  static Future<void> prepare() async {
    if (_prepared || !_usesNativeSdk) return;
    if (!AppConstants.isGoogleSignInConfigured) return;
    await GoogleSignIn.instance.initialize(
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? AppConstants.googleIosClientId
          : null,
      serverClientId: AppConstants.googleWebClientId,
    );
    _prepared = true;
  }

  static Future<void> signOutIfPrepared() async {
    if (!_prepared) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // The Supabase session is already cleared. A leftover Google account
      // only affects the next account picker.
    }
  }

  Future<GoogleSignInResult> signIn({String? redirectTo}) async {
    if (!AppConstants.isGoogleSignInConfigured) {
      throw StateError('Google sign-in is not set up for this build.');
    }
    if (_usesNativeSdk) {
      return _signInNative();
    }

    final redirect = (redirectTo == null || redirectTo.isEmpty)
        ? AuthRedirect.withPath('/login')
        : redirectTo;
    final launched = await _repository.signInWithGoogle(redirectTo: redirect);
    if (!launched) {
      throw StateError('Could not open Google sign-in.');
    }
    return GoogleSignInResult.redirectStarted;
  }

  Future<GoogleSignInResult> _signInNative() async {
    await prepare();
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw StateError('This device cannot show the Google sign-in prompt.');
    }

    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: _scopes,
      );
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Google did not return an ID token.');
      }

      final authorization =
          await account.authorizationClient.authorizationForScopes(_scopes) ??
          await account.authorizationClient.authorizeScopes(_scopes);
      await _repository.signInWithGoogleIdToken(
        idToken: idToken,
        accessToken: authorization.accessToken,
      );
      return GoogleSignInResult.signedIn;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return GoogleSignInResult.cancelled;
      }
      final description = error.description;
      throw StateError(
        description == null || description.isEmpty
            ? 'Google sign-in failed.'
            : description,
      );
    }
  }
}
