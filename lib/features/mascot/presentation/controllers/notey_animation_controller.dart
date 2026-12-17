import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';
import '../../domain/models/mascot_particle.dart';
import '../../domain/models/mascot_settings.dart';
import '../../core/mascot_audio_haptic.dart';
import '../../core/mascot_game_service.dart';
import '../../core/mascot_settings_service.dart';

class NoteyAnimationController extends ChangeNotifier {
  final TickerProvider vsync;

  MascotMood mood = MascotMood.happy;
  EyeVariant eyeVariant = EyeVariant.normal;
  MouthVariant mouthVariant = MouthVariant.smile;
  MascotOutfit outfit = const MascotOutfit();
  MascotSettings settings = const MascotSettings();

  // Pose animation transforms
  double bobOffset = 0.0;
  double rigOffsetY = 0.0;
  double rigOffsetX = 0.0;
  double rigRotation = 0.0;
  double rigScaleX = 1.0;
  double rigScaleY = 1.0;
  double shadowScale = 1.0;
  double leftArmAngle = 0.0;
  double rightArmAngle = 0.0;
  double leftFootY = 0.0;
  double rightFootY = 0.0;
  double leftFootAngle = 0.0;
  double rightFootAngle = 0.0;
  double blushScale = 1.0;
  double sweatOffset = 0.0;
  double eyeLookOffset = 0.0;
  double blinkProgress = 0.0;
  double headStarTwinkle = 1.0;
  double dizzySpinAngle = 0.0;
  double hugArmProgress = 0.0;

  // Speech bubble
  String bubbleText = '';
  bool bubbleVisible = false;
  Timer? _bubbleTimer;

  // Particles
  final List<MascotParticle> particles = [];

  // Active state
  MascotAnimationType currentAnimation = MascotAnimationType.idle;
  bool isActing = false;
  String _lastTapAction = '';

  // Tap tracking for 5-tap dizzy and double-tap
  final List<DateTime> _tapTimestamps = [];


  // Continuous loop controllers
  late final AnimationController _ambientController;
  late final AnimationController _blinkController;
  late final AnimationController _dizzyController;

  // Action animation controller
  late final AnimationController _actionController;
  Animation<double>? _actionCurved;

  Timer? _idleTimer;
  Timer? _hugHeartTimer;
  Timer? _blinkTimer;
  Timer? _landTimer;
  final List<Timer> _actionTimers = [];
  final Random _random = Random();
  bool _isDisposed = false;
  final bool _animate;
  final bool _enableIdleAntics;
  final bool _enableAudio;
  bool _isActive = true;

  bool get isActive => _isActive;
  bool get canPlayAudio => _isActive && _enableAudio;

  NoteyAnimationController({
    required this.vsync,
    bool animate = true,
    bool enableIdleAntics = true,
    bool enableAudio = true,
  })  : _animate = animate,
        _enableIdleAntics = enableIdleAntics,
        _enableAudio = enableAudio {
    _initControllers();
    if (_animate) {
      _startAmbientLoops();
      if (_enableIdleAntics) {
        startIdleLoop();
      }
    }
    _resetToMood();
  }

  /// Pauses or resumes idle timers, blinking, and active motion controllers
  /// when the hosting surface moves offscreen or returns to the foreground.
  void setActive(bool active) {
    if (_isDisposed || _isActive == active) return;
    _isActive = active;
    if (!active) {
      _idleTimer?.cancel();
      _blinkTimer?.cancel();
      _bubbleTimer?.cancel();
      _hugHeartTimer?.cancel();
      _landTimer?.cancel();
      for (final t in _actionTimers) {
        t.cancel();
      }
      _actionTimers.clear();
      _ambientController.stop();
      _blinkController.stop();
      _actionController.stop();
      _dizzyController.stop();
      isActing = false;
      bubbleVisible = false;
      _resetToMood();
      notifyListeners();
    } else if (_animate) {
      _startAmbientLoops();
      if (_enableIdleAntics) {
        startIdleLoop();
      }
    }
  }

