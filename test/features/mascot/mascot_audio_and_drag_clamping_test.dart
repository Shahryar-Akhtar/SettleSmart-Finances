import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/mascot/core/mascot_audio_haptic.dart';
import 'package:homehq/features/mascot/core/mascot_audio_synthesizer.dart';
import 'package:homehq/features/mascot/core/mascot_settings_service.dart';
import 'package:homehq/features/mascot/domain/models/mascot_settings.dart';
import 'package:homehq/features/mascot/presentation/controllers/notey_animation_controller.dart';
import 'package:homehq/features/mascot/presentation/widgets/mascot_movable_companion.dart';
import 'package:homehq/features/mascot/presentation/widgets/notey_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global'),
      (call) async => 1,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      (call) async => 1,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global'),
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      null,
    );
  });

  group('Mascot Audio & Volume Synchronization Tests', () {
    test('Volume set to 100% reflects immediately across settings service and audio haptic', () async {
      await MascotSettingsService.setVolume(1.0);

      expect(MascotSettingsService.volume, equals(1.0));
      expect(MascotAudioHaptic.volume, equals(1.0));
      expect(MascotSettingsService.volumeNotifier.value, equals(1.0));
    });

    testWidgets('NoteyMascot mounting does NOT reset audio volume to 35%', (WidgetTester tester) async {
      await MascotSettingsService.setVolume(1.0);
      expect(MascotAudioHaptic.volume, equals(1.0));

      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NoteyMascot(
              controller: controller,
              size: 100,
              animate: false,
              settings: const MascotSettings(),
            ),
          ),
        ),
      );
      await tester.pump();

      // Volume should STILL be 1.0 (100%), not reset to 0.35!
      expect(MascotAudioHaptic.volume, equals(1.0));
      expect(MascotSettingsService.volume, equals(1.0));

      controller.dispose();
    });

    test('NoteyAnimationController setSettings does NOT clobber stored volume', () {
      MascotAudioHaptic.volume = 1.0;
      final controller = NoteyAnimationController(vsync: const TestVSync(), animate: false);

      controller.setSettings(const MascotSettings());
      expect(MascotAudioHaptic.volume, equals(1.0));
      controller.dispose();
    });

    test('All 18 synthesized sound effects produce valid WAV byte arrays', () {
      const soundNames = [
        'squeak',
        'boing',
        'giggle',
        'pop',
        'coin',
        'whee',
        'dizzy',
        'sigh',
        'burp',
        'fanfare',
        'chomp',
        'thud',
        'yawn',
        'pad_0',
        'pad_1',
        'pad_2',
        'pad_3',
        'wrong',
      ];

      for (final name in soundNames) {
        final bytes = MascotAudioSynthesizer.getSoundBytes(name);
        expect(bytes.length, greaterThan(44), reason: '$name WAV data should be non-empty');
        // RIFF header
        expect(String.fromCharCodes(bytes.sublist(0, 4)), equals('RIFF'));
        // WAVE header
        expect(String.fromCharCodes(bytes.sublist(8, 12)), equals('WAVE'));
        // fmt chunk
        expect(String.fromCharCodes(bytes.sublist(12, 16)), equals('fmt '));
        // data chunk
        expect(String.fromCharCodes(bytes.sublist(36, 40)), equals('data'));
      }
    });

    test('MascotAudioHaptic triggers audio calls without throwing', () {
      MascotAudioHaptic.volume = 1.0;
      MascotAudioHaptic.soundEnabled = true;

      expect(() => MascotAudioHaptic.playSqueak(), returnsNormally);
      expect(() => MascotAudioHaptic.playBoing(), returnsNormally);
      expect(() => MascotAudioHaptic.playGiggle(), returnsNormally);
      expect(() => MascotAudioHaptic.playPop(), returnsNormally);
      expect(() => MascotAudioHaptic.playCoin(), returnsNormally);
      expect(() => MascotAudioHaptic.playWhee(), returnsNormally);
      expect(() => MascotAudioHaptic.playDizzy(), returnsNormally);
      expect(() => MascotAudioHaptic.playSigh(), returnsNormally);
      expect(() => MascotAudioHaptic.playBurp(), returnsNormally);
      expect(() => MascotAudioHaptic.playFanfare(), returnsNormally);
      expect(() => MascotAudioHaptic.playChomp(), returnsNormally);
      expect(() => MascotAudioHaptic.playThud(), returnsNormally);
      expect(() => MascotAudioHaptic.playYawn(), returnsNormally);
      expect(() => MascotAudioHaptic.playPad(0), returnsNormally);
      expect(() => MascotAudioHaptic.playWrong(), returnsNormally);
    });
  });

  group('Smart Budget Drag Clamping Tests', () {
    testWidgets('MascotMovableCompanion with enableButtonHug=false roams freely to top and bottom', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            children: [
              Scaffold(
                appBar: AppBar(title: const Text('Smart Budget')),
                body: Container(),
              ),
              const MascotMovableCompanion(
                enableButtonHug: false,
                mascotSize: 100,
              ),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final mascotFinder = find.byType(NoteyMascot);
      expect(mascotFinder, findsOneWidget);

      final initialRect = tester.getRect(mascotFinder);
      expect(initialRect.top, greaterThan(0));

      // Drag mascot up toward the top
      await tester.drag(mascotFinder, const Offset(0, -200));
      await tester.pump(const Duration(milliseconds: 50));
      final topRect = tester.getRect(mascotFinder);
      // Can reach near the top bar (< 50px)
      expect(topRect.top, lessThan(50.0));

      // Drag mascot down toward the bottom
      await tester.drag(mascotFinder, const Offset(0, 450));
      await tester.pump(const Duration(milliseconds: 50));
      final bottomRect = tester.getRect(mascotFinder);
      // Can reach near the bottom of the screen (in 600px test viewport: > 450.0)
      expect(bottomRect.bottom, greaterThan(450.0));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));
    });
  });
}
