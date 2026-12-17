// SettleSmart logo animation: a banknote tears in two and settles into the logo.
//
// Pure Flutter (no packages). Drop this file into lib/ and use:
//
//   SettleSmartLogoAnimation(
//     size: 160,
//     background: SettleSmartLogoBackground.appGreen, // or .light / .dark
//     onCompleted: () { /* e.g. go to the next onboarding step */ },
//   )
//
// Timeline (seconds, same as the SVG version):
//   0.0 - 0.5  whole note fades in (holds as one note until 1.0)
//   1.0 - 1.9  note splits, halves tilt apart with a small overshoot,
//              right half fades from ivory to gold
//   1.7 - 2.2  spark pops in; animation stops on the final logo
//
// Set `animate: false` to show the finished logo with no animation.

import 'dart:math' as math;
import 'package:flutter/material.dart';

enum SettleSmartLogoBackground { light, dark, appGreen }

class _Palette {
  const _Palette({
    required this.leftBody,
    required this.leftInk,
    required this.rightInk,
    required this.rightBody,
    required this.rightBodyInk,
    required this.spark,
  });
  final Color leftBody; // left half body
  final Color leftInk; // left half details
  final Color rightInk; // details on the gold right half
  final Color rightBody; // right half body BEFORE it turns gold
  final Color rightBodyInk; // details on that starting right half
  final Color spark;

  static const _ivory = Color(0xFFF5EFE0);

  static const dark = _Palette(
    leftBody: _ivory,
    leftInk: Color(0xFF08201C),
    rightInk: Color(0xFF08201C),
    rightBody: _ivory,
    rightBodyInk: Color(0xFF08201C),
    spark: _ivory,
  );
  static const light = _Palette(
    leftBody: Color(0xFF0F3B33),
    leftInk: _ivory,
    rightInk: Color(0xFF0B2A24),
    rightBody: Color(0xFF0F3B33),
    rightBodyInk: _ivory,
    spark: Color(0xFF0F3B33),
  );
  static const appGreen = _Palette(
    leftBody: _ivory,
    leftInk: Color(0xFF04302A),
    rightInk: Color(0xFF04302A),
    rightBody: _ivory,
    rightBodyInk: Color(0xFF04302A),
    spark: _ivory,
  );

  static _Palette of(SettleSmartLogoBackground b) {
    switch (b) {
      case SettleSmartLogoBackground.light:
        return light;
      case SettleSmartLogoBackground.dark:
        return dark;
      case SettleSmartLogoBackground.appGreen:
        return appGreen;
    }
  }
}

// ---- timing ---------------------------------------------------------------
const double _total = 2.2;
const double _fadeDur = 0.5;
const double _splitStart = 1.0;
const double _splitDur = 0.9;
const double _goldDur = 0.54; // 60% of the split
const double _sparkStart = 1.7;
const double _sparkFadeDur = 0.2;
const double _sparkDur = 0.5;

const Cubic _ease1 = Cubic(0.2, 0.0, 0.2, 1.0);
const Cubic _ease2 = Cubic(0.4, 0.0, 0.2, 1.0);

double _p(double t, double start, double dur) =>
    ((t - start) / dur).clamp(0.0, 1.0).toDouble();

/// 0 -> [peak] (at [knee]) -> 1, matching the SVG keyTimes/keySplines.
double _overshoot(double u, double peak, double knee) {
  if (u <= knee) return peak * _ease1.transform(u / knee);
  return peak + (1 - peak) * _ease2.transform((u - knee) / (1 - knee));
}

// ---- widget ---------------------------------------------------------------
class SettleSmartLogoAnimation extends StatefulWidget {
  const SettleSmartLogoAnimation({
    super.key,
    this.size = 200,
    this.background = SettleSmartLogoBackground.appGreen,
    this.animate = true,
    this.autoPlay = true,
    this.onCompleted,
  });

  final double size;
  final SettleSmartLogoBackground background;
  final bool animate; // false = show the final logo only
  final bool autoPlay; // false = wait until replay() is called
  final VoidCallback? onCompleted;

  @override
  State<SettleSmartLogoAnimation> createState() =>
      SettleSmartLogoAnimationState();
}

class SettleSmartLogoAnimationState extends State<SettleSmartLogoAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (_total * 1000).round()),
    );
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onCompleted?.call();
    });
    if (!widget.animate) {
      _c.value = 1.0;
    } else if (widget.autoPlay) {
      _c.forward();
    }
  }

  /// Play again from the start (use with a GlobalKey if you need it).
  void replay() => _c.forward(from: 0);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _Palette.of(widget.background);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _LogoPainter(_c.value * _total, palette),
      ),
    );
  }
}

// ---- painter --------------------------------------------------------------
class _LogoPainter extends CustomPainter {
  _LogoPainter(this.t, this.palette);
  final double t; // seconds
  final _Palette palette;

  static const _ivory = Color(0xFFF5EFE0);
  static const _goldColors = [
    Color(0xFFF6DFA4),
    Color(0xFFCFA44E),
    Color(0xFF9C7430),
  ];
  static const _layerBounds = Rect.fromLTWH(-60, -60, 360, 360);

