/// Application-wide constants (Supabase URLs filled in at runtime / env).
abstract final class AppConstants {
  static const appName = 'Farm Manager';

  /// Set via `--dart-define` or replace before release.
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
}
