import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/create_expense.dart';
import 'package:homehq/features/expense/domain/usecases/update_expense.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_form_bloc.dart';
import 'package:homehq/features/expense/presentation/pages/add_expense_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/usecases/get_household_members.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockExpenseFormBloc extends MockBloc<ExpenseFormEvent, ExpenseFormState> implements ExpenseFormBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}
class MockGetHouseholdMembers extends Mock implements GetHouseholdMembers {}
class MockCreateExpense extends Mock implements CreateExpense {}
class MockUpdateExpense extends Mock implements UpdateExpense {}

void main() {
  group('Paid By Luxury Dropdown and Edit Persistence Tests', () {
    late MockAuthBloc mockAuthBloc;
    late MockHouseholdBloc mockHouseholdBloc;
    late MockExpenseFormBloc mockExpenseFormBloc;
    late MockSettingsBloc mockSettingsBloc;
    late MockGetHouseholdMembers mockGetHouseholdMembers;

    final currentUser = AppUser(
      uid: 'u1',
      email: 'user@test.com',
      displayName: 'Shahryar',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final sharedHousehold = Household(
      id: 'h2',
      name: 'Trip',
      inviteCode: 'CODE34',
      memberIds: const ['u1', 'u2', 'u3'],
      roles: const {'u1': 'admin', 'u2': 'member', 'u3': 'member'},
      createdBy: 'u1',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final membersList = [
      {'uid': 'u1', 'displayName': 'Shahryar', 'photoUrl': ''},
      {'uid': 'u2', 'displayName': 'Sherry', 'photoUrl': ''},
      {'uid': 'u3', 'displayName': 'Guest', 'photoUrl': ''},
    ];

    setUp(() {
      mockAuthBloc = MockAuthBloc();
      mockHouseholdBloc = MockHouseholdBloc();
      mockExpenseFormBloc = MockExpenseFormBloc();
      mockSettingsBloc = MockSettingsBloc();
      mockGetHouseholdMembers = MockGetHouseholdMembers();

      when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
      when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
        households: [sharedHousehold],
        members: const [],
        activeHouseholdId: 'h2',
      ));
      when(() => mockExpenseFormBloc.state).thenReturn(ExpenseFormInitial());
      when(() => mockSettingsBloc.state).thenReturn(const SettingsState(
        currencyCode: 'PKR',
        themeMode: ThemeMode.system,
        notificationsEnabled: true,
      ));
      when(() => mockGetHouseholdMembers(any())).thenAnswer((_) async => const Right([]));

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

    Widget buildTestApp({Expense? expense}) {
      return MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
          BlocProvider<ExpenseFormBloc>.value(value: mockExpenseFormBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: MaterialApp(
          home: AddExpensePage(
            currentUserId: 'u1',
            activeHouseholdId: 'h2',
            householdMembers: membersList,
            expense: expense,
          ),
        ),
      );
    }

    testWidgets('Paid By dropdown is a PopupMenuButton positioned under and defaults to "You"', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pump();

      // Find PopupMenuButton for Paid By
      final paidByPopupFinder = find.widgetWithText(PopupMenuButton<String>, 'You');
      expect(paidByPopupFinder, findsOneWidget);

      final popup = tester.widget<PopupMenuButton<String>>(paidByPopupFinder);
      expect(popup.position, equals(PopupMenuPosition.under));
      expect(popup.offset, equals(const Offset(0, 6)));
      expect(popup.tooltip, equals('Select Paid By'));

      // Check the InputDecorator has label 'Paid By'
      final inputDecoratorFinder = find.descendant(
        of: paidByPopupFinder,
        matching: find.byType(InputDecorator),
      );
      expect(inputDecoratorFinder, findsOneWidget);
      final decorator = tester.widget<InputDecorator>(inputDecoratorFinder);
      expect(decorator.decoration.labelText, equals('Paid By'));
    });

    testWidgets('In edit mode with single payer, Paid By preserves single payer ("You")', (tester) async {
      final existingExpense = Expense(
        id: 'exp1',
        householdId: 'h2',
        title: 'Dinner',
        amount: 300.0,
        category: 'Food',
        paidBy: const {'u1': 300.0},
        paidByNames: const {'u1': 'Shahryar'},
        splitType: SplitType.equal,
        splits: const {'u1': 100.0, 'u2': 100.0, 'u3': 100.0},
        date: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await tester.pumpWidget(buildTestApp(expense: existingExpense));
      await tester.pump();

      // Should display "You" and NOT "Multiple People..."
      expect(find.text('You'), findsWidgets);
      expect(find.text('Multiple People...'), findsNothing);
      expect(find.text('Enter amount paid by each person:'), findsNothing);
    });
  });
}
