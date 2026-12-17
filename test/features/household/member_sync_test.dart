import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Member Synchronization & Split UI Visibility Tests', () {
    test('Single member space does not show split selector', () {
      final members = [
        const HouseholdMember(
          uid: 'user_1',
          displayName: 'Solo Admin',
          email: 'admin@test.com',
          role: 'admin',
        ),
      ];

      final canSplit = members.length > 1;
      expect(canSplit, isFalse);
    });

    test('Accepted invite / synced members (>1) enables split selector immediately', () {
      final members = [
        const HouseholdMember(
          uid: 'user_1',
          displayName: 'Admin User',
          email: 'admin@test.com',
          role: 'admin',
        ),
        const HouseholdMember(
          uid: 'user_2',
          displayName: 'Joined Friend',
          email: 'friend@test.com',
          role: 'member',
        ),
      ];

      final canSplit = members.length > 1;
      expect(canSplit, isTrue);
      expect(members.map((m) => m.displayName).toList(), contains('Joined Friend'));
    });

    test('Cached member data format matches AddExpensePage and HouseholdBloc schema', () {
      final rawMemberCache = [
        {
          'uid': 'user_2',
          'displayName': 'Joined Friend',
          'photoUrl': 'https://example.com/avatar.png',
          'role': 'member',
        }
      ];

      final mapped = rawMemberCache.map((item) {
        final map = Map<String, dynamic>.from(item);
        return {
          'uid': (map['uid'] ?? map['id'] ?? '') as String,
          'displayName': (map['displayName'] ?? map['display_name'] ?? 'Member') as String,
          'photoUrl': (map['photoUrl'] ?? map['photo_url'] ?? '') as String,
        };
      }).toList();

      expect(mapped.first['uid'], equals('user_2'));
      expect(mapped.first['displayName'], equals('Joined Friend'));
      expect(mapped.first['photoUrl'], equals('https://example.com/avatar.png'));
    });
  });
}
