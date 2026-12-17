import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/router/route_observer.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';
import '../../core/mascot_audio_haptic.dart';
import '../../core/mascot_dialogue_engine.dart';
import '../../core/mascot_feature_flag.dart';
import '../../core/mascot_session_manager.dart';
import '../../core/mascot_streak_service.dart';
import '../../core/mascot_settings_service.dart';
import '../controllers/notey_animation_controller.dart';
import '../../domain/models/mascot_particle.dart';
import '../../core/mascot_button_hug_service.dart';
import '../../core/mascot_shake_detector.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';
import 'mascot_gesture_recognizer.dart';
import 'mascot_speech_bubble.dart';
import 'notey_mascot.dart';

/// Stack that allows hit-testing on positioned children anywhere on the screen.
class OverflowHitTestStack extends Stack {
  const OverflowHitTestStack({
    super.key,
    super.alignment = Alignment.topLeft,
    super.fit = StackFit.loose,
    super.clipBehavior = Clip.none,
    super.children = const <Widget>[],
  });

  @override
  RenderStack createRenderObject(BuildContext context) {
    return _RenderOverflowHitTestStack(
      alignment: alignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      fit: fit,
      clipBehavior: clipBehavior,
    );
  }
}

class _RenderOverflowHitTestStack extends RenderStack {
  _RenderOverflowHitTestStack({
    super.alignment,
    super.textDirection,
    super.fit,
    super.clipBehavior,
  });

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (hitTestChildren(result, position: position) || hitTestSelf(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// Freely movable Mascot Companion.
/// - Starts at the RIGHT MIDDLE of the Smart Budget card (never obscuring budget numbers).
/// - Positioned at the top level of the screen's Stack so it is ALWAYS above every card.
/// - The edges and corners of the phone screen act as physical walls (clamped boundaries).
/// - Streak badge & message are HIDDEN while interacting, and only revealed when interaction ends.
/// - Single tap: hops cleanly, lands, reveals streak and delivers budget dialogue.
/// - Double tap: 360° airborne backflip!
class MascotMovableCompanion extends StatefulWidget {
  final Widget? child;
  final GlobalKey? anchorKey;
  final ScrollController? scrollController;
  final BudgetData? budgetData;
  final double spentToday;
  final String? currencySymbol;
  final double mascotSize;
  final bool enableButtonHug;
  final bool isSurfaceActive;
  final bool? isGuest;

  const MascotMovableCompanion({
    super.key,
    this.child,
    this.anchorKey,
    this.scrollController,
    this.budgetData,
    this.spentToday = 0.0,
    this.currencySymbol,
    this.mascotSize = 100.0,
    this.enableButtonHug = false,
    this.isSurfaceActive = true,
    this.isGuest,
  });

  @override
  State<MascotMovableCompanion> createState() => _MascotMovableCompanionState();
}

class _MascotMovableCompanionState extends State<MascotMovableCompanion>
    with TickerProviderStateMixin, WidgetsBindingObserver, RouteAware {
  late final NoteyAnimationController _controller;
  Offset? _position;
  Offset? _dragTouchOffset;
  Offset? _targetPosition;
  bool _hasUserDragged = false;
  bool _isInteracting = false;
  final List<DateTime> _tapTimestamps = [];
  List<String> _dialogues = [];
  int _dialogueIndex = 0;
  Timer? _initialSpeechTimer;
  Timer? _doneInteractingTimer;
  VoidCallback? _scrollListener;
  String? _lastCurrencySymbol;
  late final AnimationController _leapSqueezeController;
  Timer? _restingCuddleTimer;
  Timer? _cuddleHeartTimer;
  bool _isNearButton = false;
  bool _isHugging = false;
  bool _burstSpawned = false;
  final Set<int> _heartMilestones = {};
  double _cuddleTime = 0.0;
  Offset? _hugFromPos;
  Offset? _hugTargetPos;
  ModalRoute<dynamic>? _subscribedRoute;
  bool _isRouteCurrent = true;
  bool _isAppForeground = true;
  bool _isTickerEnabled = true;
  bool _isSurfaceEffectivelyActive = false;
  bool _hasDeliveredInitialSpeech = false;
  bool _resolvedIsGuest = false;

  double get _mascotHeight => widget.mascotSize * (270.0 / 240.0);

  bool get _shouldBeActive =>
      MascotFeatureFlag.isEnabled &&
      widget.isSurfaceActive &&
      _isRouteCurrent &&
      _isAppForeground &&
      _isTickerEnabled;

  bool _resolveIsGuest(BuildContext context, {required bool listen}) {
    if (widget.isGuest != null) return widget.isGuest!;
    try {
      final authState = listen
          ? context.watch<AuthBloc>().state
          : context.read<AuthBloc>().state;
      return authState is! Authenticated;
    } catch (_) {
      return MascotSessionManager.isGuestMode;
    }
  }

  String _resolveCurrencySymbol() {
    if (widget.currencySymbol != null && widget.currencySymbol!.isNotEmpty) {
      return widget.currencySymbol!;
    }
    try {
      return context.currencyFormatter.currencySymbol;
    } catch (_) {
      return MascotDialogueEngine.resolveDefaultCurrencySymbol();
    }
  }

  void _startShakeListener() {
    MascotShakeService.startListening(
      owner: this,
      onShake: () {
        if (mounted && _isSurfaceEffectivelyActive && !_isInteracting) {
          _doneInteractingTimer?.cancel();
          _controller.hideBubble();
          setState(() {
            _isInteracting = true;
          });
          HapticFeedback.heavyImpact();
          _controller.playDizzy(fromShake: true);
          _onInteractionEnd(
            delay: const Duration(milliseconds: 1800),
            message: 'Whoa, shake it off… 💫',
          );
        }
      },
    );
  }

  void _updateSurfaceActiveState() {
    final nextActive = _shouldBeActive;
    if (nextActive == _isSurfaceEffectivelyActive) return;
    _isSurfaceEffectivelyActive = nextActive;

    if (nextActive) {
      MascotAudioHaptic.registerActiveSurface(this);
      _controller.setActive(true);
      _startShakeListener();
      if (!_hasDeliveredInitialSpeech) {
        _initialSpeechTimer?.cancel();
        _initialSpeechTimer = Timer(const Duration(milliseconds: 900), () {
          if (mounted &&
              _isSurfaceEffectivelyActive &&
              _dialogues.isNotEmpty &&
              !_isInteracting) {
            _hasDeliveredInitialSpeech = true;
            _controller.say(
              _dialogues.first,
              duration: const Duration(seconds: 4),
            );
          }
        });
      }
    } else {
      _initialSpeechTimer?.cancel();
      _doneInteractingTimer?.cancel();
      _restingCuddleTimer?.cancel();
      _cuddleHeartTimer?.cancel();
      if (_leapSqueezeController.isAnimating) {
        _leapSqueezeController.stop();
      }
      MascotShakeService.stopListening(owner: this);
      MascotButtonHugService.releaseHug();
      _isHugging = false;
      _isNearButton = false;
      _isInteracting = false;
      _controller.setHugArmProgress(0.0);
      _controller.setActive(false);
      MascotAudioHaptic.unregisterActiveSurface(this);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextGuest = _resolveIsGuest(context, listen: true);
    if (nextGuest != _resolvedIsGuest) {
      _resolvedIsGuest = nextGuest;
      _syncOutfit();
      _syncAtmosphere();
      if (!_resolvedIsGuest) {
        MascotStreakService.recordAppVisit();
      }
    }
    final cur = _resolveCurrencySymbol();
    if (_lastCurrencySymbol != cur) {
      _lastCurrencySymbol = cur;
      _syncAtmosphere();
    }
    _isTickerEnabled = TickerMode.valuesOf(context).enabled;
    final route = ModalRoute.of(context);
    if (route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        appRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      if (route != null) {
        appRouteObserver.subscribe(this, route);
      }
    }
    if (route != null) {
      _isRouteCurrent = route.isCurrent;
    }
    _updateSurfaceActiveState();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _isAppForeground =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _resolvedIsGuest = _resolveIsGuest(context, listen: false);

    _controller = NoteyAnimationController(vsync: this);
    _controller.setActive(false);
    _controller.setOutfit(
      _resolvedIsGuest ? const MascotOutfit() : MascotSettingsService.outfit,
    );
    _syncAtmosphere();
    _leapSqueezeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..addListener(_onLeapSqueezeTick)
     ..addStatusListener((status) {
       if (status == AnimationStatus.completed) {
         _startRestingCuddle();
       }
     });
    if (!_resolvedIsGuest) {
      MascotStreakService.recordAppVisit();
    }
    MascotSettingsService.moodBudgetNotifier.addListener(_syncAtmosphere);
    MascotSettingsService.outfitNotifier.addListener(_syncOutfit);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _alignToAnchorCard();
      }
    });

    if (widget.scrollController != null) {
      _scrollListener = () {
        if (!_hasUserDragged && mounted) {
          _alignToAnchorCard();
        }
      };
      widget.scrollController!.addListener(_scrollListener!);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppForeground = state == AppLifecycleState.resumed;
    _updateSurfaceActiveState();
  }

  @override
  void didPush() {
    _isRouteCurrent = true;
    _updateSurfaceActiveState();
  }

  @override
  void didPopNext() {
    _isRouteCurrent = true;
    _updateSurfaceActiveState();
  }

  @override
  void didPushNext() {
    _isRouteCurrent = false;
    _updateSurfaceActiveState();
  }

  @override
  void didPop() {
    _isRouteCurrent = false;
    _updateSurfaceActiveState();
  }

  @override
  void didUpdateWidget(covariant MascotMovableCompanion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isGuest != widget.isGuest) {
      final nextGuest = _resolveIsGuest(context, listen: false);
      if (nextGuest != _resolvedIsGuest) {
        _resolvedIsGuest = nextGuest;
        _syncOutfit();
        _syncAtmosphere();
        if (!_resolvedIsGuest) {
          MascotStreakService.recordAppVisit();
        }
      }
    }
    if (oldWidget.isSurfaceActive != widget.isSurfaceActive) {
      _updateSurfaceActiveState();
    }
    if (oldWidget.budgetData != widget.budgetData ||
        oldWidget.spentToday != widget.spentToday ||
        oldWidget.currencySymbol != widget.currencySymbol) {
      _syncAtmosphere();
    }
    if (oldWidget.anchorKey != widget.anchorKey && !_hasUserDragged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _alignToAnchorCard();
      });
    }
    if (oldWidget.scrollController != widget.scrollController) {
      if (_scrollListener != null) {
        oldWidget.scrollController?.removeListener(_scrollListener!);
      }
      if (widget.scrollController != null) {
        _scrollListener = () {
          if (!_hasUserDragged && mounted) {
            _alignToAnchorCard();
          }
        };
        widget.scrollController!.addListener(_scrollListener!);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appRouteObserver.unsubscribe(this);
    MascotSettingsService.moodBudgetNotifier.removeListener(_syncAtmosphere);
    MascotSettingsService.outfitNotifier.removeListener(_syncOutfit);
    if (_scrollListener != null && widget.scrollController != null) {
      widget.scrollController!.removeListener(_scrollListener!);
    }
    _initialSpeechTimer?.cancel();
    _doneInteractingTimer?.cancel();
    _leapSqueezeController.dispose();
    _restingCuddleTimer?.cancel();
    _cuddleHeartTimer?.cancel();
    MascotShakeService.stopListening(owner: this);
    MascotAudioHaptic.unregisterActiveSurface(this);
    MascotButtonHugService.releaseHug();
    _controller.dispose();
    super.dispose();
  }

  void _syncOutfit() {
    if (mounted) {
      _controller.setOutfit(
        _resolvedIsGuest ? const MascotOutfit() : MascotSettingsService.outfit,
      );
      setState(() {});
    }
  }

  void _syncAtmosphere() {
    final now = DateTime.now();
    final isNight = now.hour >= 21 || now.hour < 6;
    final mood = MascotSettingsService.moodFollowsBudget
        ? MascotDialogueEngine.determineMood(
            budgetData: widget.budgetData,
            spentToday: widget.spentToday,
            isGuest: _resolvedIsGuest,
          )
        : (isNight ? MascotMood.sleepy : MascotMood.happy);
    _controller.setMood(mood);

    final streak = _resolvedIsGuest ? 0 : MascotStreakService.streakNotifier.value;
    _dialogues = MascotDialogueEngine.generateDialogues(
      budgetData: widget.budgetData,
      currencySymbol: _resolveCurrencySymbol(),
      spentToday: widget.spentToday,
      streakDays: streak,
      isGuest: _resolvedIsGuest,
    );
    _dialogueIndex = 0;
  }

  Rect? _getDashboardButtonRect() {
    if (!widget.enableButtonHug) return null;
    final ctx = TourRegistry.dashboardTabKey.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;

    final stackBox = context.findAncestorRenderObjectOfType<RenderStack>();
    if (stackBox == null || !stackBox.hasSize || !stackBox.attached) return null;

    try {
      final buttonGlobalPos = box.localToGlobal(Offset.zero);
      final buttonLocalPos = stackBox.globalToLocal(buttonGlobalPos);
      return buttonLocalPos & box.size;
    } catch (_) {
      return null;
    }
  }

  Offset? _getDashboardButtonTarget() {
    final btnRect = _getDashboardButtonRect();
    if (btnRect == null) return null;

    // Notey's center sits slightly above the top edge of the pill (btnRect.top - 10), matching prototype
    return Offset(
      btnRect.center.dx - (widget.mascotSize / 2.0),
      btnRect.top - 10.0 - (_mascotHeight / 2.0),
    );
  }

  double _calculateMinY(double topPadding) {
    final stackBox = context.findAncestorRenderObjectOfType<RenderStack>();
    if (stackBox != null && stackBox.hasSize) {
      try {
        final stackOrigin = stackBox.localToGlobal(Offset.zero);
        return max(6.0, topPadding + 6.0 - stackOrigin.dy);
      } catch (_) {}
    }
    return 6.0;
  }

  double _calculateMaxY({
    required double screenHeight,
    required double bottomPadding,
    Rect? btnRect,
    Offset? btnTarget,
    double? targetX,
  }) {
    if (widget.enableButtonHug && btnRect != null) {
      // The floating bottom nav bar capsule starts ~8px above the button pill.
      // Notey should stop just above the bottom nav bar before touching it.
      final navBarTop = btnRect.top - 8.0;
      final freeRoamMaxY = navBarTop - _mascotHeight - 6.0;

      // If dragging horizontally near the dashboard button to hug it,
      // allow Notey to reach the drop zone and hug target.
      if (btnTarget != null && targetX != null) {
        final distToBtnX = (targetX + (widget.mascotSize / 2.0) - btnRect.center.dx).abs();
        if (distToBtnX < 130.0) {
          return max(freeRoamMaxY, btnTarget.dy + 8.0);
        }
      }
      return freeRoamMaxY;
    }

    final stackBox = context.findAncestorRenderObjectOfType<RenderStack>();
    final stackHeight = stackBox != null && stackBox.hasSize
        ? stackBox.size.height
        : (screenHeight - bottomPadding);
    final bottomMargin = bottomPadding > 0 ? bottomPadding + 8.0 : 16.0;
    return max(0.0, stackHeight - bottomMargin - _mascotHeight);
  }

  void _startLeapAndSqueeze({required Offset fromPos, required Offset targetPos}) {
    _hugFromPos = fromPos;
    _hugTargetPos = targetPos;
    _isHugging = true;
    _isInteracting = true;
    _doneInteractingTimer?.cancel();
    _controller.hideBubble();
    _burstSpawned = false;
    _heartMilestones.clear();

    _leapSqueezeController.stop();
    _leapSqueezeController.duration = const Duration(milliseconds: 1900);
    _leapSqueezeController.forward(from: 0.0);
  }

  void _onLeapSqueezeTick() {
    if (!mounted || _hugFromPos == null || _hugTargetPos == null) return;
    final tm = _leapSqueezeController.value * 1.9;

    if (tm < 0.55) {
      final u = (tm / 0.55).clamp(0.0, 1.0);
      final e = Curves.easeInOutCubic.transform(u);
      final x = _hugFromPos!.dx + (_hugTargetPos!.dx - _hugFromPos!.dx) * e;
      final y = _hugFromPos!.dy + (_hugTargetPos!.dy - _hugFromPos!.dy) * e - (78.0 * 4.0 * u * (1.0 - u));
      final s = sin(u * pi);
      setState(() {
        _position = Offset(x, y);
      });
      _controller.rigScaleY = 1.0 + 0.14 * s;
      _controller.rigScaleX = 1.0 - 0.10 * s;
      _controller.eyeVariant = EyeVariant.happy;
      _controller.mouthVariant = MouthVariant.big;
      final armUp = 1.0 - u;
      _controller.leftArmAngle = (75.0 * (pi / 180.0)) * armUp;
      _controller.rightArmAngle = (-75.0 * (pi / 180.0)) * armUp;
      _controller.setHugArmProgress(0.0);
      MascotButtonHugService.updateHug(
        isHugging: true,
        capScaleX: 1.0,
        capScaleY: 1.0,
        capGlow: 0.0,
        armProgress: 0.0,
      );
    } else if (tm < 1.0) {
      setState(() {
        _position = _hugTargetPos;
      });
      final lt = tm - 0.55;
      if (lt < 0.45) {
        final q = -0.22 * exp(-lt * 9.0) * cos(lt * 26.0);
        _controller.rigScaleY = 1.0 + q;
        _controller.rigScaleX = 1.0 - q * 0.7;
      }
      if (tm >= 0.6 && !_burstSpawned) {
        _burstSpawned = true;
        HapticFeedback.mediumImpact();
        MascotAudioHaptic.playBoing();
        _spawnGlitterBurst();
      }
      final armProgress = Curves.easeOutBack.transform(((tm - 0.6) / 0.4).clamp(0.0, 1.0));
      _controller.setHugArmProgress(armProgress);
      final glow = 0.25 * ((tm - 0.6) / 0.4).clamp(0.0, 1.0);
      MascotButtonHugService.updateHug(
        isHugging: true,
        capScaleX: 1.0,
        capScaleY: 1.0,
        capGlow: glow,
        armProgress: armProgress,
      );
    } else {
      setState(() {
        _position = _hugTargetPos;
      });
      final w = (tm - 1.0) * 2.0 * pi / 0.4;
      final q = -0.11 * sin(w).abs();
      _controller.rigScaleY = 1.0 + q;
      _controller.rigScaleX = 1.0 - q * 0.8;

      final capScaleX = 1.0 + 0.05 * sin(w).abs();
      final capScaleY = 1.0 - 0.10 * sin(w).abs();
      final capGlow = 0.5 * sin(w).abs();

      _controller.setHugArmProgress(1.0);
      MascotButtonHugService.updateHug(
        isHugging: true,
        capScaleX: capScaleX,
        capScaleY: capScaleY,
        capGlow: capGlow,
        armProgress: 1.0,
      );

      const milestones = [1.0, 1.2, 1.4, 1.65];
      for (int i = 0; i < milestones.length; i++) {
        if (tm >= milestones[i] && !_heartMilestones.contains(i)) {
          _heartMilestones.add(i);
          HapticFeedback.lightImpact();
          _spawnHeartParticle();
        }
      }
    }
  }

  void _startRestingCuddle() {
    if (!mounted || !_isHugging || !_isSurfaceEffectivelyActive) return;
    _controller.say('Ahh… hugs! ❤️', duration: const Duration(seconds: 4));

    _cuddleTime = 0.0;
    _restingCuddleTimer?.cancel();
    _restingCuddleTimer = Timer.periodic(const Duration(milliseconds: 32), (_) {
      if (!mounted || !_isHugging || !_isSurfaceEffectivelyActive) {
        _restingCuddleTimer?.cancel();
        return;
      }
      _cuddleTime += 0.032;
      final rot = sin(_cuddleTime * 2.0) * (3.0 * pi / 180.0);
      final sy = 1.0 + sin(_cuddleTime * 2.2) * 0.012;
      final glow = 0.25 + 0.1 * sin(_cuddleTime * 3.0);

      _controller.rigRotation = rot;
      _controller.rigScaleY = sy;
      _controller.rigScaleX = 1.0;
      _controller.setHugArmProgress(1.0);

      MascotButtonHugService.updateHug(
        isHugging: true,
        capScaleX: 1.0,
        capScaleY: 1.0,
        capGlow: glow,
        armProgress: 1.0,
      );
    });

    _cuddleHeartTimer?.cancel();
    _cuddleHeartTimer = Timer.periodic(const Duration(milliseconds: 1600), (_) {
      if (!mounted || !_isHugging || !_isSurfaceEffectivelyActive) {
        _cuddleHeartTimer?.cancel();
        return;
      }
      _spawnHeartParticle();
    });
  }

  void _spawnGlitterBurst() {
    _controller.emitBurst(
      center: Offset(widget.mascotSize / 2.0, _mascotHeight * 0.65),
      count: 8,
      type: ParticleType.spark,
      color: const Color(0xFFF6DFA4),
    );
  }

  void _spawnHeartParticle() {
    final random = Random();
    final dx = -24.0 + random.nextDouble() * 48.0;
    _controller.emitParticle(
      MascotParticle(
        id: '',
        type: ParticleType.heart,
        startOffset: Offset(widget.mascotSize / 2.0 + (random.nextDouble() - 0.5) * 30.0, _mascotHeight * 0.5),
        delta: Offset(dx, -56.0 - random.nextDouble() * 24.0),
        scale: 0.7 + random.nextDouble() * 0.4,
        duration: const Duration(milliseconds: 1400),
        color: const Color(0xFFF4707F),
      ),
    );
  }

  String _getNextDialogue() {
    if (_dialogues.isEmpty) return 'Smart financial discipline! ✨';
    _dialogueIndex = (_dialogueIndex + 1) % _dialogues.length;
    return _dialogues[_dialogueIndex];
  }

  /// Triggered when the user has finished interacting (landed after drag, hop, or backflip).
  void _onInteractionEnd({required Duration delay, String? message}) {
    _doneInteractingTimer?.cancel();
    _doneInteractingTimer = Timer(delay, () {
      if (!mounted || !_isSurfaceEffectivelyActive) return;
      setState(() {
        _isInteracting = false;
      });
      if (message != null && message.isNotEmpty) {
        _controller.say(message, duration: const Duration(seconds: 4));
      }
    });
  }

  /// Positions Notey at the RIGHT MIDDLE of the Smart Budget card.
  void _alignToAnchorCard() {
    if (_hasUserDragged) return;

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;
    final topPadding = mediaQuery.padding.top;
    final bottomPadding = mediaQuery.padding.bottom;

    const minX = 8.0;
    final maxX = screenWidth - widget.mascotSize - 8.0;
    final minY = _calculateMinY(topPadding);
    final btnRect = _getDashboardButtonRect();
    final maxY = _calculateMaxY(
      screenHeight: screenHeight,
      bottomPadding: bottomPadding,
      btnRect: btnRect,
    );

    Offset targetPos;

    final anchorContext = widget.anchorKey?.currentContext;
    if (anchorContext != null) {
      final cardBox = anchorContext.findRenderObject() as RenderBox?;
      final stackBox = context.findAncestorRenderObjectOfType<RenderStack>();
      if (cardBox != null && cardBox.hasSize) {
        final cardOffset = stackBox != null
            ? cardBox.localToGlobal(Offset.zero, ancestor: stackBox)
            : cardBox.localToGlobal(Offset.zero);
        final cardSize = cardBox.size;

        // Position on the right side of the card, vertically centered
        final targetX = cardOffset.dx + cardSize.width - widget.mascotSize - 18.0;
        final targetY = cardOffset.dy + (cardSize.height - _mascotHeight) / 2.0 - 4.0;
        targetPos = Offset(targetX, targetY);
      } else {
        targetPos = Offset(screenWidth - widget.mascotSize - 28.0, 130.0);
      }
    } else {
      // Fallback default position: right-middle of standard hero card area
      targetPos = Offset(screenWidth - widget.mascotSize - 28.0, 130.0);
    }

    final clamped = Offset(
      targetPos.dx.clamp(minX, maxX),
      targetPos.dy.clamp(minY, maxY),
    );

    if (_position != clamped) {
      setState(() {
        _position = clamped;
      });
    }
  }

  void _onHoldStart() {
    if (_isHugging) return;
    _doneInteractingTimer?.cancel();
    _controller.hideBubble();
    setState(() {
      _isInteracting = true;
    });
    HapticFeedback.mediumImpact();
    _controller.startHug();
  }

  void _onHoldEnd() {
    if (_controller.currentAnimation == MascotAnimationType.hug) {
      HapticFeedback.lightImpact();
      _controller.endHug();
      _onInteractionEnd(
        delay: const Duration(milliseconds: 650),
        message: 'Thanks, I needed that! ❤️',
      );
    }
  }

  void _onDragStart(Offset globalPos) {
    if (_isHugging) {
      _leapSqueezeController.stop();
      _restingCuddleTimer?.cancel();
      _cuddleHeartTimer?.cancel();
      _controller.rigRotation = 0.0;
      _controller.rigScaleX = 1.0;
      _controller.rigScaleY = 1.0;
      _controller.leftArmAngle = 0.0;
      _controller.rightArmAngle = 0.0;
      _controller.setHugArmProgress(0.0);
      MascotButtonHugService.releaseHug();
      _isHugging = false;
    }
    _hasUserDragged = true;
    _doneInteractingTimer?.cancel();
    _controller.hideBubble();
    setState(() {
      _isInteracting = true;
    });

    final mediaQuery = MediaQuery.of(context);
    final currentPos = _position ?? Offset(
      mediaQuery.size.width - widget.mascotSize - 28.0,
      130.0,
    );
    _dragTouchOffset = globalPos - currentPos;
    _targetPosition = currentPos;

    _controller.startDrag();
  }

  void _onDragUpdate(Offset globalPos, Offset delta) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;
    final topPadding = mediaQuery.padding.top;
    final bottomPadding = mediaQuery.padding.bottom;

    final btnRect = _getDashboardButtonRect();
    final btnTarget = _getDashboardButtonTarget();

    const minX = 8.0;
    final maxX = screenWidth - widget.mascotSize - 8.0;
    final minY = _calculateMinY(topPadding);

    final touchOffset = _dragTouchOffset ?? Offset(widget.mascotSize / 2, _mascotHeight / 2);
    final rawTargetX = globalPos.dx - touchOffset.dx;
    final rawTargetY = globalPos.dy - touchOffset.dy;

    final targetX = rawTargetX.clamp(minX, maxX);
    final maxY = _calculateMaxY(
      screenHeight: screenHeight,
      bottomPadding: bottomPadding,
      btnRect: btnRect,
      btnTarget: btnTarget,
      targetX: targetX,
    );
    final targetY = rawTargetY.clamp(minY, maxY);
    _targetPosition = Offset(targetX, targetY);

    final currentPos = _position ?? _targetPosition!;

    final smoothedX = currentPos.dx + (targetX - currentPos.dx) * 0.42;
    final smoothedY = currentPos.dy + (targetY - currentPos.dy) * 0.42;
    final newPos = Offset(smoothedX.clamp(minX, maxX), smoothedY.clamp(minY, maxY));

    setState(() {
      _position = newPos;
    });

    // Proximity detection to Dashboard pill:
    if (btnRect != null) {
      final mascotCenter = Offset(
        newPos.dx + (widget.mascotSize / 2.0),
        newPos.dy + (_mascotHeight / 2.0),
      );
      final dist = (mascotCenter - btnRect.center).distance;

      if (dist < 150.0) {
        _isNearButton = true;
        final factor = (1.0 - (dist / 150.0)).clamp(0.0, 1.0);
        MascotButtonHugService.updateNear(isNear: true, nearFactor: factor);

        // Notey anticipates: happy eyes, big open mouth, arms raised up anticipating the hug
        _controller.eyeVariant = EyeVariant.happy;
        _controller.mouthVariant = MouthVariant.big;
        _controller.leftArmAngle = (75.0 * (pi / 180.0)) * factor;
        _controller.rightArmAngle = (-75.0 * (pi / 180.0)) * factor;
      } else {
        if (_isNearButton) {
          _isNearButton = false;
          MascotButtonHugService.updateNear(isNear: false);
          _controller.leftArmAngle = 0.0;
          _controller.rightArmAngle = 0.0;
        }
      }
    }

    _controller.updateDrag(delta);
  }

