import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/widgets/app_loading.dart';

/// A signature primary action button that matches the luxury aesthetic
/// of the SettleSmart Smart Budget card (deep emerald gradient, subtle glowing shadow,
/// crisp inner border highlight, and tactile haptic feedback).
class PremiumPrimaryButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final IconData? icon;
  final String label;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final bool isLoading;
  final List<Color>? gradient;

  const PremiumPrimaryButton({
    super.key,
    required this.onPressed,
    this.icon,
    required this.label,
    this.padding,
    this.width,
    this.height,
    this.isLoading = false,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isEnabled = onPressed != null && !isLoading;

    final defaultGradientColors = isDark
        ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
        : const [Color(0xFF1B4332), Color(0xFF2D6A4F)];

    final effectiveGradient = gradient ?? defaultGradientColors;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: isEnabled ? 1.0 : 0.65,
      child: Container(
        width: width,
        height: height ?? 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: effectiveGradient,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? const Color(0xFF10B981).withValues(alpha: 0.35)
                  : const Color(0xFF1B4332).withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
          border: Border.all(
            color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.22),
            width: 1.1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isEnabled
                ? () {
                    HapticFeedback.lightImpact();
                    onPressed!();
                  }
                : null,
            borderRadius: BorderRadius.circular(18),
            splashColor: Colors.white.withValues(alpha: 0.18),
            highlightColor: Colors.white.withValues(alpha: 0.08),
            child: Padding(
              padding: padding ?? const EdgeInsets.symmetric(horizontal: 28, vertical: 7),
              child: Center(
                child: isLoading
                    ? const CustomLoadingIndicator.button(size: 38)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icon != null) ...[
                            Icon(
                              icon,
                              size: 20,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
