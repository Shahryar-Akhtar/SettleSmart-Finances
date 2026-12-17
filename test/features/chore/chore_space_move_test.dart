import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/features/chore/data/models/chore_model.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:homehq/features/chore/presentation/bloc/chore_list_bloc.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Chore Space Move Cache and Type Safety Tests', () {
    test('handleChoreSpaceMoved does not throw subtype error and moves chore between caches', () async {
      final chore = Chore(
        id: 'chore_123',
        householdId: 'space_personal',
        title: 'Broom the floor',
        description: 'Clean the living room',
        assignedTo: 'user_1',
        assignedToName: 'You',
        rotationList: const ['user_1'],
        frequency: ChoreFrequency.daily,
        isCompleted: false,
        dueDate: DateTime.now(),
        createdBy: 'user_1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      ChoreSpaceMovedEvent? receivedEvent;
      final sub = AppEventBus.on<ChoreSpaceMovedEvent>().listen((event) {
        receivedEvent = event;
      });

      // Calling handleChoreSpaceMoved with a base Chore instance
      expect(
        () => ChoreListBloc.handleChoreSpaceMoved('space_personal', 'space_test', chore),
        returnsNormally,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(receivedEvent, isNotNull);
      expect(receivedEvent!.oldHouseholdId, 'space_personal');
      expect(receivedEvent!.newHouseholdId, 'space_test');
      expect(receivedEvent!.choreId, 'chore_123');

      await sub.cancel();
    });

    test('handleChoreSpaceMoved also works when given ChoreModel', () async {
      final choreModel = ChoreModel(
        id: 'chore_456',
        householdId: 'space_personal',
        title: 'Take out trash',
        assignedTo: 'user_1',
        rotationList: const ['user_1'],
        frequency: ChoreFrequency.weekly,
        isCompleted: false,
        dueDate: DateTime.now(),
        createdBy: 'user_1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(
        () => ChoreListBloc.handleChoreSpaceMoved('space_personal', 'space_test', choreModel),
        returnsNormally,
      );
    });
  });
}
