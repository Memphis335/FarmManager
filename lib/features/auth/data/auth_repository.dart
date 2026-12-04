import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/user_profile.dart';

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  User? get currentAuthUser => _client.auth.currentUser;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Future<void> signInWithEmailOtp({
    required String email,
    String? emailRedirectTo,
  }) async {
    await _client.auth.signInWithOtp(
      email: email,
      emailRedirectTo: emailRedirectTo,
    );
  }

  Future<void> signInWithPhoneOtp({required String phone}) async {
    await _client.auth.signInWithOtp(phone: phone);
  }

  Future<bool> signInWithGoogle({String? redirectTo}) {
    return _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectTo,
    );
  }

  /// Native Google sign-in. [accessToken] is required when the ID token
  /// carries an `at_hash` claim. Nonce is omitted: iOS does not hand the raw
  /// nonce back, and Auth is configured with `skip_nonce_check`.
  Future<AuthResponse> signInWithGoogleIdToken({
    required String idToken,
    required String accessToken,
  }) {
    return _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  Future<AuthResponse> verifyEmailOtp({
    required String email,
    required String token,
  }) {
    return _client.auth.verifyOTP(
      type: OtpType.email,
      email: email,
      token: token,
    );
  }

  Future<AuthResponse> verifyPhoneOtp({
    required String phone,
    required String token,
  }) {
    return _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: phone,
      token: token,
    );
  }

  Future<UserProfile?> fetchProfile(String userId) async {
    final row = await _client
        .from('users_profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;
    return UserProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<UserProfile> upsertProfile({
    required String userId,
    String? fullName,
    String? avatarUrl,
    String? phone,
  }) async {
    final payload = <String, dynamic>{
      'id': userId,
      'full_name': ?fullName,
      'avatar_url': ?avatarUrl,
      'phone': ?phone,
    };
    final row = await _client
        .from('users_profiles')
        .upsert(payload)
        .select()
        .single();
    return UserProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> updatePassword(String newPassword) async {
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signOut() => _client.auth.signOut();
}
