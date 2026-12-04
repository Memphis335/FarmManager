import 'package:flutter/foundation.dart';

/// Supabase and app URLs come only from compile-time environment variables.
///
/// Pass them with `--dart-define` or `--dart-define-from-file=env/dart_defines.json`.
/// Self-hosted Supabase uses the public API URL (Kong / API gateway), not the
/// raw Postgres port.
abstract final class AppConstants {
  static const appName = 'Farm Manager';

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Public origin of this app, used in invite links when set.
  static const inviteBaseUrl = String.fromEnvironment('INVITE_BASE_URL');

  /// Optional explicit auth redirect. Web falls back to the browser origin.
  static const appUrl = String.fromEnvironment('APP_URL');

  static const taskProofsBucket = String.fromEnvironment(
    'TASK_PROOFS_BUCKET',
    defaultValue: 'task-proofs',
  );

  /// Web OAuth client ID. Android and iOS pass it as `serverClientId` so the
  /// ID token audience is this client. Empty hides the Google button.
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  /// iOS OAuth client ID. Required on iOS together with [googleWebClientId].
  /// The same value belongs in `ios/Runner/Info.plist` as `GIDClientID`.
  static const googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );

  /// Web and Android need the web client ID. iOS also needs the iOS client ID.
  static bool get isGoogleSignInConfigured {
    if (googleWebClientId.isEmpty) return false;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return googleIosClientId.isNotEmpty;
    }
    return true;
  }

  static void assertConfigured() {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'Missing Supabase configuration. Set SUPABASE_URL and SUPABASE_ANON_KEY '
        'via --dart-define or --dart-define-from-file=env/dart_defines.json.',
      );
    }
  }
}
