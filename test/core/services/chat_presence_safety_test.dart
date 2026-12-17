import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/core/services/chat_service.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockSupabaseClient mockSupabase;
  late ChatService chatService;

  setUp(() {
    mockSupabase = MockSupabaseClient();
    chatService = ChatService(mockSupabase);
  });

  test('markUserOnlineLocally updates onlineUsers notifier without throwing', () {
    expect(chatService.onlineUsers.value.contains('user-123'), isFalse);

    chatService.markUserOnlineLocally('user-123');
    expect(chatService.onlineUsers.value.contains('user-123'), isTrue);

    // Idempotent calls should not duplicate
    chatService.markUserOnlineLocally('user-123');
    expect(chatService.onlineUsers.value.length, 1);
  });

  testWidgets('markUserOnlineLocally during widget build does not crash or throw build error', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<Set<String>>(
            valueListenable: chatService.onlineUsers,
            builder: (context, onlineUsers, _) {
              // Trigger markUserOnlineLocally during the build phase of a child
              return Column(
                children: [
                  Text('Users: ${onlineUsers.join(', ')}'),
                  Builder(
                    builder: (childContext) {
                      // Attempting to mark online synchronously while building
                      chatService.markUserOnlineLocally('user-in-build');
                      return const SizedBox.shrink();
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    // Pump a frame so the deferred post-frame callback applies safely
    await tester.pump();

    expect(chatService.onlineUsers.value.contains('user-in-build'), isTrue);
    expect(find.text('Users: user-in-build'), findsOneWidget);
  });
}