  void _onDragEnd(Offset globalPos) {
    final btnRect = _getDashboardButtonRect();
    final btnTarget = _getDashboardButtonTarget();
    final currentPos = _position ?? _targetPosition ?? Offset.zero;

    if (_isNearButton && btnTarget != null && btnRect != null) {
      final mascotCenter = Offset(
        currentPos.dx + (widget.mascotSize / 2.0),
        currentPos.dy + (_mascotHeight / 2.0),
      );
      final dist = (mascotCenter - btnRect.center).distance;

      if (dist < 135.0) {
        // Trigger Leap and Squeeze hug animation!
        _isNearButton = false;
        MascotButtonHugService.updateNear(isNear: false);
        _controller.endDrag(speak: false);
        _startLeapAndSqueeze(fromPos: currentPos, targetPos: btnTarget);
        return;
      }
    }

    // Normal landing:
    if (_isNearButton) {
      _isNearButton = false;
      MascotButtonHugService.updateNear(isNear: false);
      _controller.leftArmAngle = 0.0;
      _controller.rightArmAngle = 0.0;
    }

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;
    final topPadding = mediaQuery.padding.top;
    final bottomPadding = mediaQuery.padding.bottom;

    const minX = 8.0;
    final maxX = screenWidth - widget.mascotSize - 8.0;
    final minY = _calculateMinY(topPadding);
    final finalTargetX = (_targetPosition?.dx ?? currentPos.dx).clamp(minX, maxX);
    final maxY = _calculateMaxY(
      screenHeight: screenHeight,
      bottomPadding: bottomPadding,
      btnRect: btnRect,
      btnTarget: btnTarget,
      targetX: finalTargetX,
    );

    // Heavy inertia: settle firmly into the final clamped target position
    final finalPos = _targetPosition ?? _position ?? Offset(screenWidth - widget.mascotSize - 28.0, 130.0);
    setState(() {
      _position = Offset(finalPos.dx.clamp(minX, maxX), finalPos.dy.clamp(minY, maxY));
    });

    _controller.endDrag(speak: false);
    final landingDialogue = _getNextDialogue();
    _onInteractionEnd(
      delay: const Duration(milliseconds: 380),
      message: landingDialogue,
    );
  }

