import 'package:flutter/foundation.dart';

import 'app_constants.dart';

/// Redirect target for Supabase email magic links (must be allow-listed in Auth).
abstract final class AuthRedirect {
  static const _appUrl = AppConstants.appUrl;

  /// Prefer `--dart-define=APP_URL=...`, then the current web origin, then invite base.
  static String resolve() {
    if (_appUrl.isNotEmpty) {
      return _appUrl.endsWith('/')
          ? _appUrl.substring(0, _appUrl.length - 1)
          : _appUrl;
    }
    if (kIsWeb) {
      return Uri.base.origin;
    }
    final base = AppConstants.inviteBaseUrl;
    return base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  }

  /// [pathAndQuery] is an in-app path such as `/invite?token=abc`.
  static String withPath(String pathAndQuery) {
    if (pathAndQuery.startsWith('http://') ||
        pathAndQuery.startsWith('https://')) {
      return pathAndQuery;
    }
    final origin = resolve();
    if (origin.isEmpty) return pathAndQuery;
    final suffix = pathAndQuery.startsWith('/')
        ? pathAndQuery
        : '/$pathAndQuery';
    return '$origin$suffix';
  }
}
