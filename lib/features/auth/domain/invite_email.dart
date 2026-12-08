/// Email delivery failed after the invitation row was created.
class InviteEmailException implements Exception {
  const InviteEmailException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Error code from a send-invite JSON body, when one is present.
String? inviteEmailErrorCode(Object? details) {
  if (details is Map) {
    final error = details['error'];
    if (error is String && error.isNotEmpty) return error;
  }
  return null;
}

/// Manager-facing copy for a failed send-invite call.
///
/// The invitation link is still shown. These messages say to share that link.
String inviteEmailFailureMessage({int? status, String? code}) {
  switch (code) {
    case 'invalid_email':
      return 'Enter a valid email address. The invitation was still created.';
    case 'not_authorized':
      return 'Only a manager or owner of this business can email the invite. '
          'Share the link instead.';
    case 'unauthorized':
    case 'not_authenticated':
      return 'Sign in again as a manager to email the invite. '
          'Share the link instead.';
    case 'invitation_not_pending':
      return 'This invitation is no longer pending, so the email was not sent. '
          'Share the link instead.';
    case 'invitation_expired':
      return 'This invitation has expired, so the email was not sent.';
    case 'missing_invite_base_url':
    case 'invalid_invite_base_url':
    case 'server_not_configured':
      return 'Invite email is not configured on the server. '
          'Share the link instead.';
    case 'redirect_not_allowed':
      return 'The app URL is not on the Auth redirect allow list, so the '
          'email was not sent. Share the link instead.';
    case 'rate_limited':
      return 'Too many invite emails were sent. Share the link instead.';
    case 'email_failed':
      return 'The email could not be sent. Share the link instead.';
    default:
      if (status == 401) {
        return 'Sign in again as a manager to email the invite. '
            'Share the link instead.';
      }
      if (status == 403) {
        return 'Only a manager or owner of this business can email the invite. '
            'Share the link instead.';
      }
      return 'The email could not be sent. Share the link instead.';
  }
}
