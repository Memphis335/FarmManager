import 'package:web/web.dart';

import 'pending_invite_storage.dart';

PendingInviteStorage createPlatformPendingInviteStorage() =>
    WebPendingInviteStorage();

/// Browser storage so the token is still here after Supabase rewrites the URL
/// and after the employee signs in from a later visit in the same browser.
class WebPendingInviteStorage implements PendingInviteStorage {
  static const storageKey = 'farm_manager.pending_invite_token';

  @override
  String? read() => window.localStorage.getItem(storageKey);

  @override
  void write(String token) {
    window.localStorage.setItem(storageKey, token);
  }

  @override
  void remove() {
    window.localStorage.removeItem(storageKey);
  }
}
