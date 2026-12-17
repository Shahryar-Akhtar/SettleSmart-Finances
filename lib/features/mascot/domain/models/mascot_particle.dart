import 'dart:math';
import 'package:flutter/material.dart';

enum ParticleType {
  spark,
  heart,
  coin,
  receipt,
  orbitStar,
}

class MascotParticle {
  final String id;
  final ParticleType type;
  final Offset startOffset;
  final Offset delta;
  final double scale;
  final double rotation;
  final Duration duration;
  final Color? color;
  final DateTime createdAt;

  MascotParticle({
    required this.id,
    required this.type,
    required this.startOffset,
    this.delta = const Offset(0, -40),
    this.scale = 1.0,
    this.rotation = 0.0,
    this.duration = const Duration(milliseconds: 900),
    this.color,
  }) : createdAt = DateTime.now();

  double progress(DateTime now) {
    final elapsed = now.difference(createdAt).inMilliseconds;
    final total = duration.inMilliseconds;
    if (total == 0) return 1.0;
    return (elapsed / total).clamp(0.0, 1.0);
  }

  bool isDone(DateTime now) => progress(now) >= 1.0;

  static List<MascotParticle> burst({
    required Offset center,
    int count = 6,
    ParticleType type = ParticleType.spark,
    Color? color,
    Duration duration = const Duration(milliseconds: 750),
  }) {
    final random = Random();
    final list = <MascotParticle>[];
    for (int i = 0; i < count; i++) {
      final angle = (2 * pi * i / count) + (random.nextDouble() * 0.5);
      final dist = 24.0 + random.nextDouble() * 20.0;
      list.add(
        MascotParticle(
          id: '${DateTime.now().microsecondsSinceEpoch}_$i',
          type: type,
          startOffset: center,
          delta: Offset(cos(angle) * dist, sin(angle) * dist),
          scale: 0.5 + random.nextDouble() * 0.4,
          rotation: (random.nextDouble() - 0.5) * pi,
          duration: duration,
          color: color,
        ),
      );
    }
    return list;
  }
}
