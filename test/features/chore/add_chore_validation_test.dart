import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/constants/app_constants.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:homehq/features/chore/presentation/bloc/chore_form_bloc.dart';
import 'package:homehq/features/chore/presentation/pages/add_chore_page.dart';
import 'package:homehq/features/chore/presentation/widgets/chore_card.dart';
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

  group('Chore Title Limit & Display Tests', () {
    test('AppConstants defines maxChoreTitleLength and maxChoreDescriptionLength', () {
      expect(AppConstants.maxChoreTitleLength, equals(50));
      expect(AppConstants.maxChoreDescriptionLength, equals(300));
    });

    testWidgets('AddChorePage enforces max 50 characters on Title and shows counter', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<HouseholdBloc>.value(
            value: mockHouseholdBloc,
            child: const Scaffold(
              body: AddChorePage(
                activeHouseholdId: 'h-1',
                currentUserId: 'u-1',
                householdMembers: [],
              ),
            ),
          ),
        ),
      );

      // Verify the title text field and counter are present
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('0/${AppConstants.maxChoreTitleLength}'), findsOneWidget);

      final titleFinder = find.widgetWithText(TextFormField, 'Title');
      expect(titleFinder, findsOneWidget);

      // Attempt to enter 70 characters (longer than 50 limit)
      final longText = 'A' * 70;
      await tester.enterText(titleFinder, longText);
      await tester.pump();

      // Enforced length limiting formatter restricts it to exactly 50
      final textFormField = tester.widget<TextFormField>(titleFinder);
      expect(textFormField.controller?.text.length, equals(AppConstants.maxChoreTitleLength));
      expect(find.text('${AppConstants.maxChoreTitleLength}/${AppConstants.maxChoreTitleLength}'), findsOneWidget);
    });

    testWidgets('ChoreCard renders 50-character title with multi-line wrap and ellipsis without overflow', (tester) async {
      final now = DateTime.now();
      const longTitle = 'Clean refrigerator and wipe down all food containers';
      final testChore = Chore(
        id: 'c-long',
        householdId: 'h-1',
        title: longTitle,
        description: 'Test description',
        frequency: ChoreFrequency.once,
        dueDate: now,
        assignedTo: 'u-1',
        assignedToName: 'Alice',
        createdBy: 'u-1',
        isCompleted: false,
        rotationList: const [],
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320, // narrow screen width
                child: ChoreCard(
                  chore: testChore,
                  onToggle: () {},
                  onTap: () {},
                  onDelete: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text(longTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