  Shader _gold(Rect r) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _goldColors,
        stops: [0.0, 0.5, 1.0],
      ).createShader(r);

  @override
  void paint(Canvas canvas, Size size) {
    // The design lives in a 240x240 space; the visible area is 20,13 -> 220,213.
    canvas.save();
    canvas.scale(size.width / 200, size.height / 200);
    canvas.translate(-20, -13);

    final fade = _p(t, 0, _fadeDur);
    final u = _p(t, _splitStart, _splitDur);
    final p = _overshoot(u, 1.08, 0.7);
    final gold = _p(t, _splitStart, _goldDur);

    // Whole group fades in.
    canvas.saveLayer(
        _layerBounds, Paint()..color = Color.fromRGBO(255, 255, 255, fade));

    if (t < _splitStart) {
      // One complete note (no clipping, so there is no seam).
      _note(canvas,
          body: palette.leftBody, ink: palette.leftInk, oval: null);
    } else {
      // The cut line opens linearly while the halves move.
      final xt = 126 - 3 * u; // top edge of the cut
      final xb = 117 - 3 * u; // bottom edge of the cut
      final leftClip = Path()
        ..moveTo(0, 0)
        ..lineTo(xt, 0)
        ..lineTo(xb, 240)
        ..lineTo(0, 240)
        ..close();
      final rightClip = Path()
        ..moveTo(240, 0)
        ..lineTo(126 + 3 * u, 0)
        ..lineTo(117 + 3 * u, 240)
        ..lineTo(240, 240)
        ..close();
      // (the right clip's x values are 126 + 3u and 117 + 3u)

      // Left half: moves (-8, 4), rotates -12 degrees.
      _half(canvas, leftClip, -8 * p, 4 * p, -12 * p, () {
        _note(canvas,
            body: palette.leftBody, ink: palette.leftInk, oval: null);
      });

      // Right half: moves (8, -4), rotates 12 degrees, ivory -> gold.
      _half(canvas, rightClip, 8 * p, -4 * p, 12 * p, () {
        _note(canvas,
            body: palette.rightBody, ink: palette.rightBodyInk, oval: null);
        if (gold > 0) {
          canvas.saveLayer(_layerBounds,
              Paint()..color = Color.fromRGBO(255, 255, 255, gold));
          _note(canvas, body: null, ink: palette.rightInk, oval: _ivory);
          canvas.restore();
        }
      });
    }
    canvas.restore(); // fade layer

    _spark(canvas);
    canvas.restore();
  }

  void _half(Canvas c, Path clip, double dx, double dy, double deg,
      VoidCallback draw) {
    c.save();
    c.clipPath(clip, doAntiAlias: true);
    c.translate(dx, dy);
    c.translate(120, 123);
    c.rotate(deg * math.pi / 180);
    c.translate(-120, -123);
    draw();
    c.restore();
  }

  /// Draws one full banknote. A null [body] or [oval] means "use the gold gradient".
  void _note(Canvas c,
      {required Color? body, required Color ink, required Color? oval}) {
    // Body
    final bodyRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(40, 78, 160, 90), const Radius.circular(10));
    final bodyPaint = Paint();
    if (body == null) {
      bodyPaint.shader = _gold(bodyRect.outerRect);
    } else {
      bodyPaint.color = body;
    }
    c.drawRRect(bodyRect, bodyPaint);

    final soft = ink.withAlpha(166); // 65%
    final dot = ink.withAlpha(204); // 80%

    // Inner border
    c.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(49, 87, 142, 72), const Radius.circular(6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = soft,
    );

    // Corner dots
    final dotPaint = Paint()..color = dot;
    for (final o in const [
      Offset(62, 104),
      Offset(178, 104),
      Offset(62, 142),
      Offset(178, 142),
    ]) {
      c.drawCircle(o, 4, dotPaint);
    }

    // Engraved lines
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = soft;
    for (final y in const [114.0, 123.0, 132.0]) {
      c.drawLine(Offset(74, y), Offset(92, y), linePaint);
      c.drawLine(Offset(148, y), Offset(166, y), linePaint);
    }

    // Portrait oval
    final ovalRect =
        Rect.fromCenter(center: const Offset(120, 123), width: 44, height: 54);
    final ovalFill = Paint();
    if (oval == null) {
      ovalFill.shader = _gold(ovalRect);
    } else {
      ovalFill.color = oval;
    }
    c.drawOval(ovalRect, ovalFill);
    c.drawOval(
      ovalRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = ink,
    );

    // Head and shoulders
    final inkFill = Paint()..color = ink;
    c.drawCircle(const Offset(120, 116), 7, inkFill);
    c.drawPath(
      Path()
        ..moveTo(105, 142)
        ..quadraticBezierTo(120, 124, 135, 142)
        ..close(),
      inkFill,
    );
  }

  void _spark(Canvas c) {
    final fade = _p(t, _sparkStart, _sparkFadeDur);
    final u = _p(t, _sparkStart, _sparkDur);
    final s = _overshoot(u, 1.3, 0.6);
    if (fade <= 0 || s <= 0.001) return;

    c.save();
    c.translate(120, 49);
    c.scale(s);
    final path = Path()
      ..moveTo(0, -13)
      ..quadraticBezierTo(1, -1, 13, 0)
      ..quadraticBezierTo(1, 1, 0, 13)
      ..quadraticBezierTo(-1, 1, -13, 0)
      ..quadraticBezierTo(-1, -1, 0, -13)
      ..close();
    c.drawPath(path, Paint()..color = palette.spark.withAlpha((255 * fade).round()));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) =>
      old.t != t || old.palette != palette;
}
