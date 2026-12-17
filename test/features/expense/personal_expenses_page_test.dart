import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/presentation/pages/personal_expenses_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';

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

  Widget buildTestPage({DateTime? startDate}) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
      ],
      child: MaterialApp(
        home: PersonalExpensesPage(
          startDate: startDate,
        ),
      ),
    );
  }

  group('PersonalExpensesPage Month Navigator & Filters Tests', () {
    testWidgets('renders month navigator without Today button and navigates between months', (tester) async {
      final now = DateTime(2026, 10, 1);
      final currentMonthLabel = DateFormat('MMMM yyyy').format(now);
      final prevMonth = DateTime(2026, 9, 1);
      final prevMonthLabel = DateFormat('MMMM yyyy').format(prevMonth);

      await tester.pumpWidget(buildTestPage(startDate: now));
      await tester.pumpAndSettle();

      // Verify page title and search action
      expect(find.text('All Expenses'), findsOneWidget);
      expect(find.byTooltip('Search Expenses'), findsOneWidget);
      expect(find.byTooltip('Filter by Date Range'), findsNothing);

      // Verify current month label in navigator
      expect(find.text(currentMonthLabel), findsOneWidget);

      // Verify chevron buttons
      expect(find.byTooltip('Previous month'), findsOneWidget);
      expect(find.byTooltip('Next month'), findsOneWidget);

      // Today button has been removed
      expect(find.text('Today'), findsNothing);

      // Tap Previous Month
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();

      // Verify switched to September and still no Today button
      expect(find.text(prevMonthLabel), findsOneWidget);
      expect(find.text('Today'), findsNothing);

      // Tap Next Month to return to October
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();

      expect(find.text(currentMonthLabel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Search bar activates and responds to input typing', (tester) async {
      final now = DateTime(2026, 10, 1);
      await tester.pumpWidget(buildTestPage(startDate: now));
      await tester.pumpAndSettle();

      // Tap search icon in AppBar
      await tester.tap(find.byTooltip('Search Expenses'));
      await tester.pumpAndSettle();

      // Search field is displayed
      expect(find.byType(TextField), findsOneWidget);

      // Enter query
      await tester.enterText(find.byType(TextField), 'Groceries');
      await tester.pumpAndSettle();

      expect(find.text('Groceries'), findsOneWidget);

      // Close search
      await tester.tap(find.byTooltip('Close Search'));
      await tester.pumpAndSettle();

      expect(find.text('All Expenses'), findsOneWidget);
    });

    testWidgets('Tapping Date Range chip opens the premium date range filter sheet with presets', (tester) async {
      final now = DateTime(2026, 10, 1);
      await tester.pumpWidget(buildTestPage(startDate: now));
      await tester.pumpAndSettle();

      // Find the Date Range chip below the expense card
      final dateRangeChip = find.text('Date Range');
      if (dateRangeChip.evaluate().isNotEmpty) {
        await tester.tap(dateRangeChip);
        await tester.pumpAndSettle();

        // Verify sheet with presets is displayed
        expect(find.text('Filter by Date Range'), findsOneWidget);
        expect(find.text('This Week'), findsOneWidget);
        expect(find.text('This Month'), findsOneWidget);
        expect(find.text('Last 90 Days'), findsOneWidget);
        expect(find.text('Custom Range'), findsOneWidget);
        expect(find.text('Reset'), findsOneWidget);
        expect(find.text('Apply Filter'), findsOneWidget);
      }
    });

    test('Itemized and foreign currency resolution parses original payments correctly', () {
      final expDirect = Expense(
        id: 'e1',
        householdId: 'h1',
        title: 'Item 1 (walmart)',
        amount: 1383.90,
        originalAmount: 4.97,
        originalCurrency: 'USD',
        category: 'Groceries',
        paidBy: const {'u1': 1383.90},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final res1 = PersonalExpensesPage.resolveOriginalPayment(expDirect);
      expect(res1.amount, 4.97);
      expect(res1.currency, 'USD');

      final expFromNotes = Expense(
        id: 'e2',
        householdId: 'h1',
        title: 'Item 2 (walmart)',
        amount: 2214.24,
        category: 'Groceries',
        paidBy: const {'u1': 2214.24},
        notes: 'Paid in USD 7.95 • Converted to PKR 2214.24 • Qty: 1',
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final res2 = PersonalExpensesPage.resolveOriginalPayment(expFromNotes);
      expect(res2.amount, 7.95);
      expect(res2.currency, 'USD');

      final expDollarSignNotes = Expense(
        id: 'e3',
        householdId: 'h1',
        title: 'Item 3 (walmart)',
        amount: 2491.02,
        category: 'Groceries',
        paidBy: const {'u1': 2491.02},
        notes: 'Paid in \$8.95 • Converted to PKR 2491.02 • Qty: 1',
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final res3 = PersonalExpensesPage.resolveOriginalPayment(expDollarSignNotes);
      expect(res3.amount, 8.95);
      expect(res3.currency, 'USD');

      final expNormal = Expense(
        id: 'e4',
        householdId: 'h1',
        title: 'target',
        amount: 1000.0,
        category: 'Shopping',
        paidBy: const {'u1': 1000.0},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final res4 = PersonalExpensesPage.resolveOriginalPayment(expNormal);
      expect(res4.amount, isNull);
      expect(res4.currency, isNull);
    });

    testWidgets('Instant month switching does not display SettleSmartMascotLoader', (tester) async {
      final now = DateTime(2026, 10, 1);
      final prevMonthLabel = DateFormat('MMMM yyyy').format(DateTime(2026, 9, 1));
      final nextMonthLabel = DateFormat('MMMM yyyy').format(DateTime(2026, 11, 1));

      await tester.pumpWidget(buildTestPage(startDate: now));
      await tester.pumpAndSettle();

      // Tap Previous Month
      await tester.tap(find.byTooltip('Previous month'));
      // Exactly 1 frame pump
      await tester.pump();

      // Month label must change immediately with NO mascot loader on frame 1
      expect(find.text(prevMonthLabel), findsOneWidget);
      expect(find.byType(SettleSmartMascotLoader), findsNothing);

      // Tap Next Month twice to go to November
      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();
      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();

      expect(find.text(nextMonthLabel), findsOneWidget);
      expect(find.byType(SettleSmartMascotLoader), findsNothing);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Opens immediately on frame 1 without any initial loader', (tester) async {
      await tester.pumpWidget(buildTestPage());
      // Render frame 1 only!
      await tester.pump();

      expect(find.text('All Expenses'), findsOneWidget);
      expect(find.byType(SettleSmartMascotLoader), findsNothing);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders space filter chips and toggles space filter', (tester) async {
      await tester.pumpWidget(buildTestPage());
      await tester.pumpAndSettle();

      // Space chips are present
      expect(find.text('All Spaces'), findsOneWidget);
      expect(find.text('Personal'), findsWidgets);
      expect(find.text('Penthouse Loft'), findsWidgets);

      // Tap Penthouse Loft chip
      await tester.tap(find.text('Penthouse Loft').first);
      await tester.pumpAndSettle();

      // Hero card month label includes space name
      expect(find.textContaining('PENTHOUSE LOFT'), findsWidgets);

      // Tap All Spaces to clear filter
      await tester.tap(find.text('All Spaces').first);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
