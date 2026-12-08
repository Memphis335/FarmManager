import 'pending_invite_storage.dart';

/// In-memory storage used on VM tests and any target without a browser.
PendingInviteStorage createPlatformPendingInviteStorage() =>
    MemoryPendingInviteStorage();

class MemoryPendingInviteStorage implements PendingInviteStorage {
  String? value;

  @override
  String? read() => value;

  @override
  void write(String token) => value = token;

  @override
  void remove() => value = null;
}
