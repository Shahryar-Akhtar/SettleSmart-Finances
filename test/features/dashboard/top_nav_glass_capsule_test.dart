import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/dashboard/presentation/widgets/top_nav_glass_capsule.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';

void main() {
  testWidgets('TopNavGlassCapsule renders all 4 functionalities correctly', (tester) async {
    bool profileTapped = false;
    bool spaceTapped = false;
    bool notifTapped = false;
    bool settingsTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: TopNavGlassCapsule(
                userPhotoUrl: null,
                userName: 'Sarah',
                spaceName: 'Completion',
                isPersonalSpace: false,
                choreCountFuture: Future.value(6),
                onProfileTapped: () => profileTapped = true,
                onSpaceTapped: () => spaceTapped = true,
                onNotificationTapped: () => notifTapped = true,
                onSettingsTapped: () => settingsTapped = true,
              ),
            ),
          ),
        ),
      ),
    );

    // Initial pump
    await tester.pump();

    // 1. Check Profile Avatar
    expect(find.byKey(TourRegistry.profileAvatarKey), findsOneWidget);

    // 2. Check Space Switcher
    expect(find.text('SPACE'), findsOneWidget);
    expect(find.text('Completion'), findsOneWidget);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

    // 3. Check Notification Bell & Badge
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
    // Allow FutureBuilder to complete for badge
    await tester.pumpAndSettle();
    expect(find.text('6'), findsOneWidget);

    // 4. Check Settings Icon
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);

    // Test taps
    await tester.tap(find.byKey(TourRegistry.profileAvatarKey));
    expect(profileTapped, isTrue);

    await tester.tap(find.text('Completion'));
    expect(spaceTapped, isTrue);

    await tester.tap(find.byIcon(Icons.notifications_outlined));
    expect(notifTapped, isTrue);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    expect(settingsTapped, isTrue);
  });

  testWidgets('TopNavGlassCapsule handles extremely long space names with no overflow', (tester) async {
    const longName = 'Super Extra Extremely Huge Household Name That Exceeds Normal Screen Width 2026';

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320, // very narrow screen
              child: TopNavGlassCapsule(
                userPhotoUrl: null,
                userName: 'Alex',
                spaceName: longName,
                isPersonalSpace: false,
                choreCountFuture: Future.value(0),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify it rendered without throwing any layout or RenderFlex exceptions
    expect(tester.takeException(), isNull);
    expect(find.text(longName), findsOneWidget);
    expect(find.text('SPACE'), findsOneWidget);
  });

  testWidgets('TopNavGlassCapsule shows lock icon for personal space and hides badge when 0', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: TopNavGlassCapsule(
                userPhotoUrl: null,
                userName: 'Liam',
                spaceName: 'Personal',
                isPersonalSpace: true,
                choreCountFuture: Future.value(0),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
    // Badge should not be visible when count is 0
    expect(find.text('0'), findsNothing);
  });

  testWidgets('TopNavGlassCapsule stays pinned and visible when CustomScrollView scrolls down', (tester) async {
    final scrollController = ScrollController();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: PinnedTopNavHeaderDelegate(
                  height: 86.0,
                  child: const TopNavGlassCapsule(
                    userPhotoUrl: null,
                    userName: 'Sarah',
                    spaceName: 'Personal',
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  height: 1500, // tall scrollable dashboard content
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify initially visible
    expect(find.byType(TopNavGlassCapsule), findsOneWidget);
    expect(find.byKey(TourRegistry.profileAvatarKey), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);

    // Scroll down by 600 pixels
    scrollController.jumpTo(600);
    await tester.pumpAndSettle();

    // Verify top bar is STILL visible and pinned even after scrolling down!
    expect(find.byType(TopNavGlassCapsule), findsOneWidget);
    expect(find.byKey(TourRegistry.profileAvatarKey), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
  });
}
