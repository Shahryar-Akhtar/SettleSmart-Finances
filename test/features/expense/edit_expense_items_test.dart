import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_form_bloc.dart';
import 'package:homehq/features/expense/presentation/pages/add_expense_page.dart';
import 'package:homehq/features/expense/presentation/widgets/amount_input.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/usecases/get_household_members.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockExpenseFormBloc extends MockBloc<ExpenseFormEvent, ExpenseFormState> implements ExpenseFormBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}
class MockGetHouseholdMembers extends Mock implements GetHouseholdMembers {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockExpenseFormBloc mockExpenseFormBloc;
  late MockSettingsBloc mockSettingsBloc;
  late MockGetHouseholdMembers mockGetHouseholdMembers;

  final currentUser = AppUser(
    uid: 'u1',
    email: 'user@test.com',
    displayName: 'User One',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testHousehold = Household(
    id: 'h1',
    name: 'Personal',
    inviteCode: 'CODE12',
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
      households: [testHousehold],
      members: const [],
      activeHouseholdId: 'h1',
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

  Widget buildWidget(Expense expense) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        BlocProvider<ExpenseFormBloc>.value(value: mockExpenseFormBloc),
        BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
      ],
      child: MaterialApp(
        home: AddExpensePage(
          expense: expense,
          activeHouseholdId: 'h1',
          currentUserId: 'u1',
        ),
      ),
    );
  }

  test('ReceiptItem parses itemized notes and extracts freeform notes cleanly', () {
    const rawNotes = '• spiderman (x1) - \$9.00 (≈ Rs2491.02) [Entertainment]\n• ironman (x1) - \$7.00 (≈ Rs1937.46)\nWatched at IMAX theatre';
    
    final items = ReceiptItem.parseListFromNotes(rawNotes, defaultCategory: 'Entertainment');
    expect(items.length, equals(2));
    expect(items[0].name, equals('spiderman'));
    expect(items[0].amount, equals(9.00));
    expect(items[0].currencySymbol, equals('\$'));
    expect(items[0].secondaryText, equals('≈ Rs2491.02'));
    expect(items[0].category, equals('Entertainment'));

    expect(items[1].name, equals('ironman'));
    expect(items[1].amount, equals(7.00));
    expect(items[1].currencySymbol, equals('\$'));
    expect(items[1].secondaryText, equals('≈ Rs1937.46'));
    expect(items[1].category, equals('Entertainment'));

    final freeform = ReceiptItem.extractFreeformNotes(rawNotes);
    expect(freeform, equals('Watched at IMAX theatre'));
  });

  testWidgets('AddExpensePage displays executive itemized breakdown instead of raw text in notes', (tester) async {
    final expense = Expense(
      id: 'e1',
      householdId: 'h1',
      title: 'movies',
      amount: 4705.26,
      category: 'Entertainment',
      paidBy: const {'u1': 4705.26},
      splits: const {'u1': 4705.26},
      notes: '• spiderman (x1) - \$9.00 (≈ Rs2491.02) [Entertainment]\n• ironman (x1) - \$7.00 (≈ Rs1937.46)',
      date: DateTime(2026, 10, 21),
      createdAt: DateTime(2026, 10, 21),
      updatedAt: DateTime(2026, 10, 21),
    );

    await tester.pumpWidget(buildWidget(expense));
    await tester.pump();

    // 1. Title should say Edit Expense
    expect(find.text('Edit Expense'), findsOneWidget);

    // 2. Executive Itemized Expenses card should be rendered
    expect(find.text('Itemized Expenses'), findsOneWidget);
    expect(find.text('2 items'), findsOneWidget);

    // 3. Both items should be rendered as distinct item rows with names, categories, and amounts
    expect(find.text('spiderman'), findsOneWidget);
    expect(find.text('ironman'), findsOneWidget);
    expect(find.text('\$9.00'), findsOneWidget);
    expect(find.text('\$7.00'), findsOneWidget);
    expect(find.text('≈ Rs2491.02'), findsOneWidget);
    expect(find.text('≈ Rs1937.46'), findsOneWidget);

    // 4. Subtotal footer should be present
    expect(find.text('Items Subtotal'), findsOneWidget);
    expect(find.text('\$16.00'), findsOneWidget);

    // 5. Notes text field must NOT contain the ugly bullet points
    expect(find.textContaining('• spiderman'), findsNothing);
    expect(find.textContaining('• ironman'), findsNothing);
  });

  testWidgets('Scrolling down and up on AddExpensePage does not autofocus amount field', (tester) async {
    final expense = Expense(
      id: 'e1',
      householdId: 'h1',
      title: 'Groceries',
      amount: 200.0,
      category: 'Groceries',
      paidBy: const {'u1': 200.0},
      splits: const {'u1': 200.0},
      notes: '',
      date: DateTime(2026, 10, 21),
      createdAt: DateTime(2026, 10, 21),
      updatedAt: DateTime(2026, 10, 21),
    );

    await tester.pumpWidget(buildWidget(expense));
    await tester.pumpAndSettle();

    // Verify initial render has AmountInput
    expect(find.byType(AmountInput), findsOneWidget);
    expect(find.text('200.0'), findsOneWidget);

    // Scroll down 400 pixels
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();

    // Scroll back up 400 pixels
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();

    // Verify amount is intact and keyboard was not forced open with autofocus
    final editable = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(editable.autofocus, isFalse);
    expect(editable.focusNode.hasFocus, isFalse);
  });
}
