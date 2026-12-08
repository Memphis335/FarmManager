import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/auth/data/invite_repository.dart';
import 'package:farm_manager/features/auth/domain/invite_service.dart';
import 'package:farm_manager/features/business/presentation/widgets/invite_employee_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('email field rejects a phone number and does not send', (
    tester,
  ) async {
    final service = _FakeInvite();
    await _pump(tester, service);

    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Email or phone'), findsNothing);

    await tester.enterText(find.byType(TextFormField), '5551234567');
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(service.calls, 0);
    expect(find.byKey(const Key('invite-link')), findsNothing);
  });

  testWidgets('empty email does not send', (tester) async {
    final service = _FakeInvite();
    await _pump(tester, service);

    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();

    expect(find.text('Enter an email address.'), findsOneWidget);
    expect(service.calls, 0);
  });

  testWidgets('successful send shows the link and a copy button', (
    tester,
  ) async {
    final service = _FakeInvite();
    await _pump(tester, service);

    await tester.enterText(find.byType(TextFormField), '  sam@farm.test  ');
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();

    expect(service.calls, 1);
    expect(service.lastEmail, 'sam@farm.test');
    expect(service.lastRole, MembershipRole.employee);
    expect(find.text('Email sent.'), findsOneWidget);
    expect(find.text('http://localhost:8080/invite?token=abc'), findsOneWidget);

    String? clipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText = (call.arguments as Map)['text'] as String?;
        }
        if (call.method == 'Clipboard.getData') {
          return <String, dynamic>{'text': clipboardText};
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.ensureVisible(find.text('Copy link'));
    await tester.tap(find.text('Copy link'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Copied'), findsOneWidget);
    expect(clipboardText, 'http://localhost:8080/invite?token=abc');
  });

  testWidgets('email failure still shows the copyable link', (tester) async {
    final service = _FakeInvite()
      ..emailError = 'The email could not be sent. Share the link instead.';
    await _pump(tester, service);

    await tester.enterText(find.byType(TextFormField), 'sam@farm.test');
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();

    expect(find.text('Email sent.'), findsNothing);
    expect(find.text('http://localhost:8080/invite?token=abc'), findsOneWidget);
    expect(find.byKey(const Key('invite-send-error')), findsOneWidget);
    expect(
      find.text('The email could not be sent. Share the link instead.'),
      findsOneWidget,
    );
    expect(find.text('Copy link'), findsOneWidget);
  });

  testWidgets('a create failure does not show a link', (tester) async {
    final service = _FakeInvite()..failCreate = true;
    await _pump(tester, service);

    await tester.enterText(find.byType(TextFormField), 'sam@farm.test');
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();

    expect(find.textContaining('could not be created'), findsOneWidget);
    expect(find.byKey(const Key('invite-link')), findsNothing);
  });

  testWidgets('the selected role is sent with the email', (tester) async {
    final service = _FakeInvite();
    await _pump(tester, service);

    await tester.tap(find.byType(DropdownButtonFormField<MembershipRole>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('manager').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'lead@farm.test');
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();

    expect(service.lastRole, MembershipRole.manager);
    expect(service.lastEmail, 'lead@farm.test');
  });
}

Future<void> _pump(WidgetTester tester, InviteService service) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: RepositoryProvider<InviteService>.value(
        value: service,
        child: const Scaffold(body: InviteEmployeeModal(businessId: 'biz-1')),
      ),
    ),
  );
}

class _FakeInvite extends InviteService {
  _FakeInvite() : super.forTest(inviteRepository: InviteRepository.forTest());

  int calls = 0;
  String? lastEmail;
  MembershipRole? lastRole;
  String? emailError;
  bool failCreate = false;

  @override
  Future<InviteSendResult> sendInvite({
    required String businessId,
    required String email,
    MembershipRole role = MembershipRole.employee,
  }) async {
    if (failCreate) {
      throw StateError('row level security');
    }
    calls++;
    lastEmail = email;
    lastRole = role;
    return (
      deepLink: 'http://localhost:8080/invite?token=abc',
      token: 'abc',
      emailError: emailError,
    );
  }
}
