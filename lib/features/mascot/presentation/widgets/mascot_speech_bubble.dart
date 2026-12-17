import 'package:flutter/material.dart';

enum BubblePointDirection { up, down }

class MascotSpeechBubble extends StatelessWidget {
  final String text;
  final bool visible;
  final BubblePointDirection pointDirection;
  final bool alignRight;
  final double maxWidth;

  const MascotSpeechBubble({
    super.key,
    required this.text,
    required this.visible,
    this.pointDirection = BubblePointDirection.down,
    this.alignRight = false,
    this.maxWidth = 230.0,
  });

  @override
  Widget build(BuildContext context) {
    final tail = CustomPaint(
      size: const Size(12, 6),
      painter: _BubbleTailPainter(
        color: const Color(0xFFFAF6EC),
        borderColor: const Color(0xFFD4AF37).withValues(alpha: 0.35),
        pointUp: pointDirection == BubblePointDirection.up,
      ),
    );

    final tailWidget = Padding(
      padding: EdgeInsets.only(
        right: alignRight ? 28.0 : 0.0,
        left: alignRight ? 0.0 : 28.0,
      ),
      child: tail,
    );

    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: const TextStyle(
          decoration: TextDecoration.none,
          fontFamily: 'Inter',
        ),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          opacity: visible ? 1.0 : 0.0,
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            offset: visible
                ? Offset.zero
                : (pointDirection == BubblePointDirection.up
                    ? const Offset(0, 0.15)
                    : const Offset(0, -0.15)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: alignRight
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (pointDirection == BubblePointDirection.up) tailWidget,
                Container(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF6EC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF0B2A24),
                      fontSize: 12.0,
                      fontWeight: FontWeight.w700,
                      height: 1.28,
                      letterSpacing: -0.1,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                if (pointDirection == BubblePointDirection.down) tailWidget,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  final Color color;
  final Color borderColor;
  final bool pointUp;

  _BubbleTailPainter({
    required this.color,
    required this.borderColor,
    this.pointUp = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointUp) {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..close();
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0)
        ..close();
    }

    final fillPaint = Paint()..color = color;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.pointUp != pointUp;
}
