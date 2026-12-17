import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/features/chat/data/models/space_message_model.dart';
import 'package:homehq/features/chat/presentation/pages/space_chat_page.dart';
import 'package:homehq/features/chat/services/space_chat_service.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';

class MockSpaceChatService extends Mock implements SpaceChatService {}

void main() {
  late MockSpaceChatService mockSpaceChatService;
  late StreamController<List<SpaceMessageModel>> streamController;

  final household = Household(
    id: 'space-1',
    name: 'Loft Space',
    inviteCode: 'LOFT01',
    memberIds: const ['me-uid', 'friend-uid'],
    roles: const {'me-uid': 'admin', 'friend-uid': 'member'},
    createdBy: 'me-uid',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final members = [
    const HouseholdMember(uid: 'me-uid', displayName: 'Me', email: 'me@test.com', role: 'admin'),
    const HouseholdMember(uid: 'friend-uid', displayName: 'Friend', email: 'friend@test.com', role: 'member'),
  ];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() {
    mockSpaceChatService = MockSpaceChatService();
    SpaceChatService.setMockInstance(mockSpaceChatService);
    streamController = StreamController<List<SpaceMessageModel>>.broadcast();

    when(() => mockSpaceChatService.watchSpaceMessages(any()))
        .thenAnswer((_) => streamController.stream);
    when(() => mockSpaceChatService.getCachedSpaceMessages(any()))
        .thenReturn(const []);
    when(() => mockSpaceChatService.markSpaceMessagesAsRead(
          householdId: any(named: 'householdId'),
          userId: any(named: 'userId'),
        )).thenAnswer((_) async {});
    when(() => mockSpaceChatService.getLastReadTimestamp(any(), any()))
        .thenReturn(null);
    when(() => mockSpaceChatService.syncPendingSpaceMessages(any()))
        .thenAnswer((_) async {});
    when(() => mockSpaceChatService.deleteSpaceMessage(
          householdId: any(named: 'householdId'),
          messageId: any(named: 'messageId'),
        )).thenAnswer((_) async {});
  });

  tearDown(() {
    streamController.close();
  });

  testWidgets('renders clock icon for pending local message in offline mode', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SpaceChatPage(
          household: household,
          members: members,
          currentUserId: 'me-uid',
        ),
      ),
    );

    final pendingMsg = SpaceMessageModel(
      id: 'local_1729528000000',
      householdId: 'space-1',
      senderId: 'me-uid',
      content: 'Hi from offline',
      createdAt: DateTime.now(),
      senderName: 'Me',
    );

    streamController.add([pendingMsg]);
    await tester.pumpAndSettle();

    expect(find.text('Hi from offline'), findsOneWidget);
    expect(find.byIcon(Icons.access_time_rounded), findsOneWidget);
  });

  testWidgets('renders single tick when message is on server but other member is not online', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SpaceChatPage(
          household: household,
          members: members,
          currentUserId: 'me-uid',
        ),
      ),
    );

    final sentMsg = SpaceMessageModel(
      id: 'server-uuid-1',
      householdId: 'space-1',
      senderId: 'me-uid',
      content: 'Message on server',
      createdAt: DateTime.now(),
      senderName: 'Me',
    );

    streamController.add([sentMsg]);
    await tester.pumpAndSettle();

    expect(find.text('Message on server'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('renders blue double tick when message has been read by other member', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SpaceChatPage(
          household: household,
          members: members,
          currentUserId: 'me-uid',
        ),
      ),
    );

    final readMsg = SpaceMessageModel(
      id: 'server-uuid-2',
      householdId: 'space-1',
      senderId: 'me-uid',
      content: 'Seen message',
      createdAt: DateTime.now(),
      senderName: 'Me',
      readBy: const ['friend-uid'],
    );

    streamController.add([readMsg]);
    await tester.pumpAndSettle();

    expect(find.text('Seen message'), findsOneWidget);
    final doubleTickFinder = find.byIcon(Icons.done_all_rounded);
    expect(doubleTickFinder, findsOneWidget);

    final iconWidget = tester.widget<Icon>(doubleTickFinder);
    expect(iconWidget.color, equals(const Color(0xFF38BDF8)));
  });

  testWidgets('calls syncPendingSpaceMessages on page initialization', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SpaceChatPage(
          household: household,
          members: members,
          currentUserId: 'me-uid',
        ),
      ),
    );
    await tester.pump();

    verify(() => mockSpaceChatService.syncPendingSpaceMessages('space-1')).called(1);
  });

  testWidgets('long-press on message opens options sheet with Copy and Delete for sender', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SpaceChatPage(
          household: household,
          members: members,
          currentUserId: 'me-uid',
        ),
      ),
    );

    final msg = SpaceMessageModel(
      id: 'server-uuid-3',
      householdId: 'space-1',
      senderId: 'me-uid',
      content: 'Message to delete',
      createdAt: DateTime.now(),
      senderName: 'Me',
    );

    streamController.add([msg]);
    await tester.pumpAndSettle();

    expect(find.text('Message to delete'), findsOneWidget);

    // Long press the message bubble
    await tester.longPress(find.text('Message to delete'));
    await tester.pumpAndSettle();

    // Verify option sheet items
    expect(find.text('Copy Text'), findsOneWidget);
    expect(find.text('Delete Message'), findsOneWidget);

    // Tap Delete Message
    await tester.tap(find.text('Delete Message'));
    await tester.pumpAndSettle();

    // Verify confirmation dialog
    expect(find.text('Delete Message?'), findsOneWidget);
    expect(find.text('Are you sure you want to delete this message? This action cannot be undone.'), findsOneWidget);

    // Tap confirm 'Delete'
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    verify(() => mockSpaceChatService.deleteSpaceMessage(
          householdId: 'space-1',
          messageId: 'server-uuid-3',
        )).called(1);
  });
}
