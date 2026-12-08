import '../../../core/constants/app_constants.dart';
import '../../../core/constants/auth_redirect.dart';
import '../../../core/domain/domain_enums.dart';
import '../data/invite_repository.dart';
import '../data/models/invitation_preview.dart';
import 'auth_service.dart';
import 'invite_email.dart';

/// Same pattern as the send-invite Edge Function. A dotted domain is required.
final RegExp inviteEmailPattern = RegExp(
  r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$",
);

/// Null when [value] is an email address. Otherwise a field error.
String? validateInviteEmail(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return 'Enter an email address.';
  if (trimmed.length > 320 || !inviteEmailPattern.hasMatch(trimmed)) {
    return 'Enter a valid email address.';
  }
  return null;
}

typedef InviteSendResult = ({
  String deepLink,
  String token,
  String? emailError,
});

class InviteService {
  InviteService({
    required this._inviteRepository,
    required this._authService,
    String? inviteBaseUrl,
  }) : _inviteBaseUrl = _resolveBase(inviteBaseUrl);

  /// Network methods are overridden in tests.
  InviteService.forTest({
    required this._inviteRepository,
    String? inviteBaseUrl,
  }) : _authService = null,
       _inviteBaseUrl = inviteBaseUrl ?? 'http://localhost:8080';

  final InviteRepository _inviteRepository;
  final AuthService? _authService;
  final String _inviteBaseUrl;

  static String _resolveBase(String? inviteBaseUrl) {
    if (inviteBaseUrl != null && inviteBaseUrl.isNotEmpty) {
      return inviteBaseUrl;
    }
    if (AppConstants.inviteBaseUrl.isNotEmpty) {
      return AppConstants.inviteBaseUrl;
    }
    return AuthRedirect.resolve();
  }

  Future<InvitationPreview?> previewInvitation(String token) {
    return _inviteRepository.fetchInvitationByToken(token);
  }

  /// Inserts an invitation and asks send-invite to email the link.
  ///
  /// The manager session is only the bearer token on that function call.
  /// It is not used to call signInWithOtp. Phone numbers are rejected.
  /// When email delivery fails, the returned link is still set and
  /// [InviteSendResult.emailError] explains why.
  Future<InviteSendResult> sendInvite({
    required String businessId,
    required String email,
    MembershipRole role = MembershipRole.employee,
  }) async {
    final emailError = validateInviteEmail(email);
    if (emailError != null) {
      throw FormatException(emailError);
    }
    final created = await _inviteRepository.createInvitation(
      businessId: businessId,
      contactInfo: email.trim(),
      role: role,
      inviteBaseUrl: _inviteBaseUrl,
    );

    String? deliveryError;
    try {
      await _inviteRepository.deliverInviteEmail(
        invitationId: created.invitationId,
      );
    } on InviteEmailException catch (error) {
      deliveryError = error.message;
    } catch (_) {
      deliveryError = inviteEmailFailureMessage();
    }

    return (
      deepLink: created.deepLink,
      token: created.token,
      emailError: deliveryError,
    );
  }

  /// Loads invite, ensures user is authenticated, accepts via RPC, refreshes profile.
  Future<String> completeInviteOnboarding({
    required String token,
    String? fullName,
    String? password,
  }) async {
    final auth = _authService;
    if (auth == null) {
      throw StateError('Auth is not configured');
    }

    final preview = await previewInvitation(token);
    if (preview == null) {
      throw StateError('Invitation is invalid or expired');
    }

    if (!auth.isSignedIn) {
      throw StateError('Sign in before accepting an invitation');
    }

    if (fullName != null || password != null) {
      await auth.updateProfile(name: fullName, password: password);
    }

    return _inviteRepository.acceptInvitation(token);
  }
}
