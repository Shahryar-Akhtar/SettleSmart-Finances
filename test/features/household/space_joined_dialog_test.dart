import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/household/presentation/widgets/space_joined_dialog.dart';

void main() {
  testWidgets('SpaceJoinedDialog renders correctly with space name and can dismiss',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () {
                  SpaceJoinedDialog.show(
                    context,
                    spaceName: 'Sunset Villa',
                    inviteCode: 'HQ-987654',
                  );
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
    expect(find.text('Space Joined!'), findsOneWidget);
    expect(find.text('SPACE JOINED'), findsOneWidget);
    expect(find.text('Sunset Villa'), findsOneWidget);
    expect(find.text('Active Space • Code: HQ-987654'), findsOneWidget);
    expect(
      find.textContaining('You have successfully joined Sunset Villa!'),
      findsOneWidget,
    );
    expect(find.text('Manage Space'), findsOneWidget);

    // Tap CTA to dismiss
    await tester.tap(find.text('Manage Space'));
    await tester.pumpAndSettle();

    // Verify dialog dismissed
    expect(find.text('Space Joined!'), findsNothing);
  });
}
