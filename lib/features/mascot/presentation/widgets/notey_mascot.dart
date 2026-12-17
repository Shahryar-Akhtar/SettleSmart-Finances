import 'package:flutter/material.dart';
import '../../core/mascot_settings_service.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';
import '../../domain/models/mascot_settings.dart';
import '../controllers/notey_animation_controller.dart';
import '../painters/notey_vector_painter.dart';
import '../painters/mascot_particle_painter.dart';
import 'mascot_gesture_recognizer.dart';
import 'mascot_speech_bubble.dart';

class NoteyMascot extends StatefulWidget {
  final NoteyAnimationController? controller;
  final MascotMood mood;
  final MascotOutfit? _outfit;
  MascotOutfit get outfit => _outfit ?? (controller?.outfit ?? MascotSettingsService.outfit);
  final MascotSettings settings;
  final double size;
  final bool interactive;
  final bool animate;
  final bool showSpeechBubble;
  final VoidCallback? onCustomTap;

  // ignore: prefer_initializing_formals
  const NoteyMascot({
    super.key,
    this.controller,
    this.mood = MascotMood.happy,
    MascotOutfit? outfit,
    this.settings = const MascotSettings(),
    this.size = 240.0,
    this.interactive = true,
    this.animate = true,
    this.showSpeechBubble = true,
    this.onCustomTap,
    // ignore: prefer_initializing_formals
  }) : _outfit = outfit;

  @override
  State<NoteyMascot> createState() => _NoteyMascotState();
}

class _NoteyMascotState extends State<NoteyMascot> with TickerProviderStateMixin {
  late NoteyAnimationController _controller;
  bool _internalController = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      if (widget.mood != _controller.mood) {
        _controller.setMood(widget.mood);
      }
      if (widget._outfit != null && widget._outfit != _controller.outfit) {
        _controller.setOutfit(widget._outfit!);
      }
      if (widget.settings != _controller.settings) {
        _controller.setSettings(widget.settings);
      }
    } else {
      _controller = NoteyAnimationController(
        vsync: this,
        animate: widget.animate,
      );
      _internalController = true;
      _controller.setMood(widget.mood);
      final effectiveOutfit = widget._outfit ?? MascotSettingsService.outfit;
      _controller.setOutfit(effectiveOutfit);
      _controller.setSettings(widget.settings);

      if (widget._outfit == null) {
        MascotSettingsService.outfitNotifier.addListener(_onGlobalOutfitChanged);
      }
    }
  }

  void _onGlobalOutfitChanged() {
    if (mounted && widget._outfit == null) {
      _controller.setOutfit(MascotSettingsService.outfit);
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant NoteyMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood) {
      _controller.setMood(widget.mood);
    }
    if (widget._outfit != null && oldWidget._outfit != widget._outfit) {
      _controller.setOutfit(widget._outfit!);
    } else if (widget._outfit == null && oldWidget._outfit != null) {
      _controller.setOutfit(MascotSettingsService.outfit);
    }
    if (oldWidget.settings != widget.settings) {
      _controller.setSettings(widget.settings);
    }
  }

  @override
  void dispose() {
    if (_internalController) {
      MascotSettingsService.outfitNotifier.removeListener(_onGlobalOutfitChanged);
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final height = widget.size * (270.0 / 240.0);

        final Widget mascotContent = SizedBox(
          width: widget.size,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Character Vector Paint
              Transform.translate(
                offset: Offset(_controller.rigOffsetX, _controller.rigOffsetY),
                child: Transform.rotate(
                  angle: _controller.rigRotation,
                  child: Transform.scale(
                    scaleX: _controller.rigScaleX,
                    scaleY: _controller.rigScaleY,
                    child: CustomPaint(
                      size: Size(widget.size, height),
                      painter: NoteyVectorPainter(
                        mood: _controller.mood,
                        eyeVariant: _controller.eyeVariant,
                        mouthVariant: _controller.mouthVariant,
                        outfit: _controller.outfit,
                        blinkProgress: _controller.blinkProgress,
                        bobOffset: _controller.bobOffset,
                        shadowScale: _controller.shadowScale,
                        leftArmAngle: _controller.leftArmAngle,
                        rightArmAngle: _controller.rightArmAngle,
                        leftFootY: _controller.leftFootY,
                        rightFootY: _controller.rightFootY,
                        leftFootAngle: _controller.leftFootAngle,
                        rightFootAngle: _controller.rightFootAngle,
                        blushScale: _controller.blushScale,
                        sweatOffset: _controller.sweatOffset,
                        eyeLookOffset: _controller.eyeLookOffset,
                        headStarTwinkle: _controller.headStarTwinkle,
                        dizzySpinAngle: _controller.dizzySpinAngle,
                        hugArmProgress: _controller.hugArmProgress,
                      ),
                    ),
                  ),
                ),
              ),

              // Floating Particles Overlay
              Positioned.fill(
                child: CustomPaint(
                  painter: MascotParticlePainter(
                    particles: _controller.particles,
                    now: DateTime.now(),
                  ),
                ),
              ),

              // Speech Bubble at top
              if (widget.showSpeechBubble)
                Positioned(
                  top: 0,
                  child: MascotSpeechBubble(
                    text: _controller.bubbleText,
                    visible: _controller.bubbleVisible,
                  ),
                ),
            ],
          ),
        );

        if (!widget.interactive) {
          return mascotContent;
        }

        return RawGestureDetector(
          gestures: {
            MascotCompanionGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<MascotCompanionGestureRecognizer>(
              () => MascotCompanionGestureRecognizer(),
              (MascotCompanionGestureRecognizer instance) {
                instance
                  ..onHoldStart = _controller.startHug
                  ..onHoldEnd = _controller.endHug
                  ..onDragStart = (_) {
                    _controller.startDrag();
                  }
                  ..onDragUpdate = (_, Offset delta) {
                    _controller.updateDrag(delta);
                  }
                  ..onDragEnd = (_) {
                    _controller.endDrag();
                  }
                  ..onTap = (Offset localPos) {
                    if (widget.onCustomTap != null) {
                      widget.onCustomTap!();
                    } else {
                      final scale = widget.size / 240.0;
                      final relX = localPos.dx / scale;
                      final relY = localPos.dy / scale;
                      final isBelly = (relX >= 86 && relX <= 154) && (relY >= 145 && relY <= 180);
                      _controller.handleTap(isBelly: isBelly);
                    }
                  };
              },
            ),
          },
          child: mascotContent,
        );
      },
    );
  }
}
