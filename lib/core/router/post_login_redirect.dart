/// Where to send someone after sign-in, including a pending invite.
///
/// Only in-app Farm Manager paths are accepted. An outside URL is ignored.
abstract final class PostLoginRedirect {
  static const queryKey = 'redirect';

  static const _roots = {
    'login',
    'onboard',
    'invite',
    'home',
    'team',
    'tasks',
    'my-day',
    'settings',
  };

  /// Reads [queryKey] from [uri] and returns a safe in-app location.
  static String? location(Uri uri) => sanitize(uri.queryParameters[queryKey]);

  /// `/login`, or `/login?redirect=` when [returnTo] is a safe in-app path.
  static String loginLocation({String? returnTo}) {
    final safe = sanitize(returnTo);
    if (safe == null) return '/login';
    return '/login?$queryKey=${Uri.encodeComponent(safe)}';
  }

  static String? sanitize(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (!raw.startsWith('/') || raw.startsWith('//')) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.hasScheme || uri.host.isNotEmpty) return null;
    if (uri.path.contains('..')) return null;

    final segments = uri.pathSegments.where((segment) => segment.isNotEmpty);
    final parts = segments.toList();
    if (parts.isEmpty || !_roots.contains(parts.first)) return null;

    if (parts.first == 'tasks') {
      if (parts.length != 2) return null;
      if (parts[1] == 'new') return raw;
      if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(parts[1])) return null;
      return raw;
    }
    if (parts.length > 1 && parts.first != 'invite') return null;
    return raw;
  }
}
