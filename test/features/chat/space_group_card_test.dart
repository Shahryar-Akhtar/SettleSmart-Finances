import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/chat/data/models/space_message_model.dart';
import 'package:homehq/features/chat/presentation/widgets/space_group_card.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('SpaceGroupCard Widget Tests', () {
    testWidgets('renders active shared space with Active badge and member count', (tester) async {
      final household = Household(
        id: 'space-1',
        name: 'The Penthouse',
        inviteCode: 'ABC123',
        memberIds: const ['u1', 'u2', 'u3'],
        roles: const {'u1': 'admin', 'u2': 'member', 'u3': 'member'},
        createdBy: 'u1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final members = [
        const HouseholdMember(uid: 'u1', displayName: 'Alice', email: 'alice@test.com', role: 'admin'),
        const HouseholdMember(uid: 'u2', displayName: 'Bob', email: 'bob@test.com', role: 'member'),
        const HouseholdMember(uid: 'u3', displayName: 'Charlie', email: 'charlie@test.com', role: 'member'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpaceGroupCard(
              household: household,
              isActive: true,
              members: members,
            ),
          ),
        ),
      );

      // Verify Space Name & Active badge
      expect(find.text('The Penthouse'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(Icons.groups_rounded), findsOneWidget);
    });

    testWidgets('renders NEW unread badge when another member sends a message', (tester) async {
      final household = Household(
        id: 'space-1',
        name: 'The Penthouse',
        inviteCode: 'ABC123',
        memberIds: const ['u1', 'u2'],
        roles: const {'u1': 'admin', 'u2': 'member'},
        createdBy: 'u1',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        updatedAt: DateTime.now(),
      );

      final unreadMessage = SpaceMessageModel(
        id: 'msg-1',
        householdId: 'space-1',
        senderId: 'u2',
        senderName: 'Bob',
        content: 'Hey everyone, check this out!',
        createdAt: DateTime.now(),
        readBy: const ['u2'],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpaceGroupCard(
              household: household,
              isActive: true,
              currentUserId: 'u1',
              lastMessageStream: Stream.value(unreadMessage),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The Penthouse'), findsOneWidget);
      expect(find.text('Bob: Hey everyone, check this out!'), findsOneWidget);
      expect(find.text('NEW'), findsOneWidget);
    });

    testWidgets('renders personal space with Private chip and private notes preview', (tester) async {
      final personalHousehold = Household(
        id: 'space-personal',
        name: 'Personal',
        inviteCode: 'PERS01',
        memberIds: const ['u1'],
        roles: const {'u1': 'admin'},
        createdBy: 'u1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpaceGroupCard(
              household: personalHousehold,
              isActive: false,
              members: const [
                HouseholdMember(uid: 'u1', displayName: 'Myself', email: 'me@test.com', role: 'admin'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
      expect(find.text('Private notes, links & reminders'), findsOneWidget);
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
      expect(find.text('Active'), findsNothing);
    });
  });
}
