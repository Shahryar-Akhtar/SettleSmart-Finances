import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/chat/data/models/space_message_model.dart';

void main() {
  group('SpaceMessageModel Tests', () {
    test('parses from JSON with joined sender profile correctly', () {
      final json = {
        'id': 'msg-123',
        'household_id': 'space-456',
        'sender_id': 'user-789',
        'content': 'Hey everyone, let\'s split the dinner bill!',
        'created_at': '2026-10-21T01:30:00Z',
        'sender': {
          'id': 'user-789',
          'display_name': 'Sarah Connor',
          'photo_url': 'https://example.com/avatar.jpg',
        },
      };

      final model = SpaceMessageModel.fromJson(json);

      expect(model.id, equals('msg-123'));
      expect(model.householdId, equals('space-456'));
      expect(model.senderId, equals('user-789'));
      expect(model.content, equals('Hey everyone, let\'s split the dinner bill!'));
      expect(model.senderName, equals('Sarah Connor'));
      expect(model.senderPhotoUrl, equals('https://example.com/avatar.jpg'));
      expect(model.isPending, isFalse);
    });

    test('falls back gracefully to default Member when sender profile is missing', () {
      final json = {
        'id': 'msg-124',
        'household_id': 'space-456',
        'sender_id': 'user-999',
        'content': 'Hello world',
        'created_at': '2026-10-21T01:35:00Z',
      };

      final model = SpaceMessageModel.fromJson(json);

      expect(model.senderName, equals('Member'));
      expect(model.senderPhotoUrl, isNull);
    });

    test('toJson generates expected payload for database insertion', () {
      final model = SpaceMessageModel(
        id: 'msg-125',
        householdId: 'space-456',
        senderId: 'user-789',
        content: 'Bought milk and eggs',
        createdAt: DateTime.now(),
      );

      final json = model.toJson();

      expect(json['household_id'], equals('space-456'));
      expect(json['sender_id'], equals('user-789'));
      expect(json['content'], equals('Bought milk and eggs'));
    });

    test('returns SpaceMessageStatus.pending (clock) when message id starts with local_', () {
      final model = SpaceMessageModel(
        id: 'local_1729528000000',
        householdId: 'space-1',
        senderId: 'user-me',
        content: 'Hi',
        createdAt: DateTime.now(),
      );

      expect(model.isPending, isTrue);

      final status = model.getStatus(
        currentUserId: 'user-me',
        spaceMemberIds: ['user-me', 'user-friend'],
        onlineUserIds: {'user-me', 'user-friend'},
      );

      expect(status, equals(SpaceMessageStatus.pending));
    });

    test('returns SpaceMessageStatus.sent (single tick) when on server but other member is offline', () {
      final model = SpaceMessageModel(
        id: 'real-server-uuid-1',
        householdId: 'space-1',
        senderId: 'user-me',
        content: 'Hi',
        createdAt: DateTime.now(),
      );

      expect(model.isPending, isFalse);

      final status = model.getStatus(
        currentUserId: 'user-me',
        spaceMemberIds: ['user-me', 'user-friend'],
        onlineUserIds: {'user-me'}, // user-friend is NOT online
      );

      expect(status, equals(SpaceMessageStatus.sent));
    });

    test('returns SpaceMessageStatus.delivered (double grey tick) when other member is connected', () {
      final model = SpaceMessageModel(
        id: 'real-server-uuid-2',
        householdId: 'space-1',
        senderId: 'user-me',
        content: 'Hi',
        createdAt: DateTime.now(),
      );

      final status = model.getStatus(
        currentUserId: 'user-me',
        spaceMemberIds: ['user-me', 'user-friend'],
        onlineUserIds: {'user-me', 'user-friend'}, // friend is connected
        otherMembersLatestReadAt: null,
      );

      expect(status, equals(SpaceMessageStatus.delivered));
    });

    test('returns SpaceMessageStatus.seen (double blue tick) when other member has read the message', () {
      final sentTime = DateTime.parse('2026-10-21T12:00:00Z');
      final model = SpaceMessageModel(
        id: 'real-server-uuid-3',
        householdId: 'space-1',
        senderId: 'user-me',
        content: 'Hi',
        createdAt: sentTime,
        readBy: ['user-friend'],
      );

      final status = model.getStatus(
        currentUserId: 'user-me',
        spaceMemberIds: ['user-me', 'user-friend'],
        onlineUserIds: {'user-me'},
        otherMembersLatestReadAt: DateTime.parse('2026-10-21T12:05:00Z'),
      );

      expect(status, equals(SpaceMessageStatus.seen));
    });

    test('returns SpaceMessageStatus.seen in personal space once sent to server', () {
      final model = SpaceMessageModel(
        id: 'real-server-uuid-4',
        householdId: 'personal-space',
        senderId: 'user-me',
        content: 'Grocery note',
        createdAt: DateTime.now(),
      );

      final status = model.getStatus(
        currentUserId: 'user-me',
        spaceMemberIds: ['user-me'],
        onlineUserIds: {'user-me'},
      );

      expect(status, equals(SpaceMessageStatus.seen));
    });

    test('parses broadcast payload nested inside payload key correctly', () {
      final broadcastPayload = {
        'event': 'new_message',
        'type': 'broadcast',
        'payload': {
          'id': 'msg-999',
          'household_id': 'space-abc',
          'sender_id': 'user-sender',
          'content': 'Hi from Shahryar',
          'created_at': '2026-10-22T14:30:00Z',
          'sender_name': 'Shahryar',
          'sender_photo_url': 'https://example.com/shahryar.jpg',
        },
      };

      final model = SpaceMessageModel.fromJson(broadcastPayload);

      expect(model.id, equals('msg-999'));
      expect(model.householdId, equals('space-abc'));
      expect(model.senderId, equals('user-sender'));
      expect(model.content, equals('Hi from Shahryar'));
      expect(model.senderName, equals('Shahryar'));
      expect(model.senderPhotoUrl, equals('https://example.com/shahryar.jpg'));
    });
  });
}
