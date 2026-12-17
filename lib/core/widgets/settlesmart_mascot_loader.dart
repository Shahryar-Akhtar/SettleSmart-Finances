// SettleSmart mascot loader: Notey hops across gold pads, or Notey "poofs"
// into the Twins and back. Pure Flutter, no packages, no assets.
//
// 1) Drop this file into lib/ (for example lib/widgets/).
// 2) Use it anywhere you show a loading state:
//
//    // Hop (Notey hops across three pads, then does a backflip)
//    SettleSmartMascotLoader(
//      size: 140,
//      style: SettleSmartLoaderStyle.hop,
//      background: SettleSmartLoaderBackground.appGreen,
//    )
//
//    // Poof (Notey pops into the Twins, they hug, then merge back)
//    SettleSmartMascotLoader(style: SettleSmartLoaderStyle.poof)
//
//    // Full screen
//    Scaffold(body: Center(child: SettleSmartMascotLoader(size: 160)))
//
// Loop length: hop = 4.4 s, poof = 7.2 s. The animation is drawn with a single
// CustomPainter inside a RepaintBoundary, so it will not repaint your screen.

import 'dart:math' as math;
import 'package:flutter/material.dart';

enum SettleSmartLoaderStyle { hop, poof }

enum SettleSmartLoaderBackground { appGreen, dark, light }

class SettleSmartMascotLoader extends StatefulWidget {
  const SettleSmartMascotLoader({
    super.key,
    this.size = 140,
    this.style = SettleSmartLoaderStyle.hop,
    this.background = SettleSmartLoaderBackground.appGreen,
    this.isButton = false,
  });

  /// Dedicated constructor optimized for buttons with centered, prominent bounds
  const SettleSmartMascotLoader.button({
    super.key,
    this.size = 38,
    this.style = SettleSmartLoaderStyle.hop,
    this.background = SettleSmartLoaderBackground.appGreen,
  }) : isButton = true;

  final double size;
  final SettleSmartLoaderStyle style;
  final SettleSmartLoaderBackground background;
  final bool isButton;

  @override
  State<SettleSmartMascotLoader> createState() =>
      _SettleSmartMascotLoaderState();
}

