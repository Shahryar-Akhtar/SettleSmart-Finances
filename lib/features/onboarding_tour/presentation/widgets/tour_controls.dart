import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Luxury bottom control bar for the onboarding tour with metallic gold action buttons,
/// sleek vector icons (no unprofessional unicode arrows), animated expanding progress dots,
/// and haptic feedback.
class TourControls extends StatelessWidget {
  final int currentChapter;
  final int totalChapters;
  final bool isFinalStep;
  final bool avoidBottomRightTarget;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  const TourControls({
    super.key,
    required this.currentChapter,
    required this.totalChapters,
    required this.isFinalStep,
    this.avoidBottomRightTarget = false,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });

  static const Color ink = Color(0xFF0B2A24);
  static const Color goldLight = Color(0xFFF6DFA4);
  static const Color goldDark = Color(0xFFCFA44E);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Progress Dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(totalChapters, (index) {
            final bool isActive = index == currentChapter;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 3.5),
              width: isActive ? 22.0 : 7.0,
              height: 7.0,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: isActive
                    ? const LinearGradient(colors: [goldLight, goldDark])
                    : null,
                color: isActive ? null : Colors.white.withValues(alpha: 0.35),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: goldDark.withValues(alpha: 0.5),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
            );
          }),
        ),
        const SizedBox(height: 14),

        // 2. Action Buttons (Back & Next / CTA)
        Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: avoidBottomRightTarget ? 88 : 24,
          ),
          child: Row(
            children: [
              // Back Button (hidden on chapter 0)
              if (currentChapter > 0) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onBack();
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 16, color: Colors.white),
                  label: const Text(
                    'Back',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.28), width: 1.2),
                    backgroundColor: Colors.black.withValues(alpha: 0.35),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                ),
                const SizedBox(width: 12),
              ],

              // Next / "Let's Go" CTA Button
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      colors: [goldLight, goldDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: goldDark.withValues(alpha: 0.45),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      onNext();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isFinalStep ? "Let's Go!" : 'Next',
                          style: const TextStyle(
                            color: ink,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          isFinalStep ? Icons.rocket_launch_rounded : Icons.arrow_forward_rounded,
                          size: 18,
                          color: ink,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // 3. Clean, Non-colliding "Skip Tour" Link
        if (!isFinalStep) ...[
          const SizedBox(height: 4),
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              onSkip();
            },
            child: const Text(
              'Skip Tour',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                decoration: TextDecoration.underline,
                decorationColor: Colors.white38,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