  void _initControllers() {
    _ambientController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 2400),
    )..addListener(_onAmbientTick);

    _blinkController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (_isDisposed) return;
        if (!isActing && eyeVariant == EyeVariant.normal) {
          blinkProgress = _blinkController.value;
          notifyListeners();
        }
      });

    _dizzyController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 600),
    )..addListener(() {
        if (_isDisposed) return;
        dizzySpinAngle = _dizzyController.value * 2 * pi;
        notifyListeners();
      });

    _actionController = AnimationController(vsync: vsync);
  }

  void _playSfx(void Function() fn) {
    if (_isDisposed || !_isActive || !_enableAudio) return;
    fn();
  }

  void _startAmbientLoops() {
    if (_isDisposed || !_isActive) return;
    _ambientController.repeat(reverse: true);
    _scheduleBlinks();
  }

  void _scheduleBlinks() {
    if (_isDisposed || !_isActive) return;
    _blinkTimer?.cancel();
    final isSleepy = mood == MascotMood.sleepy;
    // At night (sleepy), blinks slowly and calmly (every 3.5 to 6s); daytime is alert (every 3.5 to 5.5s)
    final delay = isSleepy
        ? (3500 + _random.nextInt(2500))
        : (3500 + _random.nextInt(2000));

    _blinkTimer = Timer(Duration(milliseconds: delay), () {
      if (_isDisposed || !_isActive) return;
      if (_blinkController.isAnimating || isActing) {
        _scheduleBlinks();
        return;
      }
      _blinkController.forward().then((_) {
        if (_isDisposed || !_isActive) return;
        _blinkController.reverse().then((_) {
          if (_isDisposed || !_isActive) return;
          _scheduleBlinks();
        });
      });
    });
  }

  void _onAmbientTick() {
    if (_isDisposed) return;
    if (settings.reduceMotion || !MascotSettingsService.idleAnticsEnabled) {
      bobOffset = 0.0;
      headStarTwinkle = 1.0;
      notifyListeners();
      return;
    }

    final t = _ambientController.value;
    final isSleepy = mood == MascotMood.sleepy;
    // Daytime lively hops (-7.5px), night-time relaxed gentle sway (-2.5px)
    bobOffset = isSleepy ? (-2.5 * sin(t * pi)) : (-7.5 * sin(t * pi));
    headStarTwinkle = isSleepy ? 0.6 : (1.0 + (0.22 * sin(t * pi * 2)));

    // Sweat dripping when worried
    if (mood == MascotMood.worried) {
      sweatOffset = t * 14.0;
    }

    _pruneParticles();
    notifyListeners();
  }

  void _pruneParticles() {
    final now = DateTime.now();
    particles.removeWhere((p) => p.isDone(now));
  }

  void setHugArmProgress(double progress) {
    if (hugArmProgress == progress) return;
    hugArmProgress = progress;
    notifyListeners();
  }

  void setMood(MascotMood newMood) {
    if (mood == newMood) return;
    mood = newMood;
    switch (mood) {
      case MascotMood.happy:
        _ambientController.duration = const Duration(milliseconds: 1900);
        break;
      case MascotMood.worried:
        _ambientController.duration = const Duration(milliseconds: 3200);
        break;
      case MascotMood.sleepy:
        _ambientController.duration = const Duration(milliseconds: 4200);
        break;
      case MascotMood.celebrate:
        _ambientController.duration = const Duration(milliseconds: 1200);
        break;
    }
    if (!isActing) _resetToMood();
    notifyListeners();
  }

  void setOutfit(MascotOutfit newOutfit) {
    if (outfit == newOutfit) return;
    outfit = newOutfit;
    notifyListeners();
  }

  void setSettings(MascotSettings newSettings) {
    if (settings == newSettings) return;
    settings = newSettings;
    notifyListeners();
  }

  void _resetToMood() {
    isActing = false;
    currentAnimation = MascotAnimationType.idle;
    rigOffsetX = 0;
    rigOffsetY = 0;
    rigRotation = 0;
    rigScaleX = 1.0;
    rigScaleY = 1.0;
    shadowScale = 1.0;
    leftArmAngle = 0;
    rightArmAngle = 0;
    leftFootY = 0;
    rightFootY = 0;
    leftFootAngle = 0;
    rightFootAngle = 0;
    blushScale = 1.0;
    eyeLookOffset = 0.0;
    hugArmProgress = 0.0;

    switch (mood) {
      case MascotMood.happy:
        eyeVariant = EyeVariant.normal;
        mouthVariant = MouthVariant.smile;
        break;
      case MascotMood.worried:
        eyeVariant = EyeVariant.normal;
        mouthVariant = MouthVariant.worry;
        break;
      case MascotMood.sleepy:
        eyeVariant = EyeVariant.sleepy;
        mouthVariant = MouthVariant.flat;
        break;
      case MascotMood.celebrate:
        eyeVariant = EyeVariant.normal;
        mouthVariant = MouthVariant.big;
        break;
    }
    notifyListeners();
  }

  void say(String text, {Duration duration = const Duration(milliseconds: 1600)}) {
    bubbleText = text;
    bubbleVisible = true;
    notifyListeners();

    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(duration, () {
      bubbleVisible = false;
      notifyListeners();
    });
  }

  void hideBubble() {
    _bubbleTimer?.cancel();
    if (bubbleVisible) {
      bubbleVisible = false;
      notifyListeners();
    }
  }

  void emitParticle(MascotParticle p) {
    particles.add(p);
    notifyListeners();
  }

  void emitBurst({
    required Offset center,
    int count = 6,
    ParticleType type = ParticleType.spark,
    Color? color,
  }) {
    particles.addAll(MascotParticle.burst(center: center, count: count, type: type, color: color));
    notifyListeners();
  }

  // ==========================================
  // GESTURE HANDLERS
  // ==========================================

  void handleTap({bool isBelly = false}) {
    final now = DateTime.now();
    _tapTimestamps.removeWhere((t) => now.difference(t).inMilliseconds > 1300);
    _tapTimestamps.add(now);

    final tapCount = _tapTimestamps.length;
    if (tapCount >= 5) {
      _tapTimestamps.clear();
      playDizzy();
      return;
    }

    if (tapCount == 2 && now.difference(_tapTimestamps[0]).inMilliseconds < 500) {
      playBackflip();
      return;
    }

    if (isBelly) {
      playBellyCoin();
      return;
    }

    MascotGameService.addCoins(1);
    playTap();
  }

  void handleBellyTap() {
    playBellyCoin();
  }

  // ==========================================
  // INDIVIDUAL ANIMATIONS
  // ==========================================

  /// 1. Rotating Tap Animation (Giggle, Wobble, Hop, Shy, Wink, Twirl, Wave)
  void playTap() {
    const actions = ['giggle', 'wobble', 'hop', 'shy', 'wink', 'twirl', 'wave'];
    String chosen;
    do {
      chosen = actions[_random.nextInt(actions.length)];
    } while (chosen == _lastTapAction);
    _lastTapAction = chosen;

    switch (chosen) {
      case 'giggle':
        playGiggle();
        break;
      case 'wobble':
        playWobble();
        break;
      case 'hop':
        playHop();
        break;
      case 'shy':
        playShy();
        break;
      case 'wink':
        playWink();
        break;
      case 'twirl':
        playTwirl();
        break;
      case 'wave':
        playWave();
        break;
    }
  }

  /// 2. Giggle: squash/stretch with tickles
  void playGiggle() {
    _startAction(MascotAnimationType.giggle, const Duration(milliseconds: 720), () {
      mouthVariant = MouthVariant.big;
      eyeVariant = EyeVariant.happy;
      _playSfx(MascotAudioHaptic.playGiggle);
      spawnTapHearts();
      const phrases = ['Hehe!', 'Tee-hee!', 'That tickles!'];
      say(phrases[_random.nextInt(phrases.length)]);
    }, (progress) {
      // Keyframes: 0 -> (1.14, .84) -> (0, -4, .92, 1.1) -> (1.06, .95) -> 1
      if (progress < 0.25) {
        final t = progress / 0.25;
        rigScaleX = 1.0 + (0.14 * t);
        rigScaleY = 1.0 - (0.16 * t);
      } else if (progress < 0.5) {
        final t = (progress - 0.25) / 0.25;
        rigScaleX = 1.14 - (0.22 * t);
        rigScaleY = 0.84 + (0.26 * t);
        rigOffsetY = -4.0 * t;
      } else if (progress < 0.75) {
        final t = (progress - 0.5) / 0.25;
        rigScaleX = 0.92 + (0.14 * t);
        rigScaleY = 1.10 - (0.15 * t);
        rigOffsetY = -4.0 * (1 - t);
      } else {
        final t = (progress - 0.75) / 0.25;
        rigScaleX = 1.06 - (0.06 * t);
        rigScaleY = 0.95 + (0.05 * t);
      }
      shadowScale = 0.9;
    });
  }

  /// Drop-in bounce animation with starburst sparkles for wardrobe equips.
  void playEquipBounce() {
    _startAction(MascotAnimationType.hop, const Duration(milliseconds: 600), () {
      mouthVariant = MouthVariant.big;
      eyeVariant = EyeVariant.happy;
      _playSfx(MascotAudioHaptic.playPop);
      spawnEquipSparkles();
    }, (progress) {
      final curve = Curves.elasticOut.transform(progress);
      rigOffsetY = -34.0 * (1.0 - curve);
      rigScaleX = 0.8 + (0.2 * curve);
      rigScaleY = 0.8 + (0.2 * curve);
    });
  }

  void spawnEquipSparkles() {
    final now = DateTime.now();
    for (int i = 0; i < 7; i++) {
      final a = (2 * pi * i / 7) + (_random.nextDouble() * 0.4);
      final dist = 45.0 + _random.nextDouble() * 30.0;
      particles.add(
        MascotParticle(
          id: '${now.microsecondsSinceEpoch}_eq_$i',
          type: ParticleType.spark,
          startOffset: const Offset(120, 110),
          delta: Offset(cos(a) * dist, sin(a) * dist),
          scale: 0.6 + _random.nextDouble() * 0.4,
          rotation: pi / 2,
          duration: const Duration(milliseconds: 1000),
          color: const Color(0xFFF6DFA4),
        ),
      );
    }
    notifyListeners();
  }

  void spawnTapHearts() {
    final now = DateTime.now();
    for (int i = 0; i < 4; i++) {
      final dx = (i - 1.5) * 18.0;
      particles.add(
        MascotParticle(
          id: '${now.microsecondsSinceEpoch}_heart_$i',
          type: ParticleType.heart,
          startOffset: Offset(105.0 + (i * 12.0), 90.0),
          delta: Offset(dx, -45.0),
          scale: 0.8 + _random.nextDouble() * 0.3,
          duration: const Duration(milliseconds: 1000),
          color: const Color(0xFFF4707F),
        ),
      );
    }
    notifyListeners();
  }

  /// 3. Wobble: side to side playful tilt
  void playWobble() {
    _startAction(MascotAnimationType.wobble, const Duration(milliseconds: 700), () {
      mouthVariant = MouthVariant.big;
      eyeVariant = EyeVariant.normal;
      _playSfx(MascotAudioHaptic.playSqueak);
      say('Wobble wobble!');
    }, (progress) {
      // Tilts: 0 -> -9deg -> +9deg -> -6deg -> +5deg -> 0
      final wave = sin(progress * pi * 4) * (1.0 - progress);
      rigRotation = wave * (9.0 * pi / 180.0);
    });
  }

  /// 4. Hop: upward jump with shadow contraction
  void playHop({bool speak = true, bool withSound = true}) {
    _startAction(MascotAnimationType.hop, const Duration(milliseconds: 640), () {
      mouthVariant = MouthVariant.big;
      eyeVariant = EyeVariant.happy;
      if (withSound) _playSfx(MascotAudioHaptic.playBoing);
      if (speak) say('Boing!');
    }, (progress) {
      if (progress < 0.2) {
        // Anticipation squash
        final t = progress / 0.2;
        rigOffsetY = 2.0 * t;
        rigScaleX = 1.0 + (0.1 * t);
        rigScaleY = 1.0 - (0.12 * t);
      } else if (progress < 0.6) {
        // High jump peak (-32px)
        final t = (progress - 0.2) / 0.4;
        rigOffsetY = 2.0 - (34.0 * sin(t * pi / 2));
        rigScaleX = 0.92;
        rigScaleY = 1.10;
        shadowScale = 0.7;
      } else {
        // Landing and settling
        final t = (progress - 0.6) / 0.4;
        rigOffsetY = -32.0 * (1.0 - t);
        rigScaleX = 1.0 + (0.12 * (1.0 - t));
        rigScaleY = 1.0 - (0.12 * (1.0 - t));
        shadowScale = 0.7 + (0.3 * t);
      }
    });
  }

  /// 5. Shy: blushing cheeks with sweet tilt
  void playShy() {
    _startAction(MascotAnimationType.shy, const Duration(milliseconds: 1000), () {
      eyeVariant = EyeVariant.closed;
      mouthVariant = MouthVariant.soft;
      _playSfx(MascotAudioHaptic.playSqueak);
      say('Aw, shucks');
    }, (progress) {
      final t = sin(progress * pi);
      blushScale = 1.0 + (0.7 * t);
      rigRotation = -6.0 * (pi / 180.0) * t;
      rigScaleX = 1.0 - (0.03 * t);
      rigScaleY = 1.0 - (0.03 * t);
    });
  }

  /// 6. Wink: one eye winks, sparks fly
  void playWink() {
    _startAction(MascotAnimationType.wink, const Duration(milliseconds: 700), () {
      eyeVariant = EyeVariant.closed;
      mouthVariant = MouthVariant.big;
      _playSfx(MascotAudioHaptic.playCoin);
      say('Wink!');
      emitParticle(
        MascotParticle(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          type: ParticleType.spark,
          startOffset: const Offset(158, 106),
          delta: const Offset(14, -22),
          scale: 0.8,
          duration: const Duration(milliseconds: 700),
        ),
      );
    }, (progress) {
      rigRotation = 4.0 * (pi / 180.0) * sin(progress * pi);
    });
  }

  /// 7. Twirl: full horizontal 360-degree spin
  void playTwirl() {
    _startAction(MascotAnimationType.twirl, const Duration(milliseconds: 720), () {
      eyeVariant = EyeVariant.happy;
      mouthVariant = MouthVariant.big;
      _playSfx(MascotAudioHaptic.playWhee);
      say('Ta-da!');
    }, (progress) {
      rigScaleX = cos(progress * pi * 2);
      rigOffsetY = -18.0 * sin(progress * pi);
      shadowScale = 0.8;
    });
  }

  /// 8. Wave: friendly arm wave
  void playWave({String text = 'Hi there!'}) {
    _startAction(MascotAnimationType.wave, const Duration(milliseconds: 1300), () {
      mouthVariant = MouthVariant.big;
      eyeVariant = EyeVariant.happy;
      _playSfx(MascotAudioHaptic.playSqueak);
      say(text);
    }, (progress) {
      rigRotation = 2.0 * (pi / 180.0) * sin(progress * pi);
      final waveCycles = sin(progress * pi * 6);
      rightArmAngle = (-140.0 * pi / 180.0) + (waveCycles * (25.0 * pi / 180.0));
    });
  }

  /// 9. Backflip: full 360-degree aerial backflip loop
  void playBackflip({bool speak = true}) {
    _startAction(MascotAnimationType.backflip, const Duration(milliseconds: 950), () {
      mouthVariant = MouthVariant.big;
      eyeVariant = EyeVariant.happy;
      _playSfx(MascotAudioHaptic.playBoing);
      _actionTimers.add(Timer(const Duration(milliseconds: 300), () => _playSfx(MascotAudioHaptic.playWhee)));
      if (speak) say('Backflip!');
    }, (progress) {
      if (progress < 0.2) {
        // Squat
        rigOffsetY = 6.0 * (progress / 0.2);
        rigScaleX = 1.1;
        rigScaleY = 0.9;
      } else if (progress < 0.85) {
        // Full 360 backflip loop
        final t = (progress - 0.2) / 0.65;
        rigOffsetY = -72.0 * sin(t * pi);
        rigRotation = -2 * pi * t;
        shadowScale = 0.55;
      } else {
        // Landing squash
        final t = (progress - 0.85) / 0.15;
        rigOffsetY = 0;
        rigRotation = 0;
        rigScaleX = 1.0 + (0.14 * (1.0 - t));
        rigScaleY = 1.0 - (0.12 * (1.0 - t));
        shadowScale = 0.55 + (0.45 * t);
      }
    });
  }

  /// 10. Belly Coin: coin pops out of Notey's belly slot
  void playBellyCoin() {
    _startAction(MascotAnimationType.bellyCoin, const Duration(milliseconds: 1050), () {
      mouthVariant = MouthVariant.o;
      eyeVariant = EyeVariant.normal;
      _playSfx(MascotAudioHaptic.playCoin);
      say('Ting!');
      MascotGameService.addCoins(1);

      // Emit popping coin
      emitParticle(
        MascotParticle(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          type: ParticleType.coin,
          startOffset: const Offset(120, 152),
          delta: const Offset(18, -72),
          scale: 1.0,
          duration: const Duration(milliseconds: 1000),
        ),
      );

      // Burst of sparkles when coin reaches apex
      _actionTimers.add(Timer(const Duration(milliseconds: 450), () {
        emitBurst(center: const Offset(138, 80), count: 6, type: ParticleType.spark);
      }));
    }, (progress) {
      if (progress < 0.35) {
        rigScaleX = 1.08;
        rigScaleY = 0.90;
      } else {
        rigScaleX = 0.95 + (0.05 * progress);
        rigScaleY = 1.05 - (0.05 * progress);
      }
    });
  }

  /// 11. Dizzy: spinning spiral eyes and orbiting stars
  void playDizzy({bool fromShake = false}) {
    if (_isDisposed || !_isActive) return;
    _dizzyController.repeat();
    _startAction(MascotAnimationType.dizzy, const Duration(milliseconds: 1750), () {
      eyeVariant = EyeVariant.dizzy;
      mouthVariant = MouthVariant.o;
      _playSfx(MascotAudioHaptic.playDizzy);
      say(fromShake ? 'Whoa, shake it off…' : 'Whoa… dizzy…', duration: const Duration(milliseconds: 1400));

      // Orbiting stars around head
      for (int i = 0; i < 3; i++) {
        emitParticle(
          MascotParticle(
            id: 'orbit_$i',
            type: ParticleType.orbitStar,
            startOffset: Offset(120 + (cos(i * 2 * pi / 3) * 38), 64 + (sin(i * 2 * pi / 3) * 10)),
            delta: const Offset(0, -6),
            scale: 0.8,
            duration: const Duration(milliseconds: 1300),
          ),
        );
      }

      _actionTimers.add(Timer(const Duration(milliseconds: 1300), () {
        if (_isDisposed) return;
        eyeVariant = EyeVariant.normal;
        mouthVariant = MouthVariant.smile;
        say('Phew. I am fine!', duration: const Duration(milliseconds: 900));
      }));
    }, (progress) {
      rigRotation = sin(progress * pi * 8) * (8.0 * pi / 180.0) * (1.0 - progress);
      rigOffsetX = sin(progress * pi * 6) * 6.0 * (1.0 - progress);
    }, onComplete: () {
      _dizzyController.stop();
    });
  }

  /// 12. Hug: arms fold, breathing, continuous hearts
  void startHug() {
    if (_isDisposed || !_isActive) return;
    isActing = true;
    currentAnimation = MascotAnimationType.hug;
    eyeVariant = EyeVariant.happy;
    mouthVariant = MouthVariant.soft;
    _playSfx(MascotAudioHaptic.playSigh);
    say('Ahh… hugs.', duration: const Duration(milliseconds: 1800));

    leftArmAngle = -58.0 * pi / 180.0;
    rightArmAngle = 58.0 * pi / 180.0;
    rigScaleX = 1.07;
    rigScaleY = 0.94;

    _hugHeartTimer?.cancel();
    _hugHeartTimer = Timer.periodic(const Duration(milliseconds: 380), (_) {
      emitParticle(
        MascotParticle(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          type: ParticleType.heart,
          startOffset: Offset(96.0 + _random.nextDouble() * 48.0, 82.0),
          delta: Offset(-26.0 + _random.nextDouble() * 52.0, -48.0),
          scale: 0.6 + _random.nextDouble() * 0.3,
          duration: const Duration(milliseconds: 1100),
          color: _random.nextBool() ? const Color(0xFFF29C94) : const Color(0xFFE86F7B),
        ),
      );
    });
    notifyListeners();
  }

  void endHug() {
    if (currentAnimation != MascotAnimationType.hug) return;
    _hugHeartTimer?.cancel();

    _startAction(MascotAnimationType.hug, const Duration(milliseconds: 560), () {
      eyeVariant = EyeVariant.happy;
      mouthVariant = MouthVariant.big;
      leftArmAngle = 0;
      rightArmAngle = 0;
      emitBurst(center: const Offset(120, 96), count: 4, type: ParticleType.heart);
      say('Thanks, I needed that.', duration: const Duration(milliseconds: 1500));
    }, (progress) {
      rigOffsetY = -14.0 * sin(progress * pi);
      rigScaleX = 0.94 + (0.06 * progress);
      rigScaleY = 1.08 - (0.08 * progress);
    });
  }

  /// 13. Drag & Land (Interactive Heavyweight Luxury Physics)
  void startDrag() {
    if (_isDisposed || !_isActive) return;
    _landTimer?.cancel();
    isActing = true;
    currentAnimation = MascotAnimationType.drag;
    eyeVariant = EyeVariant.happy;
    mouthVariant = MouthVariant.soft;
    leftArmAngle = 18.0 * pi / 180.0;
    rightArmAngle = -18.0 * pi / 180.0;
    rigRotation = 0.0;
    rigOffsetX = 0.0;
    rigOffsetY = 0.0;
    leftFootAngle = 0.0;
    rightFootAngle = 0.0;
    leftFootY = 0.0;
    rightFootY = 0.0;
    _playSfx(MascotAudioHaptic.playBoing);
    notifyListeners();
  }

  void updateDrag(Offset delta) {
    if (currentAnimation != MascotAnimationType.drag) return;

    // Strict rule: Keep straight at all times during movement. No rotation!
    rigRotation = 0.0;
    rigOffsetX = 0.0;
    rigOffsetY = 0.0;
    leftFootAngle = 0.0;
    rightFootAngle = 0.0;
    leftFootY = 0.0;
    rightFootY = 0.0;

    notifyListeners();
  }

  void endDrag({bool speak = true}) {
    if (currentAnimation != MascotAnimationType.drag) return;

    _startAction(MascotAnimationType.land, const Duration(milliseconds: 380), () {
      eyeVariant = EyeVariant.normal;
      mouthVariant = MouthVariant.soft;
      leftArmAngle = 0;
      rightArmAngle = 0;
      leftFootY = 0;
      rightFootY = 0;
      leftFootAngle = 0;
      rightFootAngle = 0;
      rigRotation = 0;
      rigOffsetX = 0;
      rigOffsetY = 0;

      _landTimer?.cancel();
      _landTimer = Timer(const Duration(milliseconds: 140), () {
        if (_isDisposed || !_isActive) return;
        _playSfx(MascotAudioHaptic.playThud);
        if (speak) {
          say('Ready!', duration: const Duration(milliseconds: 1200));
        }
      });
    }, (progress) {
      // Luxury heavy landing settle: subtle, solid mass compression
      if (progress < 0.4) {
        final t = progress / 0.4;
        rigOffsetY = 2.0 * t;
        rigScaleX = 1.0 + (0.04 * sin(t * pi / 2));
        rigScaleY = 1.0 - (0.05 * sin(t * pi / 2));
        shadowScale = 0.95;
      } else {
        final t = (progress - 0.4) / 0.6;
        rigOffsetY = 2.0 * (1.0 - t);
        rigScaleX = 1.0 + (0.04 * (1.0 - t));
        rigScaleY = 1.0 - (0.05 * (1.0 - t));
        shadowScale = 0.95 + (0.05 * t);
      }
    });
  }

  /// 14. Scan Receipt: eats, chomps 3 times, burps sparkle
  void playScanReceipt({VoidCallback? onComplete}) {
    _startAction(MascotAnimationType.scanReceipt, const Duration(milliseconds: 2300), () {
      eyeVariant = EyeVariant.normal;
      mouthVariant = MouthVariant.chomp;

      // Floating receipt into mouth
      emitParticle(
        MascotParticle(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          type: ParticleType.receipt,
          startOffset: const Offset(120, 238),
          delta: const Offset(0, -98),
          scale: 1.0,
          duration: const Duration(milliseconds: 850),
        ),
      );

      // Chomp 1
      _actionTimers.add(Timer(const Duration(milliseconds: 800), () {
        if (_isDisposed || !_isActive) return;
        mouthVariant = MouthVariant.smile;
        _playSfx(MascotAudioHaptic.playChomp);
        rigScaleX = 1.06;
        rigScaleY = 0.94;
        notifyListeners();
      }));

      // Chomp 2
      _actionTimers.add(Timer(const Duration(milliseconds: 1000), () {
        if (_isDisposed || !_isActive) return;
        mouthVariant = MouthVariant.chomp;
        _playSfx(MascotAudioHaptic.playChomp);
        notifyListeners();
      }));

      // Chomp 3
      _actionTimers.add(Timer(const Duration(milliseconds: 1200), () {
        if (_isDisposed || !_isActive) return;
        mouthVariant = MouthVariant.smile;
        _playSfx(MascotAudioHaptic.playChomp);
        rigScaleX = 1.12;
        rigScaleY = 0.90;
        say('Mmm, receipt.', duration: const Duration(milliseconds: 900));
        notifyListeners();
      }));

      // Burp & Sparkle
      _actionTimers.add(Timer(const Duration(milliseconds: 1600), () {
        if (_isDisposed || !_isActive) return;
        eyeVariant = EyeVariant.happy;
        mouthVariant = MouthVariant.o;
        _playSfx(MascotAudioHaptic.playBurp);
        emitBurst(center: const Offset(120, 128), count: 6, type: ParticleType.spark);
        emitParticle(
          MascotParticle(
            id: 'burp_spark',
            type: ParticleType.spark,
            startOffset: const Offset(120, 124),
            delta: const Offset(0, -40),
            scale: 1.2,
            duration: const Duration(milliseconds: 900),
          ),
        );
        say('*burp*', duration: const Duration(milliseconds: 1100));
        if (onComplete != null) onComplete();
        notifyListeners();
      }));
    }, (progress) {});
  }

  /// 15. Celebrate: triple high jumps, confetti burst
  void playCelebrate({String message = 'All settled!'}) {
    _startAction(MascotAnimationType.celebrate, const Duration(milliseconds: 2200), () {
      eyeVariant = EyeVariant.happy;
      mouthVariant = MouthVariant.big;
      _playSfx(MascotAudioHaptic.playFanfare);
      say(message, duration: const Duration(milliseconds: 2200));

      // Burst 14 celebratory particles
      const types = [ParticleType.spark, ParticleType.heart, ParticleType.coin, ParticleType.spark];
      for (int i = 0; i < 14; i++) {
        _actionTimers.add(Timer(Duration(milliseconds: i * 80), () {
          emitParticle(
            MascotParticle(
              id: 'cel_$i',
              type: types[i % types.length],
              startOffset: Offset(90.0 + _random.nextDouble() * 60.0, 90.0),
              delta: Offset(-80.0 + _random.nextDouble() * 160.0, -70.0 - _random.nextDouble() * 30.0),
              scale: 0.7 + _random.nextDouble() * 0.4,
              rotation: (-90.0 + _random.nextDouble() * 180.0) * pi / 180.0,
              duration: const Duration(milliseconds: 1400),
            ),
          );
        }));
      }
    }, (progress) {
      // 3 rhythmic leaps
      final jump = sin(progress * pi * 6).abs();
      rigOffsetY = -36.0 * jump;
      rigRotation = sin(progress * pi * 6) * 4.0 * (pi / 180.0);
      rigScaleX = 1.0 - (0.06 * jump);
      rigScaleY = 1.0 + (0.10 * jump);
      shadowScale = 0.6 + (0.4 * (1.0 - jump));
    });
  }

  /// 16. Yawn: arms stretch upward, sleepy mouth
  void playYawn() {
    _startAction(MascotAnimationType.yawn, const Duration(milliseconds: 1550), () {
      eyeVariant = EyeVariant.closed;
      mouthVariant = MouthVariant.o;
      _playSfx(MascotAudioHaptic.playYawn);
    }, (progress) {
      final t = sin(progress * pi);
      leftArmAngle = 70.0 * (pi / 180.0) * t;
      rightArmAngle = -70.0 * (pi / 180.0) * t;
      rigScaleX = 1.0 + (0.03 * t);
      rigScaleY = 1.0 + (0.06 * t);
    });
  }

  /// 17. Look Around: curious head / eye glance
  void playLookAround() {
    _startAction(MascotAnimationType.lookAround, const Duration(milliseconds: 1400), () {}, (progress) {
      if (progress < 0.35) {
        eyeLookOffset = -6.0 * (progress / 0.35);
      } else if (progress < 0.7) {
        final t = (progress - 0.35) / 0.35;
        eyeLookOffset = -6.0 + (12.0 * t);
      } else {
        final t = (progress - 0.7) / 0.3;
        eyeLookOffset = 6.0 * (1.0 - t);
      }
    });
  }

  /// 18. Stretch: full body arch & bilateral arm stretch
  void playStretch() {
    _startAction(MascotAnimationType.stretch, const Duration(milliseconds: 1550), () {
      eyeVariant = EyeVariant.happy;
      mouthVariant = MouthVariant.big;
    }, (progress) {
      final t = sin(progress * pi);
      leftArmAngle = 155.0 * (pi / 180.0) * t;
      rightArmAngle = -155.0 * (pi / 180.0) * t;
      rigScaleX = 1.0 - (0.04 * t);
      rigScaleY = 1.0 + (0.08 * t);
    });
  }

  /// 19. Wave Idle: friendly autonomous wave
  void playWaveIdle() {
    playWave(text: 'Psst, hi!');
  }

  /// Helper to run an animated action cleanly
  void _startAction(
    MascotAnimationType type,
    Duration duration,
    VoidCallback onStart,
    void Function(double progress) onUpdate, {
    VoidCallback? onComplete,
  }) {
    if (_isDisposed || !_isActive) return;
    isActing = true;
    currentAnimation = type;
    onStart();

    _actionController.reset();
    _actionController.duration = duration;
    _actionCurved = CurvedAnimation(parent: _actionController, curve: Curves.easeInOut);

    void listener() {
      if (_isDisposed || !_isActive) return;
      onUpdate(_actionCurved!.value);
      notifyListeners();
    }

    _actionCurved!.addListener(listener);

    _actionController.forward().then((_) {
      if (_isDisposed) return;
      _actionCurved!.removeListener(listener);
      if (!_isActive) return;
      if (onComplete != null) onComplete();
      _resetToMood();
    });
  }

  void startIdleLoop() {
    if (_isDisposed || !_isActive || !_animate || !_enableIdleAntics) return;
    _idleTimer?.cancel();
    final isSleepy = mood == MascotMood.sleepy;
    // Cadence:
    // When sleepy (nighttime / relaxed): Calm, relaxed cadence with slow breathing.
    // Idle actions happen once every 24 to 38 seconds instead of rapid-fire 4.5 to 8 seconds.
    // In daytime / energetic mode: Spaced every 16 to 28 seconds.
    final delay = isSleepy
        ? (15000 + _random.nextInt(10000))
        : (10000 + _random.nextInt(10000));

    _idleTimer = Timer(Duration(milliseconds: delay), () {
      if (_isDisposed || !_isActive || !_enableIdleAntics) return;
      final idleEnabled = MascotSettingsService.idleAnticsEnabled && settings.idleAnticsEnabled;
      if (idleEnabled && !isActing) {
        if (isSleepy) {
          // Nighttime: rotates calmly between a relaxed yawn, a sleepy stretch, and look around
          final sleepyChoices = [playYawn, playStretch, playLookAround];
          sleepyChoices[_random.nextInt(sleepyChoices.length)]();
        } else {
          final choices = [playLookAround, playWaveIdle, playStretch, playYawn];
          choices[_random.nextInt(choices.length)]();
        }
      }
      if (!_isDisposed && _isActive && _animate && _enableIdleAntics) {
        startIdleLoop();
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _blinkTimer?.cancel();
    _idleTimer?.cancel();
    _bubbleTimer?.cancel();
    _hugHeartTimer?.cancel();
    _landTimer?.cancel();
    for (final t in _actionTimers) {
      t.cancel();
    }
    _actionTimers.clear();
    _ambientController.dispose();
    _blinkController.dispose();
    _dizzyController.dispose();
    _actionController.dispose();
    super.dispose();
  }
}
