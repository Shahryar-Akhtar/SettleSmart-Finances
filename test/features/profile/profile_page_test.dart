import 'package:homehq/core/services/network_info_service.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/profile/presentation/pages/profile_page.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockSettingsBloc mockSettingsBloc;

  final currentUser = AppUser(
    uid: 'u-123',
    email: 'shaheryar.akhtar456@gmail.com',
    displayName: 'Gangster Gamer',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final household = Household(
    id: 'h-1',
    name: 'Personal',
    inviteCode: 'PERS01',
    memberIds: const ['u-123'],
    roles: const {'u-123': 'admin'},
    createdBy: 'u-123',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    mockSettingsBloc = MockSettingsBloc();

    when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
    when(() => mockHouseholdBloc.state).thenReturn(
      HouseholdsLoaded(
        households: [household],
        activeHouseholdId: 'h-1',
        members: const [],
      ),
    );
    when(() => mockSettingsBloc.state).thenReturn(
      const SettingsState(
        themeMode: ThemeMode.system,
        currencyCode: 'USD',
        notificationsEnabled: true,
      ),
    );
  });

  Widget createWidgetUnderTest() {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
      ],
      child: const MaterialApp(
        home: ProfilePage(),
      ),
    );
  }

  testWidgets('renders premium Hero Profile Card with member tag, name, email and stats', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('SETTLESMART ID'), findsOneWidget);
    expect(find.text('Verified Member'), findsOneWidget);
    expect(find.text('Gangster Gamer'), findsOneWidget);
    expect(find.text('shaheryar.akhtar456@gmail.com'), findsOneWidget);

    expect(find.text('1 Spaces'), findsOneWidget);
    expect(find.text('Personal'), findsWidgets);
    expect(find.text('USD'), findsWidgets);

    // Verify top right gear icon is completely removed
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
  });

  testWidgets('renders Spaces & Households and Financial Tools sections properly', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('SPACES & HOUSEHOLDS'), findsOneWidget);
    expect(find.text('Manage Active Space'), findsOneWidget);
    expect(find.text('Create New Space'), findsOneWidget);
    expect(find.text('Join Space with Code'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('FINANCIAL TOOLS'), 300);
    expect(find.text('FINANCIAL TOOLS'), findsOneWidget);
    expect(find.text('✦ AI POWERED'), findsOneWidget);
    expect(find.text('Import Bank Statement'), findsOneWidget);
  });

  testWidgets('renders Preferences section and Sign Out button with confirmation dialog', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('PREFERENCES'), 300);
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('Default Currency'), findsOneWidget);
    expect(find.text('App Settings & Security'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Sign Out of SettleSmart'), 300);
    expect(find.text('Sign Out of SettleSmart'), findsOneWidget);

    // Tap Sign Out
    await tester.tap(find.text('Sign Out of SettleSmart'));
    await tester.pumpAndSettle();

    expect(find.text('Sign Out'), findsWidgets);
    expect(find.text('Are you sure you want to sign out of SettleSmart?'), findsOneWidget);

    // Cancel dialog
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Verify footer text below sign out button is completely removed
    expect(find.text('SettleSmart • v1.0.0'), findsNothing);
    expect(find.text('Intelligent Shared Living & Budgeting'), findsNothing);
  });
  testWidgets('opens and closes edit display name dialog without any disposal or dependent assertion errors', (tester) async {
    NetworkInfoService.setMockStatus(true);
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    final editIconFinder = find.byIcon(Icons.edit_rounded);
    expect(editIconFinder, findsOneWidget);

    await tester.tap(editIconFinder);
    await tester.pumpAndSettle();

    expect(find.text('Edit Display Name'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    // Enter some text into the field
    await tester.enterText(find.byType(TextField), 'Champion User');
    await tester.pump();

    // Close the dialog using Cancel button
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Verify dialog dismissed cleanly with zero exceptions
    expect(find.text('Edit Display Name'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
