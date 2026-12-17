import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/widgets/space_switcher_button.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_list_bloc.dart';
import 'package:homehq/features/expense/presentation/pages/expense_list_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';

class MockExpenseListBloc extends MockBloc<ExpenseListEvent, ExpenseListState> implements ExpenseListBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  late MockExpenseListBloc mockExpenseListBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockAuthBloc mockAuthBloc;

  final currentUser = AppUser(
    uid: 'u1',
    email: 'user@test.com',
    displayName: 'Test User',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final household = Household(
    id: 'h1',
    name: 'Personal',
    inviteCode: 'CODE1',
    memberIds: const ['u1'],
    roles: const {'u1': 'admin'},
    createdBy: 'u1',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final sampleExpenses = [
    Expense(
      id: 'e1',
      householdId: 'h1',
      title: 'Groceries Store',
      amount: 1500.0,
      category: 'Groceries',
      paidBy: const {'u1': 1500.0},
      splits: const {'u1': 1500.0},
      date: DateTime.now(),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
    Expense(
      id: 'e2',
      householdId: 'h1',
      title: 'Cafe Lunch',
      amount: 800.0,
      category: 'Dining',
      paidBy: const {'u1': 800.0},
      splits: const {'u1': 800.0},
      date: DateTime.now(),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
  ];

  setUp(() {
    mockExpenseListBloc = MockExpenseListBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    mockAuthBloc = MockAuthBloc();

    when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
    when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
      households: [household],
      members: const [],
      activeHouseholdId: 'h1',
    ));
    when(() => mockExpenseListBloc.state).thenReturn(ExpenseListLoaded(
      expenses: sampleExpenses,
      filteredExpenses: sampleExpenses,
    ));
  });

  Widget createWidgetUnderTest() {
    return MaterialApp(
      home: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
          BlocProvider<ExpenseListBloc>.value(value: mockExpenseListBloc),
        ],
        child: const ExpenseListView(),
      ),
    );
  }

  testWidgets('Top AppBar contains only title and SpaceSwitcherButton, no filter icon', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Verify Title "Expenses" exists in AppBar
    expect(find.text('Expenses'), findsOneWidget);

    // Verify SpaceSwitcherButton exists in AppBar
    expect(find.byType(SpaceSwitcherButton), findsOneWidget);

    // Verify AppBar does NOT have the old filter icon
    final appBarFinder = find.byType(AppBar);
    expect(appBarFinder, findsOneWidget);
    expect(
      find.descendant(of: appBarFinder, matching: find.byIcon(Icons.filter_list)),
      findsNothing,
    );
  });

  testWidgets('Filter header bar renders with Filter pill, All chip, and Category chips in body', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Verify Filter button pill is present in body
    expect(find.text('Filter'), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);

    // Verify All chip with count is present
    expect(find.text('All (2)'), findsOneWidget);

    // Verify dynamic category chips with counts are present
    expect(find.text('Groceries (1)'), findsOneWidget);
    expect(find.text('Dining (1)'), findsOneWidget);
  });
}
