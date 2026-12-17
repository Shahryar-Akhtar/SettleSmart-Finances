import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/models/mascot_pose.dart';
import 'gemmy_mascot.dart';
import 'notey_mascot.dart';
import 'twins_mascot.dart';

enum MascotStageLayout {
  noteyOnly,
  twinsOnly,
  gemmyOnly,
  duoNoteyAndTwins,
}

/// A stage widget that presents the mascots with spring-loaded entrance animations,
/// seamless cross-fades between characters, and interactive tactile tap reactions.
///
/// Tapping a mascot triggers a delightful double-bounce squish with haptic feedback
/// and a temporary celebratory pose before returning to the chapter's configured pose.
class MascotStage extends StatefulWidget {
  final MascotStageLayout layout;
  final NoteyPose noteyPose;
  final TwinsPose twinsPose;
  final GemmyPose gemmyPose;
  final bool isTopPosition;
  final double? size;

  const MascotStage({
    super.key,
    this.layout = MascotStageLayout.noteyOnly,
    this.noteyPose = NoteyPose.idle,
    this.twinsPose = TwinsPose.idle,
    this.gemmyPose = GemmyPose.idle,
    this.isTopPosition = false,
    this.size,
  });

  @override
  State<MascotStage> createState() => _MascotStageState();
}

class _MascotStageState extends State<MascotStage>
    with TickerProviderStateMixin {
  late final AnimationController _popController;
  late final Animation<double> _scaleAnimation;
  late final Animation<Offset> _slideAnimation;

  // Bouncy tap animation controller — plays a double-bounce squish on tap
  late final AnimationController _bounceController;
  late final Animation<double> _bounceAnimation;

  // Local temporary pose override on user tap
  NoteyPose? _tapNoteyPose;
  TwinsPose? _tapTwinsPose;
  GemmyPose? _tapGemmyPose;
  Timer? _tapTimer;

  @override
  void initState() {
    super.initState();

    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    // Elastic pop-in curve
    _scaleAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _popController, curve: Curves.easeOutBack),
    );

    // Slide up from bottom
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _popController, curve: Curves.easeOutCubic),
    );

    // Bouncy double-squish: fast elastic spring on tap
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _bounceAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.88), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 0.88, end: 1.08), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 1.08, end: 0.95), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.95, end: 1.0), weight: 40),
    ]).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeOutCubic),
    );

    _popController.forward();
  }

  @override
  void didUpdateWidget(covariant MascotStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout != widget.layout) {
      _popController.forward(from: 0.2);
    }
  }

  @override
  void dispose() {
    _tapTimer?.cancel();
    _popController.dispose();
    _bounceController.dispose();
    super.dispose();
  }

  void _onTapNotey() {
    HapticFeedback.mediumImpact();
    _bounceController.forward(from: 0.0);
    _tapTimer?.cancel();
    setState(() => _tapNoteyPose = NoteyPose.throwMoney);
    _tapTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _tapNoteyPose = null);
    });
  }

  void _onTapTwins() {
    HapticFeedback.mediumImpact();
    _bounceController.forward(from: 0.0);
    _tapTimer?.cancel();
    setState(() => _tapTwinsPose = TwinsPose.coinJuggle);
    _tapTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _tapTwinsPose = null);
    });
  }

  void _onTapGemmy() {
    HapticFeedback.mediumImpact();
    _bounceController.forward(from: 0.0);
    _tapTimer?.cancel();
    setState(() => _tapGemmyPose = GemmyPose.gemShower);
    _tapTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _tapGemmyPose = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeNoteyPose = _tapNoteyPose ?? widget.noteyPose;
    final activeTwinsPose = _tapTwinsPose ?? widget.twinsPose;
    final activeGemmyPose = _tapGemmyPose ?? widget.gemmyPose;

    return SlideTransition(
      position: _slideAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: AnimatedBuilder(
          animation: _bounceAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _bounceAnimation.value,
              child: child,
            );
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _buildLayout(activeNoteyPose, activeTwinsPose, activeGemmyPose),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(NoteyPose noteyPose, TwinsPose twinsPose, GemmyPose gemmyPose) {
    final baseSize = widget.size;
    final noteySize = baseSize ?? 140.0;
    final twinsSize = baseSize != null ? (baseSize * 1.15).roundToDouble() : 165.0;
    final gemmySize = baseSize != null ? (baseSize * 0.95).roundToDouble() : 130.0;
    final duoNoteySize = baseSize != null ? (baseSize * 0.90).roundToDouble() : 130.0;
    final duoTwinsSize = baseSize != null ? (baseSize * 1.08).roundToDouble() : 155.0;

    switch (widget.layout) {
      case MascotStageLayout.noteyOnly:
        return KeyedSubtree(
          key: const ValueKey('notey_only'),
          child: NoteyMascot(
            size: noteySize,
            pose: noteyPose,
            onTap: _onTapNotey,
          ),
        );

      case MascotStageLayout.twinsOnly:
        return KeyedSubtree(
          key: const ValueKey('twins_only'),
          child: TwinsMascot(
            size: twinsSize,
            pose: twinsPose,
            onTap: _onTapTwins,
          ),
        );

      case MascotStageLayout.gemmyOnly:
        return KeyedSubtree(
          key: const ValueKey('gemmy_only'),
          child: GemmyMascot(
            size: gemmySize,
            pose: gemmyPose,
            onTap: _onTapGemmy,
          ),
        );

      case MascotStageLayout.duoNoteyAndTwins:
        return KeyedSubtree(
          key: const ValueKey('duo_mascots'),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              NoteyMascot(
                size: duoNoteySize,
                pose: noteyPose,
                onTap: _onTapNotey,
              ),
              const SizedBox(width: 8),
              TwinsMascot(
                size: duoTwinsSize,
                pose: twinsPose,
                onTap: _onTapTwins,
              ),
            ],
          ),
        );
    }
  }
}
