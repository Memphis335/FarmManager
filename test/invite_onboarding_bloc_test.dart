import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/auth/data/invite_repository.dart';
import 'package:farm_manager/features/auth/data/models/invitation_preview.dart';
import 'package:farm_manager/features/auth/data/pending_invite_storage_memory.dart';
import 'package:farm_manager/features/auth/domain/invite_service.dart';
import 'package:farm_manager/features/auth/domain/pending_invite_store.dart';
import 'package:farm_manager/features/auth/presentation/bloc/invite_onboarding_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const token = 'abc';

  test('a dead invite is forgotten so onboarding can continue', () async {
    final store = PendingInviteStore(storage: MemoryPendingInviteStorage());
    final bloc = InviteOnboardingBloc(
      InviteService.forTest(inviteRepository: _Repo(preview: null)),
      pendingInvites: store,
    );
    final done = expectLater(
      bloc.stream,
      emitsThrough(isA<InviteOnboardingFailure>()),
    );

    bloc.add(const InviteOnboardingStarted(token));
    await done;

    expect(store.token, isNull);
    await bloc.close();
  });

  test('accepting keeps the token until the membership is loaded', () async {
    final store = PendingInviteStore(storage: MemoryPendingInviteStorage());
    final service = _AcceptingService();
    final bloc = InviteOnboardingBloc(service, pendingInvites: store);
    final loaded = expectLater(
      bloc.stream,
      emitsThrough(isA<InviteOnboardingLoaded>()),
    );

    bloc.add(const InviteOnboardingStarted(token));
    await loaded;
    expect(store.token, token);
    expect(store.capturedFromLaunch, isTrue);

    final accepted = expectLater(
      bloc.stream,
      emitsThrough(isA<InviteOnboardingAccepted>()),
    );
    bloc.add(const InviteOnboardingAcceptRequested(fullName: 'Sam Fields'));
    await accepted;

    expect(service.acceptedToken, token);
    expect(service.fullName, 'Sam Fields');
    expect((bloc.state as InviteOnboardingAccepted).membershipId, 'mem-1');
    expect(store.token, token);
    await bloc.close();
  });
}

class _AcceptingService extends InviteService {
  _AcceptingService()
    : super.forTest(inviteRepository: _Repo(preview: _preview()));

  String? acceptedToken;
  String? fullName;

  @override
  Future<String> completeInviteOnboarding({
    required String token,
    String? fullName,
    String? password,
  }) async {
    acceptedToken = token;
    this.fullName = fullName;
    return 'mem-1';
  }
}

InvitationPreview _preview() {
  return InvitationPreview(
    id: 'inv-1',
    businessId: 'biz-1',
    businessName: 'North Field',
    contactInfo: 'sam@farm.test',
    role: MembershipRole.employee,
    status: InvitationStatus.pending,
    expiresAt: DateTime.utc(2026, 12, 20),
  );
}

class _Repo extends InviteRepository {
  _Repo({required this.preview}) : super.forTest();

  final InvitationPreview? preview;

  @override
  Future<InvitationPreview?> fetchInvitationByToken(String token) async {
    return preview;
  }
}
