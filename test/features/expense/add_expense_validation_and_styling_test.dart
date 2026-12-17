import 'package:homehq/core/widgets/premium_primary_button.dart';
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
  group('ExpenseFormBloc Zero Amount Validation', () {
    late MockCreateExpense mockCreateExpense;
    late MockUpdateExpense mockUpdateExpense;
    late ExpenseFormBloc bloc;

    final zeroExpense = Expense(
      id: 'e0',
      householdId: 'h1',
      title: 'Zero Expense',
      amount: 0.0,
      category: 'Groceries',
      paidBy: const {'u1': 0.0},
      splits: const {},
      date: DateTime.now(),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    setUpAll(() {
      registerFallbackValue(zeroExpense);
      registerFallbackValue(SubmitExpense(zeroExpense));
    });

    setUp(() {
      mockCreateExpense = MockCreateExpense();
      mockUpdateExpense = MockUpdateExpense();
      bloc = ExpenseFormBloc(mockCreateExpense, mockUpdateExpense);
    });

    tearDown(() {
      bloc.close();
    });

    test('SubmitExpense with 0 amount emits ExpenseFormError', () async {
      expectLater(
        bloc.stream,
        emitsInOrder([
          const ExpenseFormError('Expense amount must be greater than 0.'),
        ]),
      );

      bloc.add(SubmitExpense(zeroExpense));
      verifyNever(() => mockCreateExpense(any()));
    });

    test('UpdateExpenseSubmitted with 0 amount emits ExpenseFormError', () async {
      expectLater(
        bloc.stream,
        emitsInOrder([
          const ExpenseFormError('Expense amount must be greater than 0.'),
        ]),
      );

      bloc.add(UpdateExpenseSubmitted(zeroExpense));
      verifyNever(() => mockUpdateExpense(any()));
    });
  });

  group('AddExpensePage UI & Styling Tests', () {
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

    final personalHousehold = Household(
      id: 'h1',
      name: 'Personal',
      inviteCode: 'CODE12',
      memberIds: const ['u1'],
      roles: const {'u1': 'admin'},
      createdBy: 'u1',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final completionHousehold = Household(
      id: 'h2',
      name: 'Completion',
      inviteCode: 'CODE34',
      memberIds: const ['u1'],
      roles: const {'u1': 'admin'},
      createdBy: 'u1',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    setUp(() {
      mockAuthBloc = MockAuthBloc();
      mockHouseholdBloc = MockHouseholdBloc();
      mockExpenseFormBloc = MockExpenseFormBloc();
      mockSettingsBloc = MockSettingsBloc();
      mockGetHouseholdMembers = MockGetHouseholdMembers();

      when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
      when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
        households: [personalHousehold, completionHousehold],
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

    Widget buildTestApp() {
      return MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
          BlocProvider<ExpenseFormBloc>.value(value: mockExpenseFormBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: const MaterialApp(
          home: AddExpensePage(
            currentUserId: 'u1',
            activeHouseholdId: 'h2',
          ),
        ),
      );
    }

    testWidgets('Expense Title card has persistent FloatingLabelBehavior.always and primary border', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pump();

      // Find TextField inside TextFormField for Expense Title
      final textField = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Expense Title *'),
          matching: find.byType(TextField),
        ),
      );

      final decoration = textField.decoration!;
      expect(decoration.floatingLabelBehavior, equals(FloatingLabelBehavior.always));
      expect(decoration.enabledBorder, isA<OutlineInputBorder>());
      expect(decoration.focusedBorder, isA<OutlineInputBorder>());
    });

    testWidgets('Space selector is a PopupMenuButton configured with PopupMenuPosition.under', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pump();

      // Look for the PopupMenuButton for selecting space
      final popupFinder = find.byType(PopupMenuButton<String>);
      expect(popupFinder, findsWidgets);

      final popupWidget = tester.widget<PopupMenuButton<String>>(popupFinder.first);
      expect(popupWidget.position, equals(PopupMenuPosition.under));
      expect(find.text('Space'), findsWidgets);
    });

    testWidgets('Submitting 0 amount is prevented and triggers SnackBar feedback', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestApp());
      await tester.pump();

      // Enter a title
      final titleField = find.descendant(
        of: find.byType(TextFormField),
        matching: find.byType(TextField),
      ).first;
      await tester.enterText(titleField, 'Grocery Test');
      await tester.pump();

      // Amount is 0 (or empty, which parses to 0)
      // Tap luxury submit button (at bottom of scroll)
      final submitButton = find.byType(PremiumPrimaryButton);
      expect(submitButton, findsOneWidget);
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pump();

      // Verify SnackBar error message is shown
      expect(find.text('Expense amount must be greater than 0.'), findsOneWidget);
      // Verify bloc was never called to create an expense
      verifyNever(() => mockExpenseFormBloc.add(any()));
    });
  });
}
