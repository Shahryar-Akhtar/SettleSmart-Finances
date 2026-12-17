import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/router/main_shell.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/mascot/core/mascot_button_hug_service.dart';
import 'package:homehq/features/mascot/mascot.dart';
import 'package:homehq/features/mascot/presentation/widgets/empty_chores_mascot.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';
import 'package:homehq/features/profile/presentation/pages/profile_page.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/features/settings/presentation/pages/settings_page.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState>
    implements HouseholdBloc {}

class _MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState>
    implements SettingsBloc {}

class _FakeTickerProvider extends TickerProvider {
  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Box<dynamic> settingsBox;

  setUpAll(() async {
    const MethodChannel globalAudioChannel =
        MethodChannel('xyz.luan/audioplayers.global');
    const MethodChannel audioChannel = MethodChannel('xyz.luan/audioplayers');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(globalAudioChannel, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, (_) async => null);

    tempDir = Directory.systemTemp.createTempSync('mascot_surface_guest_test_');
    Hive.init(tempDir.path);
    settingsBox = await Hive.openBox<dynamic>('settings_box');
  });

  tearDownAll(() async {
    const MethodChannel globalAudioChannel =
        MethodChannel('xyz.luan/audioplayers.global');
    const MethodChannel audioChannel = MethodChannel('xyz.luan/audioplayers');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(globalAudioChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, null);
    try {
      await Hive.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  setUp(() async {
    await settingsBox.clear();
    MascotSessionManager.resetForTest();
    MascotAudioHaptic.resetActiveSurfacesForTest();
    MascotAudioHaptic.resetCooldowns();
    await MascotFeatureFlag.setEnabled(true);
    await MascotSettingsService.setSoundEnabled(true);
    await MascotSettingsService.setVolume(1.0);
    await MascotSettingsService.setCompanionEnabled(true);
    MainShell.activeTabNotifier.value = 0;
    MainShell.isShellForegroundNotifier.value = true;
    TourService.mockHasSmartBudget = null;
    TourService.mockCompleted = null;
    TourService.mockBudgetTourCompleted = null;
  });

  tearDown(() {
    MascotAudioHaptic.resetActiveSurfacesForTest();
    MascotSessionManager.resetForTest();
    MascotButtonHugService.reset();
    MainShell.activeTabNotifier.value = 0;
    MainShell.isShellForegroundNotifier.value = true;
  });

  group('Issue 1: Audio & Idle Antics Surface Gating', () {
    test('MascotAudioHaptic only emits SFX when an allowed surface is active', () {
      MascotAudioHaptic.resetActiveSurfacesForTest();
      expect(MascotAudioHaptic.hasActiveSurface, isFalse);

      // No active surface registered -> completely silent
      MascotAudioHaptic.playBoing();
      MascotAudioHaptic.playSqueak();
      MascotAudioHaptic.playYawn();
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 0);
      expect(MascotAudioHaptic.debugLastSoundName, isNull);

      // Register Dashboard surface token -> SFX allowed
      final dashboardToken = Object();
      MascotAudioHaptic.registerActiveSurface(dashboardToken);
      expect(MascotAudioHaptic.hasActiveSurface, isTrue);

      MascotAudioHaptic.playBoing();
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 1);
      expect(MascotAudioHaptic.debugLastSoundName, 'boing');

      // Unregister -> silent again (e.g. switched to Expenses tab)
      MascotAudioHaptic.unregisterActiveSurface(dashboardToken);
      expect(MascotAudioHaptic.hasActiveSurface, isFalse);

      MascotAudioHaptic.playCoin();
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 1);
    });

    test('NoteyAnimationController.setActive(false) blocks audio & stops active actions', () {
      final surfaceToken = Object();
      MascotAudioHaptic.registerActiveSurface(surfaceToken);

      final controller = NoteyAnimationController(
        vsync: _FakeTickerProvider(),
        animate: false,
      );

      expect(controller.isActive, isTrue);
      expect(controller.canPlayAudio, isTrue);

      controller.playTap();
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 1);

      controller.setActive(false);
      expect(controller.isActive, isFalse);
      expect(controller.canPlayAudio, isFalse);

      controller.playTap();
      controller.playHop();
      controller.playDizzy();
      controller.playWave();
      controller.playBellyCoin();
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 1);

      controller.setActive(true);
      expect(controller.isActive, isTrue);
      controller.playBellyCoin();
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 2);
      expect(MascotAudioHaptic.debugLastSoundName, 'coin');

      controller.dispose();
    });

    testWidgets('MascotMovableCompanion gates audio surface via isSurfaceActive', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MascotMovableCompanion(
              isSurfaceActive: true,
              isGuest: true,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(MascotAudioHaptic.hasActiveSurface, isTrue);

      // Simulate navigating away from Dashboard to Expenses tab
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MascotMovableCompanion(
              isSurfaceActive: false,
              isGuest: true,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(MascotAudioHaptic.hasActiveSurface, isFalse);

      // Even direct SFX calls produce 0 audio while inactive
      MascotAudioHaptic.playSqueak();
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 0);

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('EmptyChoresMascot stays silent (no active audio surface)', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmptyChoresMascot(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(MascotAudioHaptic.hasActiveSurface, isFalse);
      expect(MascotAudioHaptic.debugTriggeredSoundCount, 0);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Issue 2: Per-User Session Isolation, Logout Guest Reset & Re-login Restore', () {
    test('Logging out resets Notey to plain Guest defaults and logging back in restores customization', () async {
      // 1. Account A signs in & customizes Notey
      await MascotSessionManager.activateUser('user-alpha');
      const customOutfit = MascotOutfit(
        head: HeadAccessory.crown,
        face: FaceAccessory.shades,
        extra: ExtraAccessory.national,
        scarfPaletteIndex: 2,
      );
      await MascotSettingsService.setOutfit(customOutfit, syncCloud: false);
      await MascotSettingsService.setName('Captain Bear', syncCloud: false);
      await MascotGameService.addCoins(120);
      await MascotStreakService.setStreak(6, awardCoins: false);

      expect(MascotSettingsService.outfit, customOutfit);
      expect(MascotSettingsService.name, 'Captain Bear');
      expect(MascotStreakService.streak, 6);
      expect(MascotGameService.coins, 120);
      expect(MascotSessionManager.isGuestMode, isFalse);

      // 2. Log out -> Guest Mode
      await MascotSessionManager.activateGuest();
      expect(MascotSessionManager.isGuestMode, isTrue);
      expect(MascotSettingsService.outfit, const MascotOutfit());
      expect(MascotSettingsService.name, 'Notey');
      expect(MascotStreakService.streak, 1);
      expect(MascotGameService.coins, 0);

      // Guest mutations must NOT persist or override anything
      await MascotSettingsService.setOutfit(
        const MascotOutfit(head: HeadAccessory.santa),
        syncCloud: false,
      );
      await MascotSettingsService.setName('Intruder', syncCloud: false);
      await MascotGameService.addCoins(500);
      await MascotStreakService.setStreak(99, awardCoins: false);
      final recordedGuestVisit = await MascotStreakService.recordAppVisit();
      final recordedGuestTap = await MascotStreakService.recordInteraction();
      expect(recordedGuestVisit, isFalse);
      expect(recordedGuestTap, isFalse);
      expect(MascotSettingsService.outfit, const MascotOutfit());
      expect(MascotSettingsService.name, 'Notey');
      expect(MascotStreakService.streak, 1);
      expect(MascotGameService.coins, 0);

      // 3. Another account (Account B) starts fresh with no leakage from Account A
      await MascotSessionManager.activateUser('user-beta');
      expect(MascotSessionManager.isGuestMode, isFalse);
      expect(MascotSettingsService.outfit, const MascotOutfit());
      expect(MascotSettingsService.name, 'Notey');
      expect(MascotStreakService.streak, 1);
      expect(MascotGameService.coins, 0);

      // 4. Re-login to Account A -> restores saved customization, streak & coins
      await MascotSessionManager.activateUser('user-alpha');
      expect(MascotSessionManager.isGuestMode, isFalse);
      expect(MascotSettingsService.outfit, customOutfit);
      expect(MascotSettingsService.name, 'Captain Bear');
      expect(MascotStreakService.streak, 6);
      expect(MascotGameService.coins, 120);
    });
  });

  group('Issue 2: Guest UI Hides Streaks & Customization and Uses Guest Dialogues', () {
    test('MascotDialogueEngine produces visitor-only dialogues in Guest mode', () {
      const budget = BudgetData(
        monthlyBudget: 1000,
        spentThisMonth: 950,
        spentLastMonth: 800,
        rollover: 0,
        unallocatedRollover: 0,
        effectiveBudget: 1000,
        remaining: 50,
        safeToSpendPerDay: 10,
        daysLeftInMonth: 5,
        spentByCategoryThisMonth: {'Food': 950},
        fixedBillsTotal: 0,
        disposableBudget: 1000,
        pendingReceivables: 250,
      );

      final guestDayDialogues = MascotDialogueEngine.generateDialogues(
        budgetData: budget,
        streakDays: 14,
        customHour: 12,
        isGuest: true,
      );
      final guestNightDialogues = MascotDialogueEngine.generateDialogues(
        budgetData: budget,
        streakDays: 14,
        customHour: 23,
        isGuest: true,
      );

      expect(guestDayDialogues, isNotEmpty);
      expect(guestNightDialogues, isNotEmpty);
      expect(
        guestDayDialogues.any((line) => line.contains('14') || line.contains('250')),
        isFalse,
      );
      expect(
        guestNightDialogues.any((line) => line.contains('Guest Mode')),
        isTrue,
      );
      expect(
        MascotDialogueEngine.determineMood(
          budgetData: budget,
          customHour: 12,
          isGuest: true,
        ),
        MascotMood.happy,
      );
    });

    testWidgets('MascotMovableCompanion shows plain bear and hides streak badge in Guest mode', (tester) async {
      await tester.runAsync(() async {
        await MascotSessionManager.activateUser('user-alpha');
        await MascotSettingsService.setOutfit(
          const MascotOutfit(head: HeadAccessory.crown, face: FaceAccessory.shades),
          syncCloud: false,
        );
        await MascotStreakService.setStreak(9);
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MascotMovableCompanion(
              isGuest: true,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 950));

      final renderedMascot = tester.widget<NoteyMascot>(find.byType(NoteyMascot));
      expect(renderedMascot.outfit, const MascotOutfit());
      expect(find.text('🔥'), findsNothing);
      expect(find.text('9'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotDashboardCard hides streak, Playground and Games & Outfits in Guest mode', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MascotDashboardCard(isGuest: true),
            ),
          ),
        ),
      );
      await tester.pump();

      final renderedMascot = tester.widget<NoteyMascot>(find.byType(NoteyMascot));
      expect(renderedMascot.outfit, const MascotOutfit());
      expect(find.textContaining('Day Streak'), findsNothing);
      expect(find.text('Playground'), findsNothing);
      expect(find.text('Games & Outfits'), findsNothing);
      expect(find.text('Say Hi'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('MascotSettingsBottomSheet hides customization/wardrobe and streak in Guest mode', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MascotSettingsBottomSheet(isGuest: true),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Notey'), findsOneWidget);
      expect(find.text('WARDROBE & PLAYGROUND'), findsNothing);
      expect(find.text('Outfits, Wardrobe & Mini-Games'), findsNothing);
      expect(find.textContaining('Day Streak'), findsNothing);
      final renderedMascot = tester.widget<NoteyMascot>(find.byType(NoteyMascot));
      expect(renderedMascot.outfit, const MascotOutfit());
    });

    testWidgets('SettingsPage hides Notey Companion & Playground in Guest mode and shows when signed in', (tester) async {
      final mockAuthBloc = _MockAuthBloc();
      final mockSettingsBloc = _MockSettingsBloc();
      when(() => mockSettingsBloc.state).thenReturn(
        const SettingsState(
          themeMode: ThemeMode.system,
          currencyCode: 'USD',
          notificationsEnabled: true,
        ),
      );

      // 1. Guest Mode -> customization tile hidden
      when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());
      await tester.pumpWidget(
        MultiBlocProvider(
          key: const ValueKey('settings_guest'),
          providers: [
            BlocProvider<AuthBloc>.value(value: mockAuthBloc),
            BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notey Companion & Playground'), findsNothing);
      expect(find.text('Custom outfits, moods, mini-games & streaks'), findsNothing);

      // 2. Signed-in Mode -> customization tile visible
      final user = AppUser(
        uid: 'u-auth-1',
        email: 'user@example.com',
        displayName: 'Signed User',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      when(() => mockAuthBloc.state).thenReturn(Authenticated(user));
      await tester.pumpWidget(
        MultiBlocProvider(
          key: const ValueKey('settings_auth'),
          providers: [
            BlocProvider<AuthBloc>.value(value: mockAuthBloc),
            BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Notey Companion & Playground'),
        250,
      );
      expect(find.text('Notey Companion & Playground'), findsOneWidget);
    });

    testWidgets('ProfilePage hides mascot customization button in Guest mode and shows when signed in', (tester) async {
      final guestAuthBloc = _MockAuthBloc();
      final signedAuthBloc = _MockAuthBloc();
      final mockHouseholdBloc = _MockHouseholdBloc();
      final mockSettingsBloc = _MockSettingsBloc();

      final household = Household(
        id: 'h-1',
        name: 'Personal',
        inviteCode: 'PERS01',
        memberIds: const ['u-auth-1'],
        roles: const {'u-auth-1': 'admin'},
        createdBy: 'u-auth-1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      when(() => mockHouseholdBloc.state).thenReturn(
        HouseholdsLoaded(
          households: [household],
          activeHouseholdId: 'h-1',
          members: const [],
        ),
      );
      when(() => mockSettingsBloc.state).thenReturn(
        const SettingsState(
          themeMode: ThemeMode.system,
          currencyCode: 'USD',
          notificationsEnabled: true,
        ),
      );

      // 1. Guest Mode -> Wardrobe floating mascot button hidden
      when(() => guestAuthBloc.state).thenReturn(const Unauthenticated());
      await tester.pumpWidget(
        MultiBlocProvider(
          key: const ValueKey('profile_guest'),
          providers: [
            BlocProvider<AuthBloc>.value(value: guestAuthBloc),
            BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
            BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
          ],
          child: const MaterialApp(home: ProfilePage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Mascot Settings & Wardrobe'), findsNothing);

      // 2. Signed-in Mode -> Wardrobe floating mascot button visible
      final user = AppUser(
        uid: 'u-auth-1',
        email: 'user@example.com',
        displayName: 'Signed User',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      when(() => signedAuthBloc.state).thenReturn(Authenticated(user));
      await tester.pumpWidget(
        MultiBlocProvider(
          key: const ValueKey('profile_auth'),
          providers: [
            BlocProvider<AuthBloc>.value(value: signedAuthBloc),
            BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
            BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
          ],
          child: const MaterialApp(home: ProfilePage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Mascot Settings & Wardrobe'), findsOneWidget);
    });
  });
}
