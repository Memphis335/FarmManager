/// Sign-in actions used by the login bloc. The auth service is the production
/// implementation. Tests pass a fake.
abstract interface class LoginAuth {
  Future<void> requestEmailLogin({
    required String email,
    String? redirectAfterAuth,
  });

  Future<void> requestPhoneLogin({required String phone});

  Future<GoogleSignInResult> requestGoogleLogin({String? redirectAfterAuth});

  Future<void> verifyEmailLogin({required String email, required String otp});

  Future<void> verifyPhoneLogin({required String phone, required String otp});
}

/// How a Google attempt finished from the app's point of view.
enum GoogleSignInResult {
  /// Native ID-token sign-in created a Supabase session.
  signedIn,

  /// The browser left for Google. The session arrives on the redirect.
  redirectStarted,

  /// The person closed the Google prompt.
  cancelled,
}
