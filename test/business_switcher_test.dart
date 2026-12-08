import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/core/presentation/web/web_workspace_frame.dart';
import 'package:farm_manager/core/session/session_cubit.dart';
import 'package:farm_manager/features/auth/data/models/user_profile.dart';
import 'package:farm_manager/features/auth/presentation/pages/account_settings_screen.dart';
import 'package:farm_manager/features/business/data/models/business_model.dart';
import 'package:farm_manager/features/business/presentation/widgets/business_switcher_dropdown.dart';
import 'package:farm_manager/features/notifications/data/models/app_notification.dart';
import 'package:farm_manager/features/notifications/data/models/notification_preferences.dart';
import 'package:farm_manager/features/notifications/data/notification_repository.dart';
import 'package:farm_manager/features/notifications/domain/notification_logic.dart';
import 'package:farm_manager/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const north = BusinessModel(
    id: 'north',
    name: 'North Pasture',
    type: BusinessType.farm,
    membershipRole: MembershipRole.owner,
  );
  const south = BusinessModel(
    id: 'south',
    name: 'South Orchard',
    type: BusinessType.farm,
    membershipRole: MembershipRole.manager,
  );

  SessionCubit seed() {
    final cubit = SessionCubit.seeded(
      SessionState.authenticated(
        profile: const UserProfile(id: 'user-1', fullName: 'Mara Admin'),
        businesses: const [north, south],
        selectedBusiness: north,
      ),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  Future<void> pumpSettings(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      RepositoryProvider<NotificationRepository>.value(
        value: _PrefsRepository(),
        child: BlocProvider<SessionCubit>.value(
          value: seed(),
          child: const MaterialApp(home: AccountSettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('settings can switch businesses on narrow and wide layouts', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [400.0, 1280.0]) {
      await pumpSettings(tester, width);

      final switcher = find.byKey(const Key('settings-business-switcher'));
      expect(switcher, findsOneWidget);
      expect(
        find.descendant(of: switcher, matching: find.text('North Pasture')),
        findsOneWidget,
      );
      expect(
        find.text('Switch businesses from the header on smaller screens'),
        findsNothing,
      );

      await tester.ensureVisible(switcher);
      await tester.tap(switcher);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('South Orchard').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final cubit = tester.element(switcher).read<SessionCubit>();
      expect(cubit.state.selectedBusiness, south);
      expect(find.text('Signed in · South Orchard'), findsOneWidget);
    }
  });

  testWidgets('wide navigation rail includes the business switcher', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final notifications = NotificationsCubit(_PrefsRepository());
    addTearDown(notifications.close);

    await tester.pumpWidget(
      BlocProvider<SessionCubit>.value(
        value: seed(),
        child: BlocProvider<NotificationsCubit>.value(
          value: notifications,
          child: const MaterialApp(
            home: WebWorkspaceFrame(
              current: WebNav.settings,
              isManager: true,
              workspaceName: 'North Pasture',
              userLabel: 'Mara Admin',
              child: SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('rail-business-switcher')), findsOneWidget);
    expect(find.byType(BusinessSwitcherDropdown), findsNWidgets(2));
    expect(find.text('North Pasture'), findsWidgets);
  });
}

class _PrefsRepository implements NotificationRepository {
  @override
  Future<List<AppNotification>> fetchMine() async => const [];

  @override
  Stream<NotificationChange> watch(String userId) => const Stream.empty();

  @override
  Future<void> markRead(String id) async {}

  @override
  Future<void> markAllRead(String userId) async {}

  @override
  Future<NotificationPreferences> fetchPreferences(String userId) async {
    return NotificationPreferences.defaults(userId);
  }

  @override
  Future<NotificationPreferences> savePreferences(
    NotificationPreferences preferences,
  ) async {
    return preferences;
  }

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) async {}

  @override
  Future<void> deleteDeviceToken(String token) async {}
}
