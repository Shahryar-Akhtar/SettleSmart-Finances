import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_form_bloc.dart';
import 'package:homehq/features/expense/presentation/pages/review_receipt_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockExpenseFormBloc extends MockBloc<ExpenseFormEvent, ExpenseFormState> implements ExpenseFormBloc {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockExpenseFormBloc mockExpenseFormBloc;

  final currentUser = AppUser(
    uid: 'u1',
    email: 'user@test.com',
    displayName: 'User One',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testHousehold = Household(
    id: 'h1',
    name: 'Home',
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

    when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
    when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
      households: [testHousehold],
      members: const [],
      activeHouseholdId: 'h1',
    ));
    when(() => mockExpenseFormBloc.state).thenReturn(ExpenseFormInitial());
  });

  Widget buildWidget(ReceiptData receipt) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        BlocProvider<ExpenseFormBloc>.value(value: mockExpenseFormBloc),
      ],
      child: MaterialApp(
        home: ReviewReceiptPage(
          receiptData: receipt,
          initialHouseholdId: 'h1',
        ),
      ),
    );
  }

  testWidgets('ReviewReceiptPage displays merchant name and extracted items', (tester) async {
    final receipt = ReceiptData(
      totalAmount: 450.0,
      merchantName: 'Super Fresh Market',
      date: '2026-10-21',
      items: [
        ReceiptItem(name: 'Fresh Apples 1kg', amount: 200.0, category: 'Groceries'),
        ReceiptItem(name: 'Mineral Water 1.5L', amount: 250.0, category: 'Groceries'),
      ],
    );

    await tester.pumpWidget(buildWidget(receipt));
    await tester.pump();

    expect(find.text('Review Receipt'), findsOneWidget);
    expect(find.text('Super Fresh Market'), findsOneWidget);
    expect(find.text('Fresh Apples 1kg'), findsOneWidget);
    expect(find.text('Mineral Water 1.5L'), findsOneWidget);
    expect(find.text('Matches Receipt'), findsOneWidget);
  });

  testWidgets('ReviewReceiptPage allows deleting an item with undo snackbar', (tester) async {
    final receipt = ReceiptData(
      totalAmount: 300.0,
      merchantName: 'Corner Store',
      date: '2026-10-21',
      items: [
        ReceiptItem(name: 'Soda Can', amount: 100.0, category: 'Groceries'),
        ReceiptItem(name: 'Chips', amount: 200.0, category: 'Groceries'),
      ],
    );

    await tester.pumpWidget(buildWidget(receipt));
    await tester.pump();

    // Tap delete on first item
    final deleteButtons = find.byIcon(Icons.delete_outline_rounded);
    expect(deleteButtons, findsNWidgets(2));
    await tester.tap(deleteButtons.first);
    await tester.pump();

    // Verify item deleted from list and snackbar shown
    expect(find.text('Chips'), findsOneWidget);
    expect(find.text('Removed "Soda Can"'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('Prompts user when items total does not match bill total and handles typo', (tester) async {
    final receipt = ReceiptData(
      totalAmount: 1000.0,
      merchantName: 'foods',
      date: '2026-10-21',
      items: [
        ReceiptItem(name: 'Item 1', amount: 400.0, category: 'Dining'),
        ReceiptItem(name: 'Item 2', amount: 500.0, category: 'Shopping'),
      ],
    );

    await tester.pumpWidget(buildWidget(receipt));
    await tester.pump();

    // Verify Diff badge shows Rs100.00 difference
    expect(find.textContaining('Diff:'), findsOneWidget);

    // Tap Save button
    final saveButton = find.textContaining('Save');
    expect(saveButton, findsOneWidget);
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    // Verify dialog appears asking if remaining was tax
    expect(find.text('Unallocated Amount'), findsOneWidget);
    expect(find.text('Remaining Difference:'), findsOneWidget);
    expect(find.textContaining('Was the remaining amount Tax, Tip, or Service Charges?'), findsOneWidget);
    expect(find.text('No, It\'s a Typo'), findsOneWidget);
    expect(find.textContaining('Yes, Add as Tax'), findsOneWidget);

    // Tap 'No, It\'s a Typo'
    await tester.tap(find.text('No, It\'s a Typo'));
    await tester.pumpAndSettle();

    // Verify error snackbar is displayed so user can fix their typo
    expect(find.textContaining('does not match total bill'), findsOneWidget);
  });

  testWidgets('Can add remaining amount as tax via quick button', (tester) async {
    final receipt = ReceiptData(
      totalAmount: 1000.0,
      merchantName: 'foods',
      date: '2026-10-21',
      items: [
        ReceiptItem(name: 'Item 1', amount: 400.0, category: 'Dining'),
        ReceiptItem(name: 'Item 2', amount: 500.0, category: 'Shopping'),
      ],
    );

    await tester.pumpWidget(buildWidget(receipt));
    await tester.pump();

    // Tap '+ Add Tax' quick button in the balance card
    final addTaxQuickButton = find.textContaining('+ Add Tax');
    expect(addTaxQuickButton, findsOneWidget);
    await tester.tap(addTaxQuickButton);
    await tester.pumpAndSettle();

    // Verify tax item was added
    expect(find.text('Tax / Surcharge'), findsOneWidget);
    expect(find.text('Matches Receipt'), findsOneWidget);
  });

  testWidgets('New item inherits defaultCategory passed to ReviewReceiptPage', (tester) async {
    final receipt = ReceiptData(
      totalAmount: 0.0,
      merchantName: 'Zara',
      date: '2026-10-21',
      items: [],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        ],
        child: MaterialApp(
          home: ReviewReceiptPage(
            receiptData: receipt,
            defaultCategory: 'Shopping',
          ),
        ),
      ),
    );
    await tester.pump();

    // Verify initial blank item created has Shopping category
    expect(find.text('Shopping'), findsAtLeastNWidgets(1));

    // Tap Add Item
    final addItemBtn = find.text('Add Item');
    await tester.ensureVisible(addItemBtn);
    await tester.tap(addItemBtn);
    await tester.pumpAndSettle();

    // Both items should now have 'Shopping' as their default category
    expect(find.text('Shopping'), findsAtLeastNWidgets(2));
  });

  testWidgets('Manual mode locks space selector, keeps currency pill, removes itemized switch, and shows Save Items button', (tester) async {
    final receipt = ReceiptData(
      totalAmount: 150.0,
      merchantName: 'Walmart',
      date: '2026-10-21',
      currency: 'USD',
      items: [
        ReceiptItem(name: 'Item 1', amount: 50.0, category: 'Groceries'),
        ReceiptItem(name: 'Item 2', amount: 100.0, category: 'Groceries'),
      ],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
          BlocProvider<ExpenseFormBloc>.value(value: mockExpenseFormBloc),
        ],
        child: MaterialApp(
          home: ReviewReceiptPage(
            receiptData: receipt,
            initialHouseholdId: 'h1',
            isManual: true,
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Title should say 'Itemize Expense'
    expect(find.text('Itemize Expense'), findsOneWidget);

    // 2. Space Selector dropdown should NOT be rendered in manual mode (locked to initial space)
    expect(find.byType(DropdownButton<String>), findsNothing);
    // Paid-in currency pill SHOULD be rendered
    expect(find.text('Paid in USD'), findsOneWidget);

    // 3. Segmented switch for Itemized vs Single Combined should NOT be rendered (single combined always)
    expect(find.text('Single Combined'), findsNothing);

    // 4. Items Sum should display $ symbol (USD currency from manual entry)
    expect(find.text('\$150.00'), findsWidgets);

    // 5. Save button should say 'Save Items'
    expect(find.text('Save Items'), findsOneWidget);
  });

  testWidgets('Receipt scan mode shows space selector and Paid in pills without separate itemized switch', (tester) async {
    final receipt = ReceiptData(
      totalAmount: 150.0,
      merchantName: 'Walmart',
      date: '2026-10-21',
      currency: 'USD',
      items: [
        ReceiptItem(name: 'Item 1', amount: 50.0, category: 'Groceries'),
        ReceiptItem(name: 'Item 2', amount: 100.0, category: 'Groceries'),
      ],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
          BlocProvider<ExpenseFormBloc>.value(value: mockExpenseFormBloc),
        ],
        child: MaterialApp(
          home: ReviewReceiptPage(
            receiptData: receipt,
            initialHouseholdId: 'h1',
            isManual: false,
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Title should say 'Review Receipt'
    expect(find.text('Review Receipt'), findsOneWidget);

    // 2. Space selector and Paid in pills SHOULD be present in scan mode
    expect(find.text('Paid in USD'), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsOneWidget);

    // 3. Segmented switch should NOT be present (single combined mode always)
    expect(find.text('Single Combined'), findsNothing);
  });
}
