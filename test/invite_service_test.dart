import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/auth/data/invite_repository.dart';
import 'package:farm_manager/features/auth/domain/invite_email.dart';
import 'package:farm_manager/features/auth/domain/invite_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('invite link uses /invite and the token', () {
    expect(
      InviteRepository.buildInviteDeepLink('http://localhost:8080', 'abc'),
      'http://localhost:8080/invite?token=abc',
    );
    expect(
      InviteRepository.buildInviteDeepLink('http://localhost:8080/', 'abc'),
      'http://localhost:8080/invite?token=abc',
    );
    expect(
      InviteRepository.buildInviteDeepLink(
        'https://app.example.com/ignored',
        'abc',
      ),
      'https://app.example.com/invite?token=abc',
    );
  });

  test('email validation rejects phone numbers and incomplete addresses', () {
    expect(validateInviteEmail('sam@farm.test'), isNull);
    expect(validateInviteEmail('  Sam.Fields+crew@farm.test  '), isNull);
    expect(validateInviteEmail(''), 'Enter an email address.');
    expect(validateInviteEmail('   '), 'Enter an email address.');
    for (final value in [
      '5551234567',
      '+1 555 123 4567',
      'sam@farm',
      'not-an-email',
      'user@domain..com',
    ]) {
      expect(
        validateInviteEmail(value),
        'Enter a valid email address.',
        reason: value,
      );
    }
  });

  test('phone numbers are rejected before an invitation is created', () async {
    final repo = _Repo();
    final service = InviteService.forTest(inviteRepository: repo);

    expect(
      () => service.sendInvite(businessId: 'biz', email: '5551234567'),
      throwsFormatException,
    );
    expect(repo.creates, 0);
    expect(repo.deliveries, 0);
  });

  test('sendInvite stores the trimmed email and returns the link', () async {
    final repo = _Repo();
    final service = InviteService.forTest(
      inviteRepository: repo,
      inviteBaseUrl: 'https://app.example.com/',
    );

    final result = await service.sendInvite(
      businessId: 'biz',
      email: '  Sam@Farm.test  ',
      role: MembershipRole.manager,
    );

    expect(repo.creates, 1);
    expect(repo.deliveries, 1);
    expect(repo.businessId, 'biz');
    expect(repo.contact, 'Sam@Farm.test');
    expect(repo.role, MembershipRole.manager);
    expect(repo.inviteBaseUrl, 'https://app.example.com/');
    expect(repo.invitationId, 'inv-1');
    expect(result.deepLink, 'https://app.example.com/invite?token=abc');
    expect(result.token, 'abc');
    expect(result.emailError, isNull);
  });

  test('a failed email still returns the invite link', () async {
    final repo = _Repo()
      ..deliveryError = const InviteEmailException(
        'The email could not be sent. Share the link instead.',
      );
    final service = InviteService.forTest(inviteRepository: repo);

    final result = await service.sendInvite(
      businessId: 'biz',
      email: 'sam@farm.test',
    );

    expect(repo.creates, 1);
    expect(result.deepLink, 'http://localhost:8080/invite?token=abc');
    expect(
      result.emailError,
      'The email could not be sent. Share the link instead.',
    );
  });

  test('an unexpected delivery error still returns the invite link', () async {
    final repo = _Repo()..deliveryError = StateError('socket');
    final service = InviteService.forTest(inviteRepository: repo);

    final result = await service.sendInvite(
      businessId: 'biz',
      email: 'sam@farm.test',
    );

    expect(result.deepLink, contains('/invite?token=abc'));
    expect(result.emailError, inviteEmailFailureMessage());
  });

  test('send-invite error codes become share-the-link messages', () {
    expect(
      inviteEmailFailureMessage(status: 403, code: 'not_authorized'),
      contains('manager or owner'),
    );
    expect(
      inviteEmailFailureMessage(code: 'server_not_configured'),
      contains('not configured'),
    );
    expect(
      inviteEmailFailureMessage(status: 0),
      'The email could not be sent. Share the link instead.',
    );
    expect(
      inviteEmailErrorCode({'error': 'redirect_not_allowed'}),
      'redirect_not_allowed',
    );
    expect(inviteEmailErrorCode('nope'), isNull);
  });
}

class _Repo extends InviteRepository {
  _Repo() : super.forTest();

  int creates = 0;
  int deliveries = 0;
  String? businessId;
  String? contact;
  MembershipRole? role;
  String? inviteBaseUrl;
  String? invitationId;
  Object? deliveryError;

  @override
  Future<({String invitationId, String token, String deepLink})>
  createInvitation({
    required String businessId,
    required String contactInfo,
    required MembershipRole role,
    required String inviteBaseUrl,
  }) async {
    creates++;
    this.businessId = businessId;
    contact = contactInfo;
    this.role = role;
    this.inviteBaseUrl = inviteBaseUrl;
    return (
      invitationId: 'inv-1',
      token: 'abc',
      deepLink: InviteRepository.buildInviteDeepLink(inviteBaseUrl, 'abc'),
    );
  }

  @override
  Future<void> deliverInviteEmail({required String invitationId}) async {
    deliveries++;
    this.invitationId = invitationId;
    final error = deliveryError;
    if (error != null) throw error;
  }
}
