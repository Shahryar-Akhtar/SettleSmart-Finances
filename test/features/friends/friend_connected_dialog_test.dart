import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/friends/presentation/widgets/friend_connected_dialog.dart';

void main() {
  testWidgets('FriendConnectedDialog renders correctly with friend name and can dismiss',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () {
                  FriendConnectedDialog.show(context, friendName: 'Shahryar');
                },
                child: const Text('Show Dialog'),
              );
            },
          ),
        ),
      ),
    );

    // Tap to open dialog
    await tester.tap(find.text('Show Dialog'));
    await tester.pumpAndSettle();

    // Verify dialog contents
    expect(find.text('Friend Added!'), findsOneWidget);
    expect(find.text('FRIEND CONNECTED'), findsOneWidget);
    expect(find.text('Shahryar'), findsOneWidget);
    expect(find.text('Connected & ready to split'), findsOneWidget);
    expect(find.textContaining('You and Shahryar can now track shared expenses'), findsOneWidget);
    expect(find.text('Awesome, Let\'s Settle!'), findsOneWidget);

    // Tap CTA to dismiss
    await tester.tap(find.text('Awesome, Let\'s Settle!'));
    await tester.pumpAndSettle();

    // Verify dialog dismissed
    expect(find.text('Friend Added!'), findsNothing);
  });
}