  void _onMascotTap(Offset localPos) {
    if (_isHugging) {
      _controller.say('Ahh… hugs! ❤️', duration: const Duration(seconds: 2));
      _spawnHeartParticle();
      return;
    }

    final scale = widget.mascotSize / 240.0;
    final relX = localPos.dx / scale;
    final relY = localPos.dy / scale;
    // Belly slot in 240x270 coordinates: x ~ 86..154, y ~ 145..180
    final isBelly = (relX >= 86 && relX <= 154) && (relY >= 145 && relY <= 180);

    final now = DateTime.now();
    _tapTimestamps.removeWhere((t) => now.difference(t).inMilliseconds > 1300);
    _tapTimestamps.add(now);
    final count = _tapTimestamps.length;

    // 1. Tap Five Times Fast -> Dizzy with spinning stars!
    if (count >= 5) {
      _tapTimestamps.clear();
      _doneInteractingTimer?.cancel();
      _controller.hideBubble();
      setState(() {
        _isInteracting = true;
      });
      HapticFeedback.heavyImpact();
      _controller.playDizzy();
      _onInteractionEnd(
        delay: const Duration(milliseconds: 1800),
        message: 'Whoa… dizzy… 💫',
      );
      return;
    }

    // 2. Double Tap -> 360° Aerial Backflip!
    if (count == 2 && now.difference(_tapTimestamps[0]).inMilliseconds < 500) {
      _doneInteractingTimer?.cancel();
      _controller.hideBubble();
      setState(() {
        _isInteracting = true;
      });
      HapticFeedback.mediumImpact();
      _controller.playBackflip(speak: false);

      const backflipQuotes = [
        'Ta-da! 360° flip! 🤸',
        'Stuck the landing! ✨',
        'Flexible budgeting in motion! 🏆',
        'High energy savings! 🚀',
      ];
      final quote = backflipQuotes[DateTime.now().millisecond % backflipQuotes.length];
      _onInteractionEnd(
        delay: const Duration(milliseconds: 980),
        message: quote,
      );
      return;
    }

    // 3. Tap his belly -> Coin pops out with a ting and a sparkle!
    if (isBelly) {
      _doneInteractingTimer?.cancel();
      _controller.hideBubble();
      setState(() {
        _isInteracting = true;
      });
      HapticFeedback.lightImpact();
      _controller.playBellyCoin();
      _onInteractionEnd(
        delay: const Duration(milliseconds: 1050),
        message: 'A shiny coin! ✨',
      );
      return;
    }

    // 4. Single Tap -> Rotating Tap Reaction (Giggle, Wobble, Hop, Shy, Wink, Twirl, Wave)
    _doneInteractingTimer?.cancel();
    _controller.hideBubble();
    setState(() {
      _isInteracting = true;
    });
    HapticFeedback.lightImpact();

    // Persist streak interaction (signed-in accounts only)
    if (!_resolvedIsGuest) {
      MascotStreakService.recordInteraction();
    }

    // Rotate through Giggle, Wobble, Hop, Shy, Wink, Twirl, Wave so it never gets boring!
    _controller.playTap();

    final speech = _getNextDialogue();
    _onInteractionEnd(
      delay: const Duration(milliseconds: 800),
      message: speech,
    );
  }

