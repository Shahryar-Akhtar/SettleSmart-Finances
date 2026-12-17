import 'package:flutter/material.dart';

/// A luxury speech bubble card featuring an Ivory surface (#F5EFE0), satin gold trim,
/// category pill badges, anchored pointer tail, and rich typography.
class TourBubble extends StatelessWidget {
  final String badgeText;
  final String title;
  final String description;
  final bool isPointingDown;
  final double tailXOffset; // 0.0 to 1.0 relative anchor or absolute dp
  final VoidCallback? onNext;

  const TourBubble({
    super.key,
    required this.badgeText,
    required this.title,
    required this.description,
    this.isPointingDown = true,
    this.tailXOffset = 64.0,
    this.onNext,
  });

  static const Color ivory = Color(0xFFF5EFE0);
  static const Color ink = Color(0xFF0B2A24);
  static const Color gold = Color(0xFFCFA44E);

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BubbleTailPainter(
        isPointingDown: isPointingDown,
        tailX: tailXOffset,
        fillColor: ivory,
        borderColor: gold,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          color: ivory,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: gold, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.38),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: gold.withValues(alpha: 0.15),
              blurRadius: 10,
              offset: Offset.zero,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Micro Category Pill Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E)],
                ),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: gold.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                badgeText.toUpperCase(),
                style: const TextStyle(
                  color: ink,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Headline
            Text(
              title,
              style: const TextStyle(
                color: ink,
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),

            // Conversational Description
            _buildFormattedDescription(description),
          ],
        ),
      ),
    );
  }

  Widget _buildFormattedDescription(String text) {
    // Parse simple **bold** markup
    final List<InlineSpan> spans = [];
    final RegExp exp = RegExp(r'\*\*(.*?)\*\*');
    int lastEnd = 0;

    for (final match in exp.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: text.substring(lastEnd, match.start),
          style: TextStyle(
            color: ink.withValues(alpha: 0.88),
            fontSize: 13.8,
            height: 1.44,
          ),
        ));
      }

      // Bold text with subtle warm gold backing
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          decoration: BoxDecoration(
            color: const Color(0xFFF2D88F).withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            match.group(1) ?? '',
            style: const TextStyle(
              color: ink,
              fontSize: 13.8,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ));

      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastEnd),
        style: TextStyle(
          color: ink.withValues(alpha: 0.88),
          fontSize: 13.8,
          height: 1.44,
        ),
      ));
    }

    return RichText(text: TextSpan(children: spans));
  }
}

class _BubbleTailPainter extends CustomPainter {
  final bool isPointingDown;
  final double tailX;
  final Color fillColor;
  final Color borderColor;

  const _BubbleTailPainter({
    required this.isPointingDown,
    required this.tailX,
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double safeX = tailX.clamp(28.0, size.width - 28.0);
    const double tailWidth = 18.0;
    const double tailHeight = 10.0;

    final path = Path();
    if (isPointingDown) {
      // Triangle pointing down at bottom edge
      final double y = size.height;
      path.moveTo(safeX - (tailWidth / 2), y);
      path.quadraticBezierTo(safeX, y + tailHeight, safeX + (tailWidth / 2), y);
      path.close();
    } else {
      // Triangle pointing up at top edge
      path.moveTo(safeX - (tailWidth / 2), 0);
      path.quadraticBezierTo(safeX, -tailHeight, safeX + (tailWidth / 2), 0);
      path.close();
    }

    // Fill tail
    canvas.drawPath(path, Paint()..color = fillColor);

    // Border on tail
    final strokePaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) {
    return oldDelegate.isPointingDown != isPointingDown ||
        oldDelegate.tailX != tailX ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}
