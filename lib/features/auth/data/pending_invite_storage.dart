/// Where a pending invitation token survives a full page load.
abstract class PendingInviteStorage {
  String? read();

  void write(String token);

  void remove();
}
