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

  static void assertConfigured() {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'Missing Supabase configuration. Set SUPABASE_URL and SUPABASE_ANON_KEY '
        'via --dart-define or --dart-define-from-file=env/dart_defines.json.',
      );
    }
  }
}
