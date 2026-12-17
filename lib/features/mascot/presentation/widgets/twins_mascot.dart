import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_particle.dart';
import '../../core/mascot_audio_haptic.dart';
import '../painters/twins_vector_painter.dart';
import '../painters/mascot_particle_painter.dart';

class TwinsMascot extends StatefulWidget {
  final double size;
  final bool interactive;
  final VoidCallback? onHugComplete;

  const TwinsMascot({
    super.key,
    this.size = 220.0,
    this.interactive = true,
    this.onHugComplete,
  });

  @override
  State<TwinsMascot> createState() => TwinsMascotState();
}

class TwinsMascotState extends State<TwinsMascot> with TickerProviderStateMixin {
  EyeVariant eyeVariant = EyeVariant.normal;
  MouthVariant mouthVariant = MouthVariant.smile;
  double hugProgress = 0.0;
  double bobOffset = 0.0;
  double heartScale = 1.0;

  final List<MascotParticle> particles = [];
  Timer? _heartTimer;

  late final AnimationController _ambientController;
  late final AnimationController _hugController;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..addListener(() {
        final t = _ambientController.value;
        setState(() {
          bobOffset = -5.0 * sin(t * pi);
          heartScale = 1.0 + (0.15 * sin(t * pi * 2));
          final now = DateTime.now();
          particles.removeWhere((p) => p.isDone(now));
        });
      });
    _ambientController.repeat(reverse: true);

    _hugController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..addListener(() {
        setState(() {
          final p = _hugController.value;
          // Curve in and out
          hugProgress = sin(p * pi);
        });
      });
  }

  @override
  void dispose() {
    _heartTimer?.cancel();
    _ambientController.dispose();
    _hugController.dispose();
    super.dispose();
  }

  void hug({Duration duration = const Duration(milliseconds: 2000)}) {
    eyeVariant = EyeVariant.happy;
    mouthVariant = MouthVariant.big;
    MascotAudioHaptic.playSigh();

    _hugController.duration = duration;
    _hugController.forward(from: 0.0).then((_) {
      if (mounted) {
        setState(() {
          eyeVariant = EyeVariant.normal;
          mouthVariant = MouthVariant.smile;
          hugProgress = 0.0;
        });
        if (widget.onHugComplete != null) widget.onHugComplete!();
      }
    });

    // Floating heart emission
    _heartTimer?.cancel();
    int count = 0;
    _heartTimer = Timer.periodic(const Duration(milliseconds: 320), (timer) {
      count++;
      if (count > 5 || !mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        final rand = Random();
        particles.add(
          MascotParticle(
            id: '${DateTime.now().microsecondsSinceEpoch}',
            type: ParticleType.heart,
            startOffset: Offset(100.0 + rand.nextDouble() * 40.0, 92.0),
            delta: Offset(-22.0 + rand.nextDouble() * 44.0, -46.0),
            scale: 0.6 + rand.nextDouble() * 0.3,
            duration: const Duration(milliseconds: 1100),
            color: rand.nextBool() ? const Color(0xFFF29C94) : const Color(0xFFE86F7B),
          ),
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.size * (270.0 / 240.0);

    final Widget content = SizedBox(
      width: widget.size,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(widget.size, height),
            painter: TwinsVectorPainter(
              eyeVariant: eyeVariant,
              mouthVariant: mouthVariant,
              hugProgress: hugProgress,
              bobOffset: bobOffset,
              heartScale: heartScale,
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: MascotParticlePainter(
                particles: particles,
                now: DateTime.now(),
              ),
            ),
          ),
        ],
      ),
    );

    if (!widget.interactive) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => hug(),
      child: content,
    );
  }
}
