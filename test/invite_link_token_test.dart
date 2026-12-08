import 'package:farm_manager/features/auth/data/pending_invite_storage_memory.dart';
import 'package:farm_manager/features/auth/domain/invite_link_token.dart';
import 'package:farm_manager/features/auth/domain/pending_invite_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const token = 'abc';

  test('query token survives an auth code and an access_token fragment', () {
    expect(
      InviteLinkToken.fromUri(
        Uri.parse('https://farm.example/invite?token=$token&code=auth-code'),
      ),
      token,
    );
    expect(
      InviteLinkToken.fromUri(
        Uri.parse(
          'https://farm.example/invite?token=$token#access_token=jwt&refresh_token=r&type=invite',
        ),
      ),
      token,
    );
  });

  test('hash route keeps the token and an auth fragment does not', () {
    expect(
      InviteLinkToken.fromUri(
        Uri.parse('https://farm.example/#/invite?token=$token'),
      ),
      token,
    );
    expect(
      InviteLinkToken.fromUri(
        Uri.parse(
          'https://farm.example/#access_token=jwt&refresh_token=r&type=invite',
        ),
      ),
      isNull,
    );
    expect(
      InviteLinkToken.fromUri(
        Uri.parse('https://farm.example/?code=auth-code'),
      ),
      isNull,
    );
    expect(
      InviteLinkToken.fromUri(
        Uri.parse('https://farm.example/home?token=$token'),
      ),
      isNull,
    );
  });

  test('unsafe tokens are ignored', () {
    expect(InviteLinkToken.normalize('../home'), isNull);
    expect(InviteLinkToken.normalize(''), isNull);
    expect(InviteLinkToken.normalize('abc def'), isNull);
    expect(InviteLinkToken.normalize('token-manager'), 'token-manager');
  });

  test('launch capture is restored after the URL is cleaned', () {
    final storage = MemoryPendingInviteStorage();
    final first = PendingInviteStore(storage: storage)
      ..capture(
        Uri.parse(
          'https://farm.example/invite?token=$token#access_token=jwt&type=invite',
        ),
      );

    expect(first.token, token);
    expect(first.capturedFromLaunch, isTrue);
    expect(storage.value, token);

    final restored = PendingInviteStore(storage: storage);
    expect(restored.token, token);
    expect(restored.capturedFromLaunch, isFalse);

    restored.reject(token);
    expect(restored.token, isNull);
    expect(storage.value, isNull);
    restored.hold(token);
    restored.remember(token);
    expect(restored.token, isNull);
  });
}
