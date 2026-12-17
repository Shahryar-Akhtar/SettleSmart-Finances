import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/theme/app_theme.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/dashboard/presentation/widgets/quick_actions_row.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_form_bloc.dart';
import 'package:homehq/features/expense/presentation/pages/add_expense_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/usecases/get_household_members.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState>
    implements HouseholdBloc {}

class MockExpenseFormBloc extends MockBloc<ExpenseFormEvent, ExpenseFormState>
    implements ExpenseFormBloc {}

class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState>
    implements SettingsBloc {}

class MockGetHouseholdMembers extends Mock implements GetHouseholdMembers {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthBloc mockAuthBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockExpenseFormBloc mockExpenseFormBloc;
  late MockSettingsBloc mockSettingsBloc;
  late MockGetHouseholdMembers mockGetHouseholdMembers;

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('scan_receipt_guest');
    Hive.init(tempDir.path);
    if (!Hive.isBoxOpen('settings_box')) {
      await Hive.openBox<dynamic>('settings_box');
    }
    if (!Hive.isBoxOpen('expenses_box')) {
      await Hive.openBox<dynamic>('expenses_box');
    }
  });

  setUp(() async {
    await Hive.box<dynamic>('settings_box').clear();
    await Hive.box<dynamic>('expenses_box').clear();

    mockAuthBloc = MockAuthBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    mockExpenseFormBloc = MockExpenseFormBloc();
    mockSettingsBloc = MockSettingsBloc();
    mockGetHouseholdMembers = MockGetHouseholdMembers();

    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());
    when(() => mockAuthBloc.stream)
        .thenAnswer((_) => Stream.value(const Unauthenticated()));

    when(() => mockHouseholdBloc.state).thenReturn(
      HouseholdsLoaded(
        households: [Household.demo],
        members: const [],
        activeHouseholdId: 'demo',
      ),
    );
    when(() => mockHouseholdBloc.stream)
        .thenAnswer((_) => Stream.value(mockHouseholdBloc.state));

    when(() => mockExpenseFormBloc.state).thenReturn(ExpenseFormInitial());
    when(() => mockExpenseFormBloc.stream)
        .thenAnswer((_) => Stream.value(ExpenseFormInitial()));

    when(() => mockSettingsBloc.state).thenReturn(
      const SettingsState(
        currencyCode: 'USD',
        themeMode: ThemeMode.dark,
        notificationsEnabled: true,
      ),
    );
    when(() => mockSettingsBloc.stream)
        .thenAnswer((_) => Stream.value(mockSettingsBloc.state));

    when(() => mockGetHouseholdMembers(any()))
        .thenAnswer((_) async => const Right([]));

    if (!sl.isRegistered<ExpenseFormBloc>()) {
      sl.registerFactory<ExpenseFormBloc>(() => mockExpenseFormBloc);
    }
    if (!sl.isRegistered<GetHouseholdMembers>()) {
      sl.registerSingleton<GetHouseholdMembers>(mockGetHouseholdMembers);
    }
  });

  tearDown(() {
    if (sl.isRegistered<ExpenseFormBloc>()) {
      sl.unregister<ExpenseFormBloc>();
    }
    if (sl.isRegistered<GetHouseholdMembers>()) {
      sl.unregister<GetHouseholdMembers>();
    }
  });

  testWidgets(
    'Dashboard QuickActionsRow blocks Scan Receipt in guest mode and shows SignUpBottomSheet',
    (tester) async {
      bool pushedAddExpense = false;
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: const QuickActionsRow(),
              ),
            ),
          ),
          GoRoute(
            path: '/expenses/add',
            builder: (_, __) {
              pushedAddExpense = true;
              return const Scaffold(body: Text('Add Expense Screen'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: mockAuthBloc,
          child: MaterialApp.router(
            theme: AppTheme.darkTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scan Receipt'));
      await tester.pumpAndSettle();

      expect(find.byType(SignUpBottomSheet), findsOneWidget);
      expect(find.text('Create an account to continue'), findsOneWidget);
      expect(pushedAddExpense, isFalse);

      // Dismiss SignUpBottomSheet and verify manual + Add Expense still works in demo mode (< 3 expenses).
      await tester.tap(find.text('Maybe later'));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpBottomSheet), findsNothing);

      await tester.tap(find.text('Add Expense'));
      await tester.pumpAndSettle();
      expect(pushedAddExpense, isTrue);
      expect(find.text('Add Expense Screen'), findsOneWidget);
    },
  );

  testWidgets(
    'AddExpensePage AppBar Scan Receipt action is blocked in demo/guest mode and shows SignUpBottomSheet',
    (tester) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: mockAuthBloc),
            BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
            BlocProvider<ExpenseFormBloc>.value(value: mockExpenseFormBloc),
            BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const AddExpensePage(
              currentUserId: 'guest_user',
              activeHouseholdId: 'demo',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final scanButtonFinder = find.byTooltip('Scan Receipt');
      expect(scanButtonFinder, findsOneWidget);

      await tester.tap(scanButtonFinder);
      await tester.pumpAndSettle();

      expect(find.byType(SignUpBottomSheet), findsOneWidget);
      expect(find.text('Create an account to continue'), findsOneWidget);
    },
  );
}
