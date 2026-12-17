import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/chat/data/models/space_message_model.dart';
import 'package:homehq/features/chat/services/space_chat_service.dart';

void main() {
  group('SpaceChatService Tests', () {
    test('watchSpaceMessages emits stream with initial cached data', () async {
      final service = SpaceChatService(null);
      final stream = service.watchSpaceMessages('space-test-1');
      expect(stream, isNotNull);
    });

    test('sendSpaceMessage optimistically adds message to stream controller', () async {
      final service = SpaceChatService(null);
      final stream = service.watchSpaceMessages('space-test-2');

      final emitted = <List<SpaceMessageModel>>[];
      final sub = stream.listen((list) => emitted.add(list));

      await service.sendSpaceMessage(
        householdId: 'space-test-2',
        content: 'Optimistic message',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();

      expect(emitted.isNotEmpty, isTrue);
      final lastEmitted = emitted.last;
      expect(lastEmitted.any((m) => m.content == 'Optimistic message'), isTrue);
      expect(lastEmitted.firstWhere((m) => m.content == 'Optimistic message').isPending, isTrue);
    });

    test('deleteSpaceMessage removes message from stream controller immediately', () async {
      final service = SpaceChatService(null);
      final stream = service.watchSpaceMessages('space-test-3');

      final emitted = <List<SpaceMessageModel>>[];
      final sub = stream.listen((list) => emitted.add(list));

      await service.sendSpaceMessage(
        householdId: 'space-test-3',
        content: 'Message to be deleted',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emitted.last.any((m) => m.content == 'Message to be deleted'), isTrue);

      final msgId = emitted.last.firstWhere((m) => m.content == 'Message to be deleted').id;

      await service.deleteSpaceMessage(
        householdId: 'space-test-3',
        messageId: msgId,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();

      expect(emitted.last.any((m) => m.id == msgId), isFalse);
    });

    test('deduplicateSpaceMessages merges duplicates and upgrades pending messages', () {
      final now = DateTime.now();
      final localMsg1 = SpaceMessageModel(
        id: 'local_1001',
        householdId: 'space_1',
        senderId: 'user_liam',
        content: 'Hello',
        createdAt: now,
      );
      final serverMsg1 = SpaceMessageModel(
        id: 'msg_uuid_1001',
        householdId: 'space_1',
        senderId: 'user_liam',
        content: 'Hello',
        createdAt: now.add(const Duration(milliseconds: 300)),
      );
      final serverMsgDuplicate = SpaceMessageModel(
        id: 'msg_uuid_1002',
        householdId: 'space_1',
        senderId: 'user_liam',
        content: 'Hello',
        createdAt: now.add(const Duration(milliseconds: 800)),
      );
      final distinctMsg = SpaceMessageModel(
        id: 'msg_uuid_2001',
        householdId: 'space_1',
        senderId: 'user_muneeb',
        content: 'Hi Liam',
        createdAt: now.add(const Duration(seconds: 1)),
      );

      final input = [localMsg1, serverMsg1, serverMsgDuplicate, distinctMsg];
      final deduped = SpaceChatService.deduplicateSpaceMessages(input);

      expect(deduped.length, equals(2));
      expect(deduped.first.id, equals('msg_uuid_1001'));
      expect(deduped.first.isPending, isFalse);
      expect(deduped.last.content, equals('Hi Liam'));
    });
  });
}
