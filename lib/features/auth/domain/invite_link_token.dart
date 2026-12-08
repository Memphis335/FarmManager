/// Invitation token carried on `/invite`, including after an auth redirect.
///
/// Supabase appends its own `code` query parameter or `#access_token` fragment
/// to `{origin}/invite?token=...`. The invitation token stays in the query
/// string. Hash routing reads only the fragment, so the parser also accepts
/// `#/invite?token=...` and ignores an auth fragment.
abstract final class InviteLinkToken {
  static final _safe = RegExp(r'^[A-Za-z0-9_-]{1,256}$');

  static String? normalize(String? raw) {
    if (raw == null) return null;
    final token = raw.trim();
    if (!_safe.hasMatch(token)) return null;
    return token;
  }

  /// Token from a browser URL, or null when this URL is not an invite link.
  static String? fromUri(Uri uri) {
    if (_isInvitePath(uri.path)) {
      final token = normalize(uri.queryParameters['token']);
      if (token != null) return token;
    }
    return _fromFragment(uri.fragment);
  }

  static String? _fromFragment(String fragment) {
    if (fragment.isEmpty) return null;
    final routed = fragment.startsWith('/') ? fragment : '/$fragment';
    final parsed = Uri.tryParse(routed);
    if (parsed == null || !_isInvitePath(parsed.path)) return null;
    return normalize(parsed.queryParameters['token']);
  }

  static bool _isInvitePath(String path) {
    return path == '/invite' || path.startsWith('/invite/');
  }
}
