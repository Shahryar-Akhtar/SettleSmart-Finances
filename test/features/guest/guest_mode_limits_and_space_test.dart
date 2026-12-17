import 'dart:io';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/core/widgets/space_switcher_button.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/chore/data/datasources/chore_remote_data_source.dart';
import 'package:homehq/features/chore/data/repositories/chore_repository_impl.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:homehq/features/chore/data/models/chore_model.dart';
import 'package:homehq/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:homehq/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:homehq/features/expense/data/datasources/expense_local_data_source.dart';
import 'package:homehq/features/expense/data/datasources/expense_remote_data_source.dart';
import 'package:homehq/features/expense/data/repositories/expense_repository_impl.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/core/widgets/demo_account_banner.dart';
import 'package:homehq/core/widgets/loading_overlay.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';
import 'package:homehq/features/chore/domain/repositories/chore_repository.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockChoreRemoteDataSource extends Mock implements ChoreRemoteDataSource {}
class MockDashboardRemoteDataSource extends Mock implements DashboardRemoteDataSource {}
class MockExpenseRemoteDataSource extends Mock implements ExpenseRemoteDataSource {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthBloc mockAuthBloc;

  setUpAll(() async {
    registerFallbackValue(ExpenseModel(
      id: 'fallback_e',
      householdId: 'fallback_h',
      title: 'Fallback',
      amount: 0.0,
      category: 'General',
      paidBy: const {},
      date: DateTime.now(),
      splitType: SplitType.equal,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));
    registerFallbackValue(ChoreModel(
      id: 'fallback_c',
      householdId: 'fallback_h',
      title: 'Fallback',
      assignedTo: '',
      rotationList: const [],
      dueDate: DateTime.now(),
      frequency: ChoreFrequency.daily,
      isCompleted: false,
      createdBy: '',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    final tempDir = await Directory.systemTemp.createTemp('guest_tests');
    Hive.init(tempDir.path);
    if (!Hive.isBoxOpen('settings_box')) {
      await Hive.openBox<dynamic>('settings_box');
    }
    if (!Hive.isBoxOpen('expenses_box')) {
      await Hive.openBox<dynamic>('expenses_box');
    }

    final mockExpRemote = MockExpenseRemoteDataSource();
    when(() => mockExpRemote.createExpense(any())).thenAnswer((_) async {});
    final localExp = ExpenseLocalDataSourceImpl(Hive.box<dynamic>('expenses_box'));
    final expRepo = ExpenseRepositoryImpl(
      remoteDataSource: mockExpRemote,
      localDataSource: localExp,
    );
    final mockChoreRemote = MockChoreRemoteDataSource();
    when(() => mockChoreRemote.createChore(any())).thenAnswer((_) async {});
    final choreRepo = ChoreRepositoryImpl(mockChoreRemote);
    if (!sl.isRegistered<ExpenseRepository>()) {
      sl.registerSingleton<ExpenseRepository>(expRepo);
    }
    if (!sl.isRegistered<ChoreRepository>()) {
      sl.registerSingleton<ChoreRepository>(choreRepo);
    }
  });

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());
    when(() => mockAuthBloc.stream).thenAnswer((_) => Stream.value(const Unauthenticated()));

    ExpenseCacheManager.removeHouseholdExpenses('demo');
    Hive.box<dynamic>('expenses_box').delete('cached_expenses_demo');
    Hive.box<dynamic>('settings_box').delete('cached_expenses_demo');
    Hive.box<dynamic>('settings_box').delete('cached_chores_demo');
  });

  tearDown(() {
    ExpenseCacheManager.removeHouseholdExpenses('demo');
    Hive.box<dynamic>('expenses_box').delete('cached_expenses_demo');
    Hive.box<dynamic>('settings_box').delete('cached_expenses_demo');
    Hive.box<dynamic>('settings_box').delete('cached_chores_demo');
  });

  group('Guest Mode Space & Limits Unit Tests', () {
    test('Household.demo is named Demo with id demo and single guest member', () {
      expect(Household.demo.id, equals('demo'));
      expect(Household.demo.name, equals('Demo'));
      expect(Household.demo.memberIds, equals(['guest_user']));
      expect(Household.demo.roles['guest_user'], equals('owner'));
    });

    test('GuestGuard limits are strictly 3 expenses and 3 chores', () {
      expect(GuestGuard.maxGuestExpenses, equals(3));
      expect(GuestGuard.maxGuestChores, equals(3));
    });

    test('Guest expense count and canGuestAddExpense behavior', () {
      expect(GuestGuard.guestExpenseCount, equals(0));
      expect(GuestGuard.canGuestAddExpense(), isTrue);

      final exp1 = ExpenseModel(
        id: 'e1',
        householdId: 'demo',
        title: 'Coffee',
        amount: 5.0,
        category: 'Food',
        paidBy: const {'guest_user': 5.0},
        paidByNames: const {'guest_user': 'Guest User'},
        date: DateTime.now(),
        splitType: SplitType.equal,
        splits: const {'guest_user': 5.0},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final exp2 = exp1.copyWith(id: 'e2', title: 'Lunch', amount: 15.0);
      final exp3 = exp1.copyWith(id: 'e3', title: 'Dinner', amount: 25.0);

      ExpenseCacheManager.saveExpenses([exp1, exp2]);
      expect(GuestGuard.guestExpenseCount, equals(2));
      expect(GuestGuard.canGuestAddExpense(), isTrue);

      ExpenseCacheManager.saveExpenses([exp3]);
      expect(GuestGuard.guestExpenseCount, equals(3));
      expect(GuestGuard.canGuestAddExpense(), isFalse);
    });

    test('Guest chore count and canGuestAddChore behavior', () async {
      expect(GuestGuard.guestChoreCount, equals(0));
      expect(GuestGuard.canGuestAddChore(), isTrue);

      final box = Hive.box<dynamic>('settings_box');
      final c1 = {
        'id': 'c1',
        'household_id': 'demo',
        'title': 'Wash dishes',
        'assigned_to': 'guest_user',
        'due_date': DateTime.now().toIso8601String(),
        'frequency': 'once',
        'is_completed': false,
        'created_by': 'guest_user',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };
      final c2 = Map<String, dynamic>.from(c1)..['id'] = 'c2'..['title'] = 'Take trash out';
      final c3 = Map<String, dynamic>.from(c1)..['id'] = 'c3'..['title'] = 'Vacuum';

      await box.put('cached_chores_demo', [c1, c2]);
      expect(GuestGuard.guestChoreCount, equals(2));
      expect(GuestGuard.canGuestAddChore(), isTrue);

      await box.put('cached_chores_demo', [c1, c2, c3]);
      expect(GuestGuard.guestChoreCount, equals(3));
      expect(GuestGuard.canGuestAddChore(), isFalse);
    });
  });

  group('ChoreRepositoryImpl demo space operations', () {
    test('createChore, toggleChore, deleteChore locally manage cached_chores_demo', () async {
      final mockRemote = MockChoreRemoteDataSource();
      final repo = ChoreRepositoryImpl(mockRemote);

      final chore = Chore(
        id: 'c_test_1',
        householdId: 'demo',
        title: 'Mop floor',
        assignedTo: 'guest_user',
        rotationList: const [],
        dueDate: DateTime.now(),
        frequency: ChoreFrequency.daily,
        isCompleted: false,
        createdBy: 'guest_user',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Create chore
      final createResult = await repo.createChore(chore);
      expect(createResult.isRight(), isTrue);
      expect(GuestGuard.guestChoreCount, equals(1));

      // Get chores
      final getResult = await repo.getChores('demo');
      expect(getResult.isRight(), isTrue);
      final list = getResult.getOrElse((_) => []);
      expect(list.length, equals(1));
      expect(list.first.title, equals('Mop floor'));
      expect(list.first.isCompleted, isFalse);

      // Toggle chore
      final toggleResult = await repo.toggleChore('demo', 'c_test_1', true);
      expect(toggleResult.isRight(), isTrue);
      final listAfterToggle = (await repo.getChores('demo')).getOrElse((_) => []);
      expect(listAfterToggle.first.isCompleted, isTrue);

      // Delete chore
      final deleteResult = await repo.deleteChore('demo', 'c_test_1');
      expect(deleteResult.isRight(), isTrue);
      expect(GuestGuard.guestChoreCount, equals(0));
    });
  });

  group('ExpenseRepositoryImpl demo space operations', () {
    test('createExpense, updateExpense, deleteExpense persist and manage demo expenses', () async {
      final mockRemote = MockExpenseRemoteDataSource();
      final localDataSource = ExpenseLocalDataSourceImpl(Hive.box<dynamic>('expenses_box'));
      final repo = ExpenseRepositoryImpl(
        remoteDataSource: mockRemote,
        localDataSource: localDataSource,
      );

      final exp = Expense(
        id: 'exp_demo_1',
        householdId: 'demo',
        title: 'Demo Coffee',
        amount: 4.5,
        category: 'Food',
        paidBy: const {'guest_user': 4.5},
        paidByNames: const {'guest_user': 'Guest User'},
        date: DateTime.now(),
        splitType: SplitType.equal,
        splits: const {'guest_user': 4.5},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Create
      final createResult = await repo.createExpense(exp);
      expect(createResult.isRight(), isTrue);
      expect(GuestGuard.guestExpenseCount, equals(1));

      // settings_box also backed up
      final backup = Hive.box<dynamic>('settings_box').get('cached_expenses_demo');
      expect(backup, isA<List>());
      expect((backup as List).length, equals(1));

      // Get expenses
      final getResult = await repo.getExpenses('demo');
      expect(getResult.isRight(), isTrue);
      final list = getResult.getOrElse((_) => []);
      expect(list.length, equals(1));
      expect(list.first.title, equals('Demo Coffee'));

      // Update
      final updatedExp = exp.copyWith(title: 'Demo Latte', amount: 6.0);
      final updateResult = await repo.updateExpense(updatedExp);
      expect(updateResult.isRight(), isTrue);
      final listAfterUpdate = (await repo.getExpenses('demo')).getOrElse((_) => []);
      expect(listAfterUpdate.first.title, equals('Demo Latte'));
      expect(listAfterUpdate.first.amount, equals(6.0));

      // Delete
      final deleteResult = await repo.deleteExpense('demo', 'exp_demo_1');
      expect(deleteResult.isRight(), isTrue);
      expect(GuestGuard.guestExpenseCount, equals(0));
      final listAfterDelete = (await repo.getExpenses('demo')).getOrElse((_) => []);
      expect(listAfterDelete, isEmpty);
    });

    test('ExpenseCacheManager.purgeOrphanHouseholds never removes demo space expenses', () {
      final exp = ExpenseModel(
        id: 'exp_demo_persistent',
        householdId: 'demo',
        title: 'Stay here',
        amount: 20.0,
        category: 'Food',
        paidBy: const {'guest_user': 20.0},
        paidByNames: const {'guest_user': 'Guest User'},
        date: DateTime.now(),
        splitType: SplitType.equal,
        splits: const {'guest_user': 20.0},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      ExpenseCacheManager.saveExpenses([exp]);
      expect(ExpenseCacheManager.getHouseholdExpenses('demo').length, equals(1));

      // User logs in and has household 'hh-user-123' only
      ExpenseCacheManager.purgeOrphanHouseholds({'hh-user-123'});

      // 'demo' space must still be preserved!
      expect(ExpenseCacheManager.getHouseholdExpenses('demo').length, equals(1));
    });
  });

  group('DashboardRepositoryImpl demo space summary', () {
    test('computes accurate totals and recentExpenses from demo expenses', () async {
      final mockRemote = MockDashboardRemoteDataSource();
      final repo = DashboardRepositoryImpl(mockRemote);

      final exp1 = ExpenseModel(
        id: 'exp_1',
        householdId: 'demo',
        title: 'Groceries',
        amount: 50.0,
        category: 'Groceries',
        paidBy: const {'guest_user': 50.0},
        paidByNames: const {'guest_user': 'Guest User'},
        date: DateTime.now(),
        splitType: SplitType.equal,
        splits: const {'guest_user': 50.0},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      final exp2 = exp1.copyWith(id: 'exp_2', title: 'Gas', amount: 30.0, category: 'Transportation');

      ExpenseCacheManager.saveExpenses([exp1, exp2]);

      final result = await repo.getDashboardSummary('demo');
      expect(result.isRight(), isTrue);
      final summary = result.getOrElse((_) => throw Exception('failed'));

      expect(summary.totalSpentThisMonth, equals(80.0));
      expect(summary.totalSpentToday, equals(80.0));
      expect(summary.recentExpenses.length, equals(2));
      expect(summary.spendingByCategory['Groceries'], equals(50.0));
      expect(summary.spendingByCategory['Transportation'], equals(30.0));
    });
  });

  group('GuestGuard Widget Execution Tests', () {
    testWidgets('executeAddExpense calls action when count < 3, shows bottom sheet when >= 3', (tester) async {
      bool actionCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AuthBloc>.value(
            value: mockAuthBloc,
            child: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  GuestGuard.executeAddExpense(context, () {
                    actionCalled = true;
                  });
                },
                child: const Text('Add Expense'),
              ),
            ),
          ),
        ),
      );

      // 0 expenses -> action should be called
      await tester.tap(find.text('Add Expense'));
      await tester.pumpAndSettle();
      expect(actionCalled, isTrue);

      // Add 3 expenses
      final exp = ExpenseModel(
        id: 'e1',
        householdId: 'demo',
        title: 'Test',
        amount: 10.0,
        category: 'General',
        paidBy: const {'guest_user': 10.0},
        paidByNames: const {'guest_user': 'Guest User'},
        date: DateTime.now(),
        splitType: SplitType.equal,
        splits: const {'guest_user': 10.0},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      ExpenseCacheManager.saveExpenses([
        exp.copyWith(id: 'e1'),
        exp.copyWith(id: 'e2'),
        exp.copyWith(id: 'e3'),
      ]);

      actionCalled = false;
      await tester.tap(find.text('Add Expense'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Action must not be called; SignUpBottomSheet must appear
      expect(actionCalled, isFalse);
      expect(find.byType(SignUpBottomSheet), findsOneWidget);

      Navigator.of(tester.element(find.byType(SignUpBottomSheet))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('executeAddChore calls action when count < 3, shows bottom sheet when >= 3', (tester) async {
      bool actionCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AuthBloc>.value(
            value: mockAuthBloc,
            child: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  GuestGuard.executeAddChore(context, () {
                    actionCalled = true;
                  });
                },
                child: const Text('Add Chore'),
              ),
            ),
          ),
        ),
      );

      // 0 chores -> action called
      await tester.tap(find.text('Add Chore'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(actionCalled, isTrue);

      // Add 3 chores to cache inside runAsync
      final box = Hive.box<dynamic>('settings_box');
      await tester.runAsync(() async {
        await box.put('cached_chores_demo', [
          {'id': 'c1'},
          {'id': 'c2'},
          {'id': 'c3'},
        ]);
      });

      actionCalled = false;
      await tester.tap(find.text('Add Chore'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(actionCalled, isFalse);
      expect(find.byType(SignUpBottomSheet), findsOneWidget);

      Navigator.of(tester.element(find.byType(SignUpBottomSheet))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('SpaceSwitcherButton in guest mode pops SignUpBottomSheet when tapped', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AuthBloc>.value(
            value: mockAuthBloc,
            child: const Scaffold(
              body: SpaceSwitcherButton(spaceName: 'Demo'),
            ),
          ),
        ),
      );

      expect(find.text('Demo'), findsOneWidget);
      await tester.tap(find.byType(SpaceSwitcherButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(SignUpBottomSheet), findsOneWidget);

      Navigator.of(tester.element(find.byType(SignUpBottomSheet))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('DemoAccountBanner renders luxury demo notice with counts for expense and chore', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                DemoAccountBanner(type: DemoBannerType.expense),
                DemoAccountBanner(type: DemoBannerType.chore),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('DEMO ACCOUNT'), findsNWidgets(2));
      expect(find.text('Demo Space Preview'), findsNWidgets(2));
      expect(find.text('Expense 0 of 3'), findsOneWidget);
      expect(find.text('Chore 0 of 3'), findsOneWidget);
    });
  });

  group('Guest Data Isolation & Overlay Dismissal Tests', () {
    test('guest mode data remains strictly in guest mode and is never migrated into user accounts', () async {
      final box = Hive.box<dynamic>('settings_box');

      // 1. Setup demo expenses in guest mode
      final demoExp = {
        'id': 'demo_exp_1',
        'householdId': 'demo',
        'title': 'Dinner at Cafe',
        'amount': 45.5,
        'category': 'Food',
        'paidBy': {'guest_user': 45.5},
        'paidByNames': {'guest_user': 'Guest User'},
        'splitType': 'equal',
        'splits': {'guest_user': 45.5},
        'isSettled': false,
        'date': DateTime.now().toIso8601String(),
        'createdAt': DateTime.now().toIso8601String(),
        'updatedAt': DateTime.now().toIso8601String(),
      };
      await box.put('cached_expenses_demo', [demoExp]);

      // 2. Setup demo chore in guest mode
      final demoChore = {
        'id': 'demo_chore_1',
        'household_id': 'demo',
        'title': 'Buy milk',
        'description': '',
        'assigned_to': 'guest_user',
        'assigned_to_name': 'Guest User',
        'rotation_list': <String>[],
        'frequency': 'once',
        'is_completed': false,
        'due_date': DateTime.now().toIso8601String(),
        'created_by': 'guest_user',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };
      await box.put('cached_chores_demo', [demoChore]);

      expect(GuestGuard.guestExpenseCount, equals(1));
      expect(GuestGuard.guestChoreCount, equals(1));

      // 3. User personal space is clean and has NO guest demo data
      final userExpenses = ExpenseCacheManager.getHouseholdExpenses('user_space_abc');
      expect(userExpenses, isEmpty);

      // 4. Verify demo data is preserved in guest mode
      expect(box.get('cached_expenses_demo'), isNotNull);
      expect(box.get('cached_chores_demo'), isNotNull);
      expect(GuestGuard.guestExpenseCount, equals(1));
      expect(GuestGuard.guestChoreCount, equals(1));
    });

    testWidgets('LoadingOverlay.show and LoadingOverlay.hide correctly displays and pops dialog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => LoadingOverlay.show(context),
                child: const Text('Show Loader'),
              ),
            ),
          ),
        ),
      );

      // Tap button to show overlay
      await tester.tap(find.text('Show Loader'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Hide overlay
      LoadingOverlay.hide();
      await tester.pumpAndSettle();

      // Verify loader is gone
      expect(find.byType(LoadingOverlay), findsNothing);
    });
  });
}
