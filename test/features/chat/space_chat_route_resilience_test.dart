import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/household/data/models/household_member_model.dart';
import 'package:homehq/features/household/data/models/household_model.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

void main() {
  group('Space Chat Route & Model Resilience Tests', () {
    test('HouseholdModel deserializes Map<String, dynamic> safely', () {
      final map = <String, dynamic>{
        'id': 'space-123',
        'name': 'Luxury Penthouse',
        'inviteCode': 'LUX123',
        'memberIds': ['u1', 'u2'],
        'roles': {'u1': 'owner', 'u2': 'member'},
        'currency': 'PKR',
        'createdAt': DateTime(2026, 1, 1).toIso8601String(),
        'updatedAt': DateTime(2026, 1, 1).toIso8601String(),
      };

      final household = HouseholdModel.fromJson(map);

      expect(household.id, 'space-123');
      expect(household.name, 'Luxury Penthouse');
      expect(household.currency, 'PKR');
      expect(household.memberIds, ['u1', 'u2']);
      expect(household.roles['u1'], 'owner');
    });

    test('HouseholdMemberModel deserializes Map<String, dynamic> safely', () {
      final memberMap = <String, dynamic>{
        'uid': 'u1',
        'displayName': 'Liam',
        'email': 'liam@example.com',
        'role': 'member',
        'photoUrl': 'https://example.com/photo.png',
      };

      final member = HouseholdMemberModel.fromJson(memberMap);

      expect(member.uid, 'u1');
      expect(member.displayName, 'Liam');
      expect(member.email, 'liam@example.com');
      expect(member.role, 'member');
      expect(member.photoUrl, 'https://example.com/photo.png');
    });

    test('Extra map containing raw Map<String, dynamic> parses household without crashing', () {
      final dynamic rawExtra = <String, dynamic>{
        'household': <String, dynamic>{
          'id': 'space-999',
          'name': 'Family Villa',
          'currency': 'USD',
          'memberIds': ['m1'],
          'roles': {'m1': 'admin'},
          'createdAt': '2026-05-01T12:00:00.000Z',
          'updatedAt': '2026-05-01T12:00:00.000Z',
        },
        'members': <dynamic>[
          <String, dynamic>{
            'uid': 'm1',
            'displayName': 'Sherry',
            'email': 'sherry@example.com',
            'role': 'admin',
          }
        ],
      };

      // Replicating router logic:
      Household? household;
      List<HouseholdMember>? members;

      final dynamic extraObj = rawExtra;
      if (extraObj is Household) {
        household = extraObj;
      } else if (extraObj is Map) {
        final dynamic rawHousehold = extraObj['household'];
        if (rawHousehold is Household) {
          household = rawHousehold;
        } else if (rawHousehold is Map) {
          household = HouseholdModel.fromJson(Map<dynamic, dynamic>.from(rawHousehold));
        }

        final dynamic rawMembers = extraObj['members'];
        if (rawMembers is List) {
          members = rawMembers.map((m) {
            if (m is HouseholdMember) return m;
            if (m is Map) {
              return HouseholdMemberModel.fromJson(Map<String, dynamic>.from(m));
            }
            return null;
          }).whereType<HouseholdMember>().toList();
        }
      }

      expect(household, isNotNull);
      expect(household!.id, 'space-999');
      expect(household.name, 'Family Villa');
      expect(members, isNotNull);
      expect(members!.length, 1);
      expect(members.first.displayName, 'Sherry');
    });

    test('Extra map being the household itself parses cleanly', () {
      final dynamic rawExtra = <String, dynamic>{
        'id': 'space-direct',
        'name': 'Direct Space',
        'currency': 'PKR',
        'createdAt': '2026-06-01T10:00:00.000Z',
        'updatedAt': '2026-06-01T10:00:00.000Z',
      };

      Household? household;
      final dynamic extraObj = rawExtra;
      if (extraObj is Household) {
        household = extraObj;
      } else if (extraObj is Map) {
        final dynamic rawHousehold = extraObj['household'];
        if (rawHousehold is Household) {
          household = rawHousehold;
        } else if (rawHousehold is Map) {
          household = HouseholdModel.fromJson(Map<dynamic, dynamic>.from(rawHousehold));
        } else if (extraObj.containsKey('id') &&
            (extraObj.containsKey('name') || extraObj.containsKey('currency'))) {
          household = HouseholdModel.fromJson(Map<dynamic, dynamic>.from(extraObj));
        }
      }

      expect(household, isNotNull);
      expect(household!.id, 'space-direct');
      expect(household.name, 'Direct Space');
      expect(household.currency, 'PKR');
    });
  });
}
