import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/chore/domain/entities/chore.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Chore Permissions Logic Verification', () {
    const adminUid = 'admin_123';
    const creatorUid = 'creator_456';
    const memberUid = 'member_789';
    const otherUid = 'other_999';

    final space = Household(
      id: 'space_1',
      name: 'Family Space',
      inviteCode: 'HQ-1234',
      memberIds: const [adminUid, creatorUid, memberUid, otherUid],
      roles: const {
        adminUid: 'admin',
        creatorUid: 'member',
        memberUid: 'member',
        otherUid: 'member',
      },
      createdBy: creatorUid, // Creator of space
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final List<HouseholdMember> members = [
      const HouseholdMember(uid: adminUid, displayName: 'Admin User', email: 'admin@test.com', role: 'admin'),
      const HouseholdMember(uid: creatorUid, displayName: 'Space Creator', email: 'creator@test.com', role: 'member'),
      const HouseholdMember(uid: memberUid, displayName: 'Space Member', email: 'member@test.com', role: 'member'),
      const HouseholdMember(uid: otherUid, displayName: 'Other Member', email: 'other@test.com', role: 'member'),
    ];

    bool checkIsSpaceAdmin(String userId, Household h, List<HouseholdMember> mems) {
      final userRole = (h.roles[userId] ?? '').toLowerCase();
      return userRole == 'admin' ||
          (h.createdBy.isNotEmpty && h.createdBy == userId) ||
          h.isPersonal ||
          mems.any((m) => m.uid == userId && m.isAdmin);
    }

    bool canEditChore({
      required Chore chore,
      required String userId,
      required bool isSpaceAdmin,
    }) {
      final isCreator = chore.createdBy.isNotEmpty && chore.createdBy == userId;
      return isSpaceAdmin || isCreator;
    }

    bool canToggleChore({
      required Chore chore,
      required String userId,
      required bool isSpaceAdmin,
    }) {
      final isCreator = chore.createdBy.isNotEmpty && chore.createdBy == userId;
      final assigned = chore.assignedTo.trim().toLowerCase();
      final isAssigned = (userId.isNotEmpty && assigned == userId.toLowerCase()) ||
          (userId.isNotEmpty && chore.rotationList.map((e) => e.toLowerCase()).contains(userId.toLowerCase()));
      final isEveryone = assigned.isEmpty ||
          assigned == 'everyone' ||
          assigned == 'anyone' ||
          (chore.assignedToName?.trim().toLowerCase() == 'anyone') ||
          (chore.assignedToName?.trim().toLowerCase() == 'all members');
      return isSpaceAdmin || isCreator || isAssigned || isEveryone;
    }

    test('Space admin (via role) has full edit and complete permissions', () {
      final isAdmin = checkIsSpaceAdmin(adminUid, space, members);
      expect(isAdmin, isTrue);

      final chore = Chore(
        id: 'c1',
        householdId: 'space_1',
        title: 'water plants',
        assignedTo: memberUid,
        assignedToName: 'Space Member',
        rotationList: const [memberUid],
        frequency: ChoreFrequency.daily,
        isCompleted: false,
        dueDate: DateTime.now(),
        createdBy: otherUid,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(canEditChore(chore: chore, userId: adminUid, isSpaceAdmin: isAdmin), isTrue);
      expect(canToggleChore(chore: chore, userId: adminUid, isSpaceAdmin: isAdmin), isTrue);
    });

    test('Space creator (createdBy == userId) has admin privileges even if role map is empty', () {
      final emptyRolesSpace = space.copyWith(roles: const {});
      final isAdmin = checkIsSpaceAdmin(creatorUid, emptyRolesSpace, members);
      expect(isAdmin, isTrue);

      final chore = Chore(
        id: 'c2',
        householdId: 'space_1',
        title: 'take out trash',
        assignedTo: memberUid,
        assignedToName: 'Space Member',
        rotationList: const [memberUid],
        frequency: ChoreFrequency.daily,
        isCompleted: false,
        dueDate: DateTime.now(),
        createdBy: otherUid,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(canEditChore(chore: chore, userId: creatorUid, isSpaceAdmin: isAdmin), isTrue);
      expect(canToggleChore(chore: chore, userId: creatorUid, isSpaceAdmin: isAdmin), isTrue);
    });

    test('Anyone chore can be toggled by regular members', () {
      final isMemberAdmin = checkIsSpaceAdmin(memberUid, space, members);
      expect(isMemberAdmin, isFalse);

      final anyoneChore = Chore(
        id: 'c3',
        householdId: 'space_1',
        title: 'take out trash',
        assignedTo: 'anyone',
        assignedToName: 'Anyone',
        rotationList: const [],
        frequency: ChoreFrequency.daily,
        isCompleted: false,
        dueDate: DateTime.now(),
        createdBy: adminUid,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(canToggleChore(chore: anyoneChore, userId: memberUid, isSpaceAdmin: isMemberAdmin), isTrue);
    });

    test('Private chore assigned to specific member cannot be toggled by non-assigned non-admin', () {
      final isOtherAdmin = checkIsSpaceAdmin(otherUid, space, members);
      expect(isOtherAdmin, isFalse);

      final privateChore = Chore(
        id: 'c4',
        householdId: 'space_1',
        title: 'water plants',
        assignedTo: memberUid,
        assignedToName: 'Space Member',
        rotationList: const [memberUid],
        frequency: ChoreFrequency.daily,
        isCompleted: false,
        dueDate: DateTime.now(),
        createdBy: adminUid,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(canEditChore(chore: privateChore, userId: otherUid, isSpaceAdmin: isOtherAdmin), isFalse);
      expect(canToggleChore(chore: privateChore, userId: otherUid, isSpaceAdmin: isOtherAdmin), isFalse);
    });
  });
}
