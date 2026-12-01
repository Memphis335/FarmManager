import '../../../core/constants/app_constants.dart';
import '../../../core/constants/auth_redirect.dart';
import '../../../core/domain/domain_enums.dart';
import '../data/auth_repository.dart';
import '../data/invite_repository.dart';
import '../data/models/invitation_preview.dart';
import 'auth_service.dart';

class InviteService {
  InviteService({
    required this._inviteRepository,
    required this._authRepository,
    required this._authService,
    String? inviteBaseUrl,
  }) : _inviteBaseUrl = inviteBaseUrl ??
            (AppConstants.inviteBaseUrl.isNotEmpty
                ? AppConstants.inviteBaseUrl
                : AuthRedirect.resolve());

  final InviteRepository _inviteRepository;
  final AuthRepository _authRepository;
  final AuthService _authService;
  final String _inviteBaseUrl;

  Future<InvitationPreview?> previewInvitation(String token) {
    return _inviteRepository.fetchInvitationByToken(token);
  }

  /// Creates invitation row and sends OTP to email or SMS when contact looks valid.
  Future<({String deepLink, String token})> sendInvite({
    required String businessId,
    required String contactInfo,
    MembershipRole role = MembershipRole.employee,
  }) async {
    final created = await _inviteRepository.createInvitation(
      businessId: businessId,
      contactInfo: contactInfo,
      role: role,
      inviteBaseUrl: _inviteBaseUrl,
    );

    if (_looksLikeEmail(contactInfo)) {
      await _authRepository.signInWithEmailOtp(
        email: contactInfo.trim(),
        emailRedirectTo: created.deepLink,
      );
    } else if (_looksLikePhone(contactInfo)) {
      await _authRepository.signInWithPhoneOtp(phone: contactInfo.trim());
    }

    return (deepLink: created.deepLink, token: created.token);
  }

  /// Loads invite, ensures user is authenticated, accepts via RPC, refreshes profile.
  Future<String> completeInviteOnboarding({
    required String token,
    String? fullName,
    String? password,
  }) async {
    final preview = await previewInvitation(token);
    if (preview == null) {
      throw StateError('Invitation is invalid or expired');
    }

    if (!_authService.isSignedIn) {
      throw StateError('Sign in before accepting an invitation');
    }

    if (fullName != null || password != null) {
      await _authService.updateProfile(name: fullName, password: password);
    }

    return _inviteRepository.acceptInvitation(token);
  }

  bool _looksLikeEmail(String value) => value.contains('@');

  bool _looksLikePhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10;
  }
}
