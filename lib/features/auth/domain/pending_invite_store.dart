import 'package:flutter/foundation.dart';

import '../data/pending_invite_platform_storage.dart';
import '../data/pending_invite_storage.dart';
import 'invite_link_token.dart';

/// Invitation token that must be accepted before company onboarding.
///
/// Captured from the launch URL before Supabase strips the auth `code` or
/// fragment, and kept until the user has a business or the invite is rejected.
class PendingInviteStore extends ChangeNotifier {
  PendingInviteStore({PendingInviteStorage? storage})
    : _storage = storage ?? createPlatformPendingInviteStorage() {
    final stored = InviteLinkToken.normalize(_storage.read());
    if (stored == null) {
      if (_storage.read() != null) _storage.remove();
      return;
    }
    _token = stored;
  }

  final PendingInviteStorage _storage;
  final Set<String> _rejected = <String>{};

  String? _token;

  /// True when this browser load opened an invite link.
  ///
  /// That token wins over an email lookup, because it is the invitation the
  /// person just followed.
  bool capturedFromLaunch = false;

  String? get token => _token;

  /// Reads an invite token from [uri] and remembers it when one is present.
  String? capture(Uri uri) {
    final found = InviteLinkToken.fromUri(uri);
    if (found == null || _rejected.contains(found)) return _token;
    capturedFromLaunch = true;
    _set(found);
    return found;
  }

  /// Remembers [token] as the invite currently being accepted.
  void hold(String token) {
    final normalized = InviteLinkToken.normalize(token);
    if (normalized == null || _rejected.contains(normalized)) return;
    capturedFromLaunch = true;
    _set(normalized);
  }

  /// Remembers a token found for the signed-in email.
  void remember(String token) {
    final normalized = InviteLinkToken.normalize(token);
    if (normalized == null || _rejected.contains(normalized)) return;
    _set(normalized);
  }

  /// Drops [token] so a dead link cannot send the user back to itself.
  void reject(String token) {
    final normalized = InviteLinkToken.normalize(token);
    if (normalized == null) return;
    _rejected.add(normalized);
    if (_token == normalized) clear();
  }

  void clear() {
    final changed = _token != null || capturedFromLaunch;
    _token = null;
    capturedFromLaunch = false;
    _storage.remove();
    if (changed) notifyListeners();
  }

  void _set(String token) {
    final changed = _token != token;
    _token = token;
    _storage.write(token);
    if (changed) notifyListeners();
  }
}
