import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'mascot_settings_service.dart';

/// Handles audio and haptic feedback for Notey's reactions.
/// Plays authentic synthesized SFX via low-latency audio players and high-fidelity haptics.
class MascotAudioHaptic {
  static bool get soundEnabled => MascotSettingsService.soundEnabled;
  static set soundEnabled(bool value) => MascotSettingsService.setSoundEnabled(value);

  static double get volume => MascotSettingsService.volume;
  static set volume(double value) => MascotSettingsService.setVolume(value);

  static bool get hapticEnabled => MascotSettingsService.hapticEnabled;
  static set hapticEnabled(bool value) => MascotSettingsService.setHapticEnabled(value);

  // Audio player pool for fast zero-latency sound triggers
  static final List<AudioPlayer> _players = [];
  static int _playerIdx = 0;
  static bool _initAttempted = false;

  /// Dedicated AudioContext for mascot sound effects:
  /// Uses AndroidAudioFocus.none so Android never preempts or mutes Notey via AUDIOFOCUS_LOSS (-1),
  /// and media / ambient so SFX plays clearly through the media volume stream without interrupting user media.
  static final AudioContext _audioContext = AudioContext(
    android: const AudioContextAndroid(
      isSpeakerphoneOn: false,
      stayAwake: false,
      contentType: AndroidContentType.music,
      usageType: AndroidUsageType.media,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.ambient,
    ),
  );

  static void _initGlobalContext() {
    try {
      AudioPlayer.global.setAudioContext(_audioContext).catchError((_) {});
    } catch (_) {}
  }

  static AudioPlayer? _createPlayer() {
    try {
      final player = AudioPlayer()
        ..setReleaseMode(ReleaseMode.stop);
      player.setAudioContext(_audioContext).catchError((_) {});
      return player;
    } catch (_) {
      return null;
    }
  }

  static AudioPlayer? _nextPlayer() {
    if (!_initAttempted && _players.isEmpty) {
      _initAttempted = true;
      _initGlobalContext();
      for (int i = 0; i < 3; i++) {
        final p = _createPlayer();
        if (p != null) _players.add(p);
      }
    }
    if (_players.isEmpty) return null;
    final p = _players[_playerIdx % _players.length];
    _playerIdx = (_playerIdx + 1) % _players.length;
    return p;
  }

  // --- HAPTIC PATTERNS ---
  static void tapHaptic() {
    if (!hapticEnabled) return;
    HapticFeedback.lightImpact();
  }

  static void coinHaptic() {
    if (!hapticEnabled) return;
    HapticFeedback.selectionClick();
  }

  static void bounceHaptic() {
    if (!hapticEnabled) return;
    HapticFeedback.mediumImpact();
  }

  static void heavyThudHaptic() {
    if (!hapticEnabled) return;
    HapticFeedback.heavyImpact();
  }

  static void dizzyBuzz() {
    if (!hapticEnabled) return;
    HapticFeedback.mediumImpact();
    Future.delayed(const Duration(milliseconds: 60), () => HapticFeedback.lightImpact());
    Future.delayed(const Duration(milliseconds: 120), () => HapticFeedback.mediumImpact());
  }

  static void celebrateHaptic() {
    if (!hapticEnabled) return;
    HapticFeedback.mediumImpact();
    Future.delayed(const Duration(milliseconds: 80), () => HapticFeedback.lightImpact());
    Future.delayed(const Duration(milliseconds: 160), () => HapticFeedback.heavyImpact());
  }

  // --- AUDIO TRIGGERS ---
  static void playSqueak() {
    tapHaptic();
    _logSound('squeak');
  }

  static void playBoing() {
    bounceHaptic();
    _logSound('boing');
  }

  static void playGiggle() {
    tapHaptic();
    _logSound('giggle');
  }

  static void playPop() {
    tapHaptic();
    _logSound('pop');
  }

  static void playCoin() {
    coinHaptic();
    _logSound('coin');
  }

  static void playWhee() {
    tapHaptic();
    _logSound('whee');
  }

  static void playDizzy() {
    dizzyBuzz();
    _logSound('dizzy');
  }

  static void playSigh() {
    tapHaptic();
    _logSound('sigh');
  }

  static void playBurp() {
    heavyThudHaptic();
    _logSound('burp');
  }

  static void playFanfare() {
    celebrateHaptic();
    _logSound('fanfare');
  }

  static void playChomp() {
    tapHaptic();
    _logSound('chomp');
  }

  static void playThud() {
    heavyThudHaptic();
    _logSound('thud');
  }

  static DateTime? _lastYawnTime;

  static void playYawn() {
    final now = DateTime.now();
    if (_lastYawnTime != null && now.difference(_lastYawnTime!).inMilliseconds < 15000) {
      return;
    }
    _lastYawnTime = now;
    _logSound('yawn');
  }

  @visibleForTesting
  static void resetCooldowns() {
    _lastYawnTime = null;
  }

  static void playPad(int index) {
    tapHaptic();
    _logSound('pad_$index');
  }

  static void playWrong() {
    heavyThudHaptic();
    _logSound('wrong');
  }

  static final Set<Object> _activeSurfaceTokens = <Object>{};

  @visibleForTesting
  static int debugTriggeredSoundCount = 0;

  @visibleForTesting
  static String? debugLastSoundName;

  /// Audio only plays while an allowed foreground surface (Dashboard, Smart
  /// Budget, or the Mascot Editor / Playground) is actively visible.
  static bool get hasActiveSurface => _activeSurfaceTokens.isNotEmpty;

  static void registerActiveSurface(Object token) {
    _activeSurfaceTokens.add(token);
  }

  static void unregisterActiveSurface(Object token) {
    _activeSurfaceTokens.remove(token);
  }

  @visibleForTesting
  static void resetActiveSurfacesForTest() {
    _activeSurfaceTokens.clear();
    debugTriggeredSoundCount = 0;
    debugLastSoundName = null;
  }

  static void _playAudio(String soundName, double vol) {
    try {
      final player = _nextPlayer();
      if (player == null) return;
      player
          .play(
            AssetSource('sounds/notey_$soundName.wav'),
            volume: vol.clamp(0.0, 1.0),
            ctx: _audioContext,
          )
          .catchError((_) {});
    } catch (_) {
      // Audio playback safely graceful if audio hardware/channel is unavailable
    }
  }

  static void _logSound(String soundName) {
    if (!hasActiveSurface) return;
    final currentVol = volume;
    if (soundEnabled && currentVol > 0) {
      debugTriggeredSoundCount++;
      debugLastSoundName = soundName;
      _playAudio(soundName, currentVol);
      try {
        SystemSound.play(SystemSoundType.click);
      } catch (_) {}
      if (kDebugMode) {
        debugPrint('[Notey SFX]: $soundName (vol: ${(currentVol * 100).toInt()}%)');
      }
    }
  }
}