  Widget _buildMascot(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final mascotHeight = _mascotHeight;

    final pos = _position ?? Offset(screenWidth - widget.mascotSize - 28.0, 130.0);
    final isOnRightHalf = pos.dx > (screenWidth / 2);
    final isNearTop = pos.dy < 110.0;

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle(
          style: const TextStyle(
            decoration: TextDecoration.none,
            fontFamily: 'Inter',
          ),
          child: RawGestureDetector(
            gestures: {
              MascotCompanionGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<MascotCompanionGestureRecognizer>(
                () => MascotCompanionGestureRecognizer(),
                (MascotCompanionGestureRecognizer instance) {
                  instance
                    ..onHoldStart = _onHoldStart
                    ..onHoldEnd = _onHoldEnd
                    ..onDragStart = _onDragStart
                    ..onDragUpdate = _onDragUpdate
                    ..onDragEnd = _onDragEnd
                    ..onTap = _onMascotTap;
                },
              ),
            },
            child: SizedBox(
          width: widget.mascotSize,
          height: mascotHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // 1. Notey Character (Pure and unencumbered during interaction)
              NoteyMascot(
                controller: _controller,
                outfit: _resolvedIsGuest
                    ? const MascotOutfit()
                    : MascotSettingsService.outfit,
                size: widget.mascotSize,
                interactive: false,
                showSpeechBubble: false,
              ),

              // 2. Option C: Floating mini streak badge attached to Notey (top-right)
              // Only visible for signed-in accounts when NOT interacting with Notey
              if (!_resolvedIsGuest)
                Positioned(
                  top: 6,
                  right: 0,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    opacity: _isInteracting ? 0.0 : 1.0,
                    child: IgnorePointer(
                      ignoring: _isInteracting,
                      child: ValueListenableBuilder<int>(
                        valueListenable: MascotStreakService.streakNotifier,
                        builder: (context, streak, _) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF064E3B),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF34D399).withValues(alpha: 0.75),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  '🔥',
                                  style: TextStyle(
                                    fontSize: 10,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                                const SizedBox(width: 2.5),
                                Text(
                                  '$streak',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF6EE7B7),
                                    letterSpacing: 0.2,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),

              // 3. Floating Speech Bubble (Placed ABOVE Notey's head)
              // Only visible when the user is NOT interacting with Notey
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  final bool showBubble = (!_isInteracting || _isHugging) &&
                      _controller.bubbleVisible &&
                      _controller.bubbleText.isNotEmpty;

                  return Positioned(
                    bottom: isNearTop ? null : mascotHeight + 4.0,
                    top: isNearTop ? mascotHeight + 4.0 : null,
                    right: isOnRightHalf ? 0 : null,
                    left: isOnRightHalf ? null : 0,
                    child: MascotSpeechBubble(
                      text: _controller.bubbleText,
                      visible: showBubble,
                      pointDirection: isNearTop
                          ? BubblePointDirection.up
                          : BubblePointDirection.down,
                      alignRight: isOnRightHalf,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }

  @override
  Widget build(BuildContext context) {
    if (!MascotFeatureFlag.isEnabled) {
      return widget.child ?? const SizedBox.shrink();
    }

    if (widget.child != null) {
      return OverflowHitTestStack(
        children: [
          widget.child!,
          _buildMascot(context),
        ],
      );
    }

    return _buildMascot(context);
  }
}