class _SettleSmartMascotLoaderState extends State<SettleSmartMascotLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;

  double get _period => widget.style == SettleSmartLoaderStyle.hop ? 4.4 : 7.2;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (_period * 1000).round()),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant SettleSmartMascotLoader old) {
    super.didUpdateWidget(old);
    if (old.style != widget.style) {
      _c.duration = Duration(milliseconds: (_period * 1000).round());
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveIsButton = widget.isButton || widget.size <= 48;
    final paintSize = effectiveIsButton
        ? Size(widget.size * 1.5, widget.size)
        : Size.square(widget.size);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: paintSize,
          painter: _LoaderPainter(
            _c.value * _period,
            widget.style,
            widget.background,
            isButton: effectiveIsButton,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// math helpers
// ---------------------------------------------------------------------------
double _lerp(double a, double b, double t) => a + (b - a) * t;
double _seg(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0).toDouble();
double _cube(double x) => x * x * x;
double _eIO(double t) =>
    t < .5 ? 4 * t * t * t : 1 - _cube(-2 * t + 2) / 2;
double _eO(double t) => 1 - _cube(1 - t);
double _eOB(double t) {
  const c1 = 1.70158;
  const c3 = c1 + 1;
  final u = t - 1;
  return 1 + c3 * _cube(u) + c1 * u * u;
}

double _eEl(double t) {
  if (t <= 0) return 0;
  if (t >= 1) return 1;
  return math.pow(2, -10 * t).toDouble() *
          math.sin((t * 10 - .75) * (2 * math.pi) / 3) +
      1;
}

/// Eye blink factor (1 = open), every 4.2 s.
double _blink(double t) {
  final p = (t % 4.2) / 4.2;
  if (p < .9 || p > .99) return 1;
  if (p < .94) return 1 - 0.92 * ((p - .9) / .04);
  return .08 + 0.92 * ((p - .94) / .05);
}

// ---------------------------------------------------------------------------
// painter
// ---------------------------------------------------------------------------
class _LoaderPainter extends CustomPainter {
  _LoaderPainter(this.t, this.style, this.bg, {this.isButton = false});

  final double t; // seconds into the loop
  final SettleSmartLoaderStyle style;
  final SettleSmartLoaderBackground bg;
  final bool isButton;

  static const _ink = Color(0xFF0B2A24);
  static const _ivory = Color(0xFFF5EFE0);
  static const _feet = Color(0xFF0F3B33);
  static const _pink = Color(0xFFF29C94);
  static const _goldLight = Color(0xFFF6DFA4);
  static const _goldMid = Color(0xFFCFA44E);
  static const _padDark = Color(0xFF26564B);
  static const _goldColors = [
    Color(0xFFF6DFA4),
    Color(0xFFCFA44E),
    Color(0xFF9C7430),
  ];

  bool get _light => bg == SettleSmartLoaderBackground.light;

  Shader _gold(Rect r) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _goldColors,
        stops: [0.0, 0.5, 1.0],
      ).createShader(r);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (isButton) {
      canvas.translate(size.width / 2, size.height / 2);
      final s = math.min(size.width / 210, size.height / 160);
      canvas.scale(s, s);
      canvas.translate(-120, -127);
    } else {
      canvas.scale(size.width / 240, size.height / 240);
    }
    if (style == SettleSmartLoaderStyle.hop) {
      _hop(canvas);
    } else {
      _poofScene(canvas);
    }
    canvas.restore();
  }

  // ------------------------------------------------------------------ HOP
  void _hop(Canvas c) {
    const px = [52.0, 120.0, 188.0];
    const py = 198.0;
    const stand = py - 34;
    const s = 0.5;

    double x = px[0], y = stand, rot = 0, sx = 1, sy = 1, look = 0;
    List<int> lit = [0, 0, 0];

    double crouchAmount(double a, double b) {
      final v = _seg(t, a, b);
      return (v > 0 && v < 1) ? v : 0;
    }

    void land(double tl) {
      final dt = t - tl;
      if (dt >= 0 && dt < .6) {
        final q = -.22 * math.exp(-dt * 9) * math.cos(dt * 24);
        sy = 1 + q;
        sx = 1 - q * .7;
        y = stand + (1 - sy) * 30;
      }
    }

    double crouch = 0;
    if (t < .45) {
      x = px[0];
      crouch = crouchAmount(.18, .45);
      lit = [1, 0, 0];
    } else if (t < 1.15) {
      final p = _seg(t, .45, 1.15);
      x = _lerp(px[0], px[1], _eIO(p));
      y = stand - 52 * 4 * p * (1 - p);
      final k = math.sin(p * math.pi);
      sy = 1 + .13 * k;
      sx = 1 - .09 * k;
      look = 3;
      lit = [1, 0, 0];
    } else if (t < 1.7) {
      x = px[1];
      land(1.15);
      crouch = crouchAmount(1.45, 1.7);
      lit = [1, 1, 0];
    } else if (t < 2.4) {
      final p = _seg(t, 1.7, 2.4);
      x = _lerp(px[1], px[2], _eIO(p));
      y = stand - 52 * 4 * p * (1 - p);
      final k = math.sin(p * math.pi);
      sy = 1 + .13 * k;
      sx = 1 - .09 * k;
      look = 3;
      lit = [1, 1, 0];
    } else if (t < 2.95) {
      x = px[2];
      land(2.4);
      crouch = crouchAmount(2.7, 2.95);
      lit = [1, 1, 1];
    } else if (t < 3.9) {
      // backflip back to the first pad
      final p = _seg(t, 2.95, 3.9);
      x = _lerp(px[2], px[0], _eIO(p));
      y = stand - 84 * 4 * p * (1 - p) - 8 * math.sin(p * math.pi);
      rot = -360 * _eIO(p);
      look = -3;
      lit = [0, 0, 0];
    } else {
      x = px[0];
      land(3.9);
      lit = [1, 0, 0];
    }
    if (crouch > 0) {
      sy = 1 - .16 * crouch;
      sx = 1 + .1 * crouch;
      y = stand + (1 - sy) * 30;
    }

    // landing pulses per pad (time since each landing)
    final since = <double>[-9, -9, -9];
    void mark(double tl, int pad) {
      final dt = t - tl;
      since[pad] = (dt >= 0 && dt < .7) ? dt : -9;
    }

    mark(1.15, 1);
    mark(2.4, 2);
    mark(3.9, 0);

    // pads
    for (var i = 0; i < 3; i++) {
      final d = since[i];
      final pulse = d >= 0 ? math.max(0.0, 1 - d / .7) : 0.0;
      final glow = (lit[i] == 1 ? .35 : 0.0) + pulse * .5;
      if (glow > 0) {
        c.drawOval(
          Rect.fromCenter(
              center: Offset(px[i], py + 2),
              width: (26 + pulse * 10) * 2,
              height: 18),
          Paint()..color = _goldLight.withAlpha((255 * glow.clamp(0.0, 1.0)).round()),
        );
      }
      c.drawOval(
        Rect.fromCenter(center: Offset(px[i], py), width: 48, height: 16),
        Paint()..color = lit[i] == 1 ? _goldMid : _padDark,
      );
    }

    // Notey
    final arm = (t >= 2.95 && t < 3.9)
        ? math.sin(_seg(t, 2.95, 3.9) * math.pi) * 110
        : 0.0;
    c.save();
    c.translate(x, y);
    c.rotate(rot * math.pi / 180);
    c.scale(s * sx, s * sy);
    _notey(c, look: look, armL: arm, armR: -arm);
    c.restore();

    // landing poofs
    for (var i = 0; i < 3; i++) {
      final d = since[i];
      if (d >= 0) _poof(c, d / .6, px[i], py - 8, .5);
    }
  }

  // ----------------------------------------------------------------- POOF
  void _poofScene(Canvas c) {
    const cy = 146.0;

    // ground shadow
    c.drawOval(
      Rect.fromCenter(center: const Offset(120, 208), width: 120, height: 14),
      Paint()..color = Colors.black.withAlpha(_light ? 36 : 76),
    );

    // Notey (visible 0-2.0 and 5.3-7.2)
    if (t < 2.0 || t >= 5.3) {
      double sx = 1, sy = 1, rot = 0;
      double y = cy + math.sin(t * 2.4) * 3;
      if (t < 2.0) {
        final a = _seg(t, 1.2, 2.0);
        sx = 1 + .1 * a;
        sy = 1 - .1 * a;
        rot = math.sin(t * 48) * 4 * a;
        y += a * 4;
      } else {
        final k = _eEl(_seg(t, 5.3, 6.2));
        final sc = math.max(.001, _lerp(.3, 1, k));
        sx = sc;
        sy = sc;
        y = cy + (1 - k) * 10;
      }
      final w = t > 6.2 ? _seg(t, 6.2, 7.2) : 0.0;
      final armR = w > 0 ? -95 - math.sin(w * math.pi * 6) * 28 : 0.0;
      c.save();
      c.translate(120, y);
      c.rotate(rot * math.pi / 180);
      c.scale(sx, sy);
      _notey(c, armR: armR);
      c.restore();
    }

    // Twins (visible 2.0-5.3)
    if (t >= 2.0 && t < 5.3) {
      double off = 56, sc = 1, lean = 0, yy = cy + 4;
      if (t < 2.8) {
        final k = _eOB(_seg(t, 2.0, 2.8));
        off = _lerp(0, 56, k);
        sc = _lerp(.3, 1, k);
      } else if (t < 4.8) {
        final hg = _eIO(_seg(t, 2.9, 3.3));
        off = _lerp(56, 40, hg);
        lean = 7 * hg;
        yy += math.sin((t - 2.8) * 5) * -3;
      } else {
        final b = _eIO(_seg(t, 4.8, 5.3));
        off = _lerp(40, 6, b);
        sc = _lerp(1, .45, b);
        lean = 7 * (1 - b);
      }
      yy += math.sin(t * 2.4) * 2;

      c.save();
      c.translate(120 - off, yy);
      c.rotate(lean * math.pi / 180);
      c.scale(sc);
      _mini(c, gold: false);
      c.restore();

      c.save();
      c.translate(120 + off, yy);
      c.rotate(-lean * math.pi / 180);
      c.scale(sc);
      _mini(c, gold: true);
      c.restore();
    }

    // hearts while hugging
    const hearts = [3.1, 3.55, 4.0];
    for (var i = 0; i < 3; i++) {
      final p = (t - hearts[i]) / 1.3;
      if (p < 0 || p > 1) continue;
      final a = math.sin(p * math.pi);
      c.save();
      c.translate(120 + (i - 1) * 16, 106 - 48 * p);
      c.scale(.6 + .5 * a);
      c.drawPath(
        _heart,
        Paint()..color = const Color(0xFFF4707F).withAlpha((255 * a).round()),
      );
      c.restore();
    }

    _poof(c, _seg(t, 2.0, 2.7), 120, 146, 1);
    _poof(c, _seg(t, 5.3, 6.0), 120, 146, 1);
  }

  // ------------------------------------------------------------ characters
  void _eye(Canvas c, double cx, double cy, double r) {
    c.save();
    c.translate(cx, cy);
    c.scale(1, _blink(t));
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2.2),
      Paint()..color = _ink,
    );
    final white = Paint()..color = Colors.white;
    c.drawCircle(Offset(-r * .28, -r * .35), r * .34, white);
    c.drawCircle(Offset(r * .32, r * .3), r * .16, white);
    c.restore();
  }

  void _outline(Canvas c, Path p) {
    if (!_light) return;
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _ink.withAlpha(70),
    );
  }

  void _arm(Canvas c, double x, double y, double deg, double ex, double ey,
      Color color) {
    c.save();
    c.translate(x, y);
    c.rotate(deg * math.pi / 180);
    c.drawLine(
      Offset.zero,
      Offset(ex, ey),
      Paint()
        ..color = color
        ..strokeWidth = 17
        ..strokeCap = StrokeCap.round,
    );
    c.restore();
  }

  /// Notey, centred on (0,0). Body is 136 x 100.
  void _notey(Canvas c,
      {double look = 0, double armL = 0, double armR = 0}) {
    final feet = Paint()..color = _feet;
    c.drawOval(Rect.fromCenter(center: const Offset(-22, 58), width: 28, height: 16), feet);
    c.drawOval(Rect.fromCenter(center: const Offset(22, 58), width: 28, height: 16), feet);

    _arm(c, -64, 4, armL, -15, 20, const Color(0xFFE9E1CD));
    _arm(c, 64, 4, armR, 15, 20, const Color(0xFFB98A35));

    const r17 = Radius.circular(17);
    final left = Path()
      ..moveTo(-51, -50)
      ..lineTo(-1, -50)
      ..lineTo(-1, 50)
      ..lineTo(-51, 50)
      ..arcToPoint(const Offset(-68, 33), radius: r17)
      ..lineTo(-68, -33)
      ..arcToPoint(const Offset(-51, -50), radius: r17)
      ..close();
    final right = Path()
      ..moveTo(1, -50)
      ..lineTo(51, -50)
      ..arcToPoint(const Offset(68, -33), radius: r17)
      ..lineTo(68, 33)
      ..arcToPoint(const Offset(51, 50), radius: r17)
      ..lineTo(1, 50)
      ..close();
    c.drawPath(left, Paint()..color = _ivory);
    c.drawPath(right,
        Paint()..shader = _gold(const Rect.fromLTRB(1, -50, 68, 50)));
    _outline(c, left);
    _outline(c, right);

    c.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-60, -42, 120, 84), const Radius.circular(9)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = _ink.withAlpha(46),
    );

    _eye(c, -26 + look, -9, 14);
    _eye(c, 26 + look, -9, 14);

    final cheek = Paint()..color = _pink.withAlpha(178);
    c.drawOval(Rect.fromCenter(center: const Offset(-44, 15), width: 16, height: 10), cheek);
    c.drawOval(Rect.fromCenter(center: const Offset(44, 15), width: 16, height: 10), cheek);

    // open smile
    c.save();
    c.translate(0, 12);
    final mouth = Path()
      ..moveTo(-9, 0)
      ..quadraticBezierTo(0, 14, 9, 0)
      ..close();
    c.drawPath(mouth, Paint()..color = _ink);
    c.drawPath(
      mouth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = _ink,
    );
    c.drawOval(Rect.fromCenter(center: const Offset(0, 6.5), width: 9, height: 5.6),
        Paint()..color = _pink);
    c.restore();
  }

  /// One Twin, centred on (0,0). Body is 84 x 62.
  void _mini(Canvas c, {required bool gold}) {
    final feet = Paint()..color = _feet;
    c.drawOval(Rect.fromCenter(center: const Offset(-18, 40), width: 22, height: 14), feet);
    c.drawOval(Rect.fromCenter(center: const Offset(18, 40), width: 22, height: 14), feet);

    final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-42, -31, 84, 62), const Radius.circular(13));
    final fill = Paint();
    if (gold) {
      fill.shader = _gold(body.outerRect);
    } else {
      fill.color = _ivory;
    }
    c.drawRRect(body, fill);
    if (_light) {
      c.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _ink.withAlpha(70),
      );
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-35, -24, 70, 48), const Radius.circular(8)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _ink.withAlpha(51),
    );

    _eye(c, -16, -4, 9);
    _eye(c, 16, -4, 9);

    final cheek = Paint()..color = _pink.withAlpha(178);
    c.drawOval(Rect.fromCenter(center: const Offset(-27, 9), width: 12, height: 8), cheek);
    c.drawOval(Rect.fromCenter(center: const Offset(27, 9), width: 12, height: 8), cheek);

    final mouth = Path()
      ..moveTo(-6, 8)
      ..quadraticBezierTo(0, 17, 6, 8)
      ..close();
    c.drawPath(mouth, Paint()..color = _ink);
    c.drawPath(
      mouth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = _ink,
    );
  }

  // ---------------------------------------------------------------- effects
  static final Path _star = Path()
    ..moveTo(0, -13)
    ..quadraticBezierTo(1, -1, 13, 0)
    ..quadraticBezierTo(1, 1, 0, 13)
    ..quadraticBezierTo(-1, 1, -13, 0)
    ..quadraticBezierTo(-1, -1, 0, -13)
    ..close();

  static final Path _heart = Path()
    ..moveTo(0, 8)
    ..cubicTo(-10, -1, -14, -8, -8, -13)
    ..cubicTo(-4, -16, 0, -14, 0, -10)
    ..cubicTo(0, -14, 4, -16, 8, -13)
    ..cubicTo(14, -8, 10, -1, 0, 8)
    ..close();

  /// Expanding ring + 8 sparkles. [p] goes 0..1.
  void _poof(Canvas c, double p, double x, double y, double s) {
    if (p <= 0 || p >= 1) return;
    c.save();
    c.translate(x, y);
    final alpha = (255 * (1 - p)).round();
    c.drawCircle(
      Offset.zero,
      10 + 62 * s * _eO(p),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * (1 - p) + .5
        ..color = _goldLight.withAlpha(alpha),
    );
    final starPaint = Paint()..color = _goldLight.withAlpha(alpha);
    for (var i = 0; i < 8; i++) {
      final a = i / 8 * 2 * math.pi;
      final d = (18 + 56 * _eO(p)) * s;
      c.save();
      c.translate(math.cos(a) * d, math.sin(a) * d);
      c.rotate(p * 200 * math.pi / 180);
      c.scale((1 - p) * .9);
      c.drawPath(_star, starPaint);
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _LoaderPainter old) =>
      old.t != t || old.style != style || old.bg != bg || old.isButton != isButton;
}
