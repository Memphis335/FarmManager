import 'package:flutter/foundation.dart';

import 'app_constants.dart';

/// Redirect target for Supabase email magic links (must be allow-listed in Auth).
abstract final class AuthRedirect {
  static const _appUrl = AppConstants.appUrl;

  /// Prefer `--dart-define=APP_URL=...`, then the current web origin, then invite base.
  static String resolve() {
    if (_appUrl.isNotEmpty) {
      return _appUrl.endsWith('/') ? _appUrl.substring(0, _appUrl.length - 1) : _appUrl;
    }
    if (kIsWeb) {
      return Uri.base.origin;
    }
    final base = AppConstants.inviteBaseUrl;
    return base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  }
}
