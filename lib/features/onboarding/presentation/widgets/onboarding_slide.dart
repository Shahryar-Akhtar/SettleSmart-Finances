import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class OnboardingSlide extends StatelessWidget {
  final Widget mockup;
  final String title;
  final String description;

  const OnboardingSlide({
    super.key,
    required this.mockup,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Floating 3D Mockup Card
          mockup
              .animate()
              .fadeIn(duration: 700.ms)
              .scale(
                begin: const Offset(0.7, 0.7),
                end: const Offset(1.0, 1.0),
                duration: 800.ms,
                curve: Curves.easeOutBack,
              )
              .slideY(
                begin: 0.1,
                end: 0,
                duration: 800.ms,
                curve: Curves.easeOutCubic,
              ),
          const SizedBox(height: 48),
          
          // Animated Title
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          )
              .animate()
              .fadeIn(delay: 200.ms, duration: 600.ms)
              .slideY(begin: 0.2, end: 0, curve: Curves.easeOutQuint)
              .shimmer(delay: 800.ms, duration: 1200.ms, color: theme.colorScheme.primary.withValues(alpha: 0.5)),
          
          const SizedBox(height: 16),
          
          // Animated Description
          Text(
            description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          )
              .animate()
              .fadeIn(delay: 400.ms, duration: 600.ms)
              .slideY(begin: 0.2, end: 0, curve: Curves.easeOutQuint),
              
          const SizedBox(height: 80), // Space for floating bottom bar
        ],
      ),
    );
  }
}
