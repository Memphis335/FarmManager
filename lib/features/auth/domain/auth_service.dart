import '../../../core/constants/auth_redirect.dart';
import '../data/auth_repository.dart';
import '../data/models/user_profile.dart';

class AuthService {
  AuthService(this._repository);

  final AuthRepository _repository;

  bool get isSignedIn => _repository.currentAuthUser != null;

  String? get currentUserId => _repository.currentAuthUser?.id;

  Future<UserProfile?> getCurrentProfile() async {
    final id = currentUserId;
    if (id == null) return null;
    return _repository.fetchProfile(id);
  }

  Future<void> requestEmailLogin({
    required String email,
    String? redirectAfterAuth,
  }) {
    return _repository.signInWithEmailOtp(
      email: email,
      emailRedirectTo: redirectAfterAuth ?? AuthRedirect.resolve(),
    );
  }

  Future<void> requestPhoneLogin({required String phone}) {
    return _repository.signInWithPhoneOtp(phone: phone);
  }

  Future<bool> requestGoogleLogin({String? redirectAfterAuth}) {
    return _repository.signInWithGoogle(
      redirectTo: redirectAfterAuth ?? AuthRedirect.resolve(),
    );
  }

  Future<void> verifyEmailLogin({
    required String email,
    required String otp,
  }) async {
    await _repository.verifyEmailOtp(email: email, token: otp);
  }

  Future<void> verifyPhoneLogin({
    required String phone,
    required String otp,
  }) async {
    await _repository.verifyPhoneOtp(phone: phone, token: otp);
  }

  /// Updates profile row and optional auth password.
  Future<UserProfile> updateProfile({
    String? name,
    String? avatarUrl,
    String? phone,
    String? password,
  }) async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError('Cannot update profile while signed out');
    }

    if (password != null && password.isNotEmpty) {
      await _repository.updatePassword(password);
    }

    return _repository.upsertProfile(
      userId: userId,
      fullName: name,
      avatarUrl: avatarUrl,
      phone: phone,
    );
  }

  Future<void> signOut() => _repository.signOut();
}
