import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/household/presentation/widgets/space_switcher_sheet.dart';

/// Reusable high-contrast pill button used across Dashboard, Expenses, Chores,
/// and Analytics to display the active space and open the Space Switcher Sheet.
///
/// Designed with a signature warm amber/gold palette that strongly contrasts
/// against the app's green/emerald theme for maximum clarity and visibility.
class SpaceSwitcherButton extends StatelessWidget {
  final String spaceName;
  final VoidCallback? onTap;
  final Key? customKey;
  final double maxWidth;

  const SpaceSwitcherButton({
    super.key,
    required this.spaceName,
    this.onTap,
    this.customKey,
    this.maxWidth = 120,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPersonal = spaceName.trim().toLowerCase() == 'personal';

    // High-contrast Warm Amber / Gold palette that strongly contrasts with the emerald green theme
    final bgColor = isDark
        ? const Color(0xFF261908)
        : const Color(0xFFFEF3C7);

    final borderColor = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.6)
        : const Color(0xFFD97706).withValues(alpha: 0.55);

    final fgColor = isDark
        ? const Color(0xFFFDE68A)
        : const Color(0xFF78350F);

    final iconColor = isDark
        ? const Color(0xFFFBBF24)
        : const Color(0xFFB45309);

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final effectiveMaxWidth = maxWidth * (textScale > 1.0 ? textScale : 1.0);

    return GestureDetector(
      key: customKey,
      onTap: () {
        HapticFeedback.selectionClick();
        if (!GuestGuard.isAuthenticated(context)) {
          SignUpBottomSheet.show(context);
          return;
        }
        if (onTap != null) {
          onTap!();
        } else {
          SpaceSwitcherSheet.show(context);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.3)
                  : const Color(0xFFD97706).withValues(alpha: 0.12),
              blurRadius: 4,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isPersonal ? Icons.lock_outline_rounded : Icons.home_rounded,
              size: 13,
              color: iconColor,
            ),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: effectiveMaxWidth),
              child: Text(
                spaceName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fgColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                  letterSpacing: -0.1,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: iconColor,
            ),
          ],
        ),
      ),
    );
  }
}
