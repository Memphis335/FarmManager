import '../../features/auth/domain/invite_link_token.dart';
import '../session/session_cubit.dart';
import 'post_login_redirect.dart';

/// Chooses the next location for auth, invite acceptance, and onboarding.
///
/// A person with no business is sent to `/onboard` only when nothing is waiting
/// for them to join. An invite token from the email link, or one looked up for
/// their email, is accepted on `/invite` first.
abstract final class SessionRedirect {
  static String inviteLocation(String token) {
    return '/invite?token=${Uri.encodeQueryComponent(token)}';
  }

  static String? resolve({
    required bool signedIn,
    required Uri uri,
    required SessionStatus sessionStatus,
    required bool hasBusinesses,
    required String? pendingInviteToken,
  }) {
    final path = uri.path;
    final pending = InviteLinkToken.normalize(pendingInviteToken);
    final onInvite = path == '/invite' || path.startsWith('/invite/');
    final ready = sessionStatus == SessionStatus.authenticated;

    if (onInvite) {
      final urlToken = uri.queryParameters['token'] ?? '';
      if (urlToken.isEmpty && pending != null) return inviteLocation(pending);
      return null;
    }

    if (!signedIn) {
      if (path == '/login') return null;
      if (pending != null) return inviteLocation(pending);
      if (path == '/onboard') return null;
      return '/login';
    }

    if (path == '/login') {
      return PostLoginRedirect.location(uri) ?? '/home';
    }

    if (!ready) return null;

    if (!hasBusinesses) {
      if (pending != null) return inviteLocation(pending);
      if (path != '/onboard') return '/onboard';
      return null;
    }

    if (path == '/onboard') return '/home';
    return null;
  }
}
