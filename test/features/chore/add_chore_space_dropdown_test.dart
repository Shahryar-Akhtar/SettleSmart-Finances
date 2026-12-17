import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/features/chore/presentation/bloc/chore_form_bloc.dart';
import 'package:homehq/features/chore/presentation/pages/add_chore_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';

class MockHouseholdBloc extends Mock implements HouseholdBloc {}
class MockChoreFormBloc extends Mock implements ChoreFormBloc {}

void main() {
  late MockHouseholdBloc mockHouseholdBloc;
  late MockChoreFormBloc mockChoreFormBloc;

  setUp(() {
    mockHouseholdBloc = MockHouseholdBloc();
    mockChoreFormBloc = MockChoreFormBloc();

    when(() => mockHouseholdBloc.state).thenReturn(HouseholdInitial());
    when(() => mockHouseholdBloc.stream).thenAnswer((_) => const Stream.empty());
    when(() => mockChoreFormBloc.state).thenReturn(ChoreFormInitial());
    when(() => mockChoreFormBloc.stream).thenAnswer((_) => const Stream.empty());
    when(() => mockChoreFormBloc.close()).thenAnswer((_) async {});

    if (!sl.isRegistered<ChoreFormBloc>()) {
      sl.registerFactory<ChoreFormBloc>(() => mockChoreFormBloc);
    }
  });

  tearDown(() {
    if (sl.isRegistered<ChoreFormBloc>()) {
      sl.unregister<ChoreFormBloc>();
    }
  });

  testWidgets('AddChorePage renders luxury Space popup dropdown when multiple spaces exist', (tester) async {
    final households = [
      Household(
        id: 'space-personal',
        name: 'Personal',
        inviteCode: 'PERS01',
        memberIds: const ['u-1'],
        roles: const {'u-1': 'admin'},
        createdBy: 'u-1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      Household(
        id: 'space-shared',
        name: 'Family Apartment',
        inviteCode: 'FAM001',
        memberIds: const ['u-1', 'u-2'],
        roles: const {'u-1': 'admin', 'u-2': 'member'},
        createdBy: 'u-1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    ];

    when(() => mockHouseholdBloc.state).thenReturn(
      HouseholdsLoaded(
        households: households,
        activeHouseholdId: 'space-shared',
        members: const [],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<HouseholdBloc>.value(
          value: mockHouseholdBloc,
          child: const Scaffold(
            body: AddChorePage(
              activeHouseholdId: 'space-shared',
              currentUserId: 'u-1',
              householdMembers: [],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Space luxury dropdown InputDecorator displays current household name
    expect(find.text('Family Apartment'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);

    // Tap to open popup menu
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();

    // Verify popup menu items are rendered with options
    expect(find.text('Personal'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    // Select Personal space
    await tester.tap(find.text('Personal').last);
    await tester.pumpAndSettle();

    // Verify Personal is now selected
    expect(find.text('Personal'), findsOneWidget);
  });
}
