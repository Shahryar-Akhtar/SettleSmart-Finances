import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/presentation/pages/all_spaces_analytics_page.dart';
import 'package:homehq/features/dashboard/presentation/widgets/category_chart.dart';
import 'package:homehq/features/dashboard/presentation/widgets/daily_spending_calendar.dart';
import 'package:homehq/features/dashboard/presentation/widgets/spending_pace_chart.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockSettingsBloc mockSettingsBloc;

  final currentUser = AppUser(
    uid: 'u1',
    email: 'user@test.com',
    displayName: 'User One',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final household1 = Household(
    id: 'h1',
    name: 'Personal',
    inviteCode: 'CODE1',
    memberIds: const ['u1'],
    roles: const {'u1': 'admin'},
    createdBy: 'u1',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final household2 = Household(
    id: 'h2',
    name: 'Penthouse Loft',
    inviteCode: 'CODE2',
    memberIds: const ['u1', 'u2'],
    roles: const {'u1': 'admin', 'u2': 'member'},
    createdBy: 'u1',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    mockSettingsBloc = MockSettingsBloc();

    when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
    when(() => mockSettingsBloc.state).thenReturn(const SettingsState(
      currencyCode: 'PKR',
      themeMode: ThemeMode.system,
      notificationsEnabled: true,
    ));
    when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
      households: [household1, household2],
      members: const [],
      activeHouseholdId: 'h1',
    ));
  });

  Widget buildTestPage() {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
      ],
      child: const MaterialApp(
        home: AllSpacesAnalyticsPage(),
      ),
    );
  }

  group('AllSpacesAnalyticsPage Widget Tests', () {
    testWidgets('renders all graphs individually stacked without tab switching', (tester) async {
      await tester.pumpWidget(buildTestPage());
      await tester.pumpAndSettle();

      // Verify title & All Spaces Combined badge
      expect(find.text('All Analytics'), findsOneWidget);
      expect(find.text('All Spaces Combined'), findsOneWidget);

      // Verify Hero card elements
      expect(find.text('TOTAL COMBINED SPEND'), findsOneWidget);
      expect(find.text('2 Spaces'), findsOneWidget);

      // Verify ALL sections are present concurrently (individually stacked)
      expect(find.text('SPENDING PACE & TREND'), findsOneWidget);
      expect(find.byType(SpendingPaceChart), findsOneWidget);

      expect(find.text('CATEGORY BREAKDOWN'), findsOneWidget);
      expect(find.byType(CategoryChart), findsOneWidget);

      expect(find.text('DAILY SPENDING CALENDAR'), findsOneWidget);
      expect(find.byType(DailySpendingCalendar), findsOneWidget);

      // No tab switching controls required - all graphs are rendered simultaneously
      expect(tester.takeException(), isNull);
    });

    testWidgets('navigates months using chevron buttons', (tester) async {
      await tester.pumpWidget(buildTestPage());
      await tester.pumpAndSettle();

      // Find chevrons
      final prevBtn = find.byIcon(Icons.chevron_left_rounded);
      expect(prevBtn, findsWidgets);

      await tester.tap(prevBtn.first);
      await tester.pumpAndSettle();

      // Today button has been removed per design request
      expect(find.text('Today'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('formats in personal currency (PKR/Rs) even when active household is USD', (tester) async {
      final usdHousehold = Household(
        id: 'h_usd',
        name: 'Testing USD Space',
        inviteCode: 'USD1',
        currency: 'USD',
        memberIds: const ['u1'],
        roles: const {'u1': 'admin'},
        createdBy: 'u1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
        households: [household1, usdHousehold],
        members: const [],
        activeHouseholdId: 'h_usd', // Active is USD
      ));

      await tester.pumpWidget(buildTestPage());
      await tester.pumpAndSettle();

      // Total combined spend should format in PKR (Rs0) rather than USD ($0)
      expect(find.text('Rs0'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Instant month switching does not display SettleSmartMascotLoader on All Analytics', (tester) async {
      await tester.pumpWidget(buildTestPage());
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final prevMonthLabel = DateFormat('MMMM yyyy').format(DateTime(now.year, now.month - 1, 1));
      final nextMonthLabel = DateFormat('MMMM yyyy').format(DateTime(now.year, now.month + 1, 1));

      // Tap Previous Month
      final prevBtn = find.byIcon(Icons.chevron_left_rounded);
      await tester.tap(prevBtn.first);
      // Exactly 1 frame pump
      await tester.pump();

      // Month label must change immediately with NO mascot loader on frame 1
      expect(find.text(prevMonthLabel), findsOneWidget);
      expect(find.byType(SettleSmartMascotLoader), findsNothing);

      // Tap Next Month twice to go to next month
      final nextBtn = find.byIcon(Icons.chevron_right_rounded);
      await tester.tap(nextBtn.first);
      await tester.pump();
      await tester.tap(nextBtn.first);
      await tester.pump();

      expect(find.text(nextMonthLabel), findsOneWidget);
      expect(find.byType(SettleSmartMascotLoader), findsNothing);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Opens immediately on frame 1 without any initial loader on All Analytics', (tester) async {
      await tester.pumpWidget(buildTestPage());
      // Render frame 1 only!
      await tester.pump();

      expect(find.text('All Analytics'), findsOneWidget);
      expect(find.byType(SettleSmartMascotLoader), findsNothing);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('filters by space when space chip is tapped', (tester) async {
      await tester.pumpWidget(buildTestPage());
      await tester.pumpAndSettle();

      // Space chips are present
      expect(find.text('All Spaces'), findsOneWidget);
      expect(find.text('Personal'), findsWidgets);
      expect(find.text('Penthouse Loft'), findsWidgets);

      // Tap Penthouse Loft chip
      await tester.tap(find.text('Penthouse Loft').first);
      await tester.pumpAndSettle();

      // Badge in AppBar updates
      expect(find.text('Penthouse Loft Space'), findsOneWidget);

      // Tap All Spaces chip to reset
      await tester.tap(find.text('All Spaces').first);
      await tester.pumpAndSettle();

      expect(find.text('All Spaces Combined'), findsOneWidget);
    });
  });
}
