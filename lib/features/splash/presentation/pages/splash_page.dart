import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/widgets/settlesmart_logo_animation.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _navigate();
  }

  Future<void> _navigate() async {
    // Elegant luxury branding animation (2200ms) ensuring the animated logo,
    // brand title, and tagline smoothly play and are clearly visible on physical devices
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    if (!mounted) return;

    final authState = context.read<AuthBloc>().state;
    final box = Hive.box<dynamic>('settings_box');
    final hasCompletedOnboarding = box.get('hasCompletedOnboarding', defaultValue: false) as bool;

    if (authState is Authenticated) {
      context.go('/dashboard');
    } else if (!hasCompletedOnboarding) {
      context.go('/onboarding');
    } else {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Builder(
              builder: (context) => SettleSmartLogoAnimation(
                size: 160,
                animate: true,
                background: Theme.of(context).brightness == Brightness.dark
                    ? SettleSmartLogoBackground.dark
                    : SettleSmartLogoBackground.light,
              ),
            )
                .animate()
                .fadeIn(duration: 700.ms)
                .scale(begin: const Offset(0.82, 0.82), duration: 700.ms, curve: Curves.easeOutBack),
            const SizedBox(height: 32),
            Text(
              'Settle Smart',
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
            ).animate().fadeIn(delay: 400.ms, duration: 600.ms).slideY(begin: 0.18, end: 0, curve: Curves.easeOutCubic),
            const SizedBox(height: 12),
            Text(
              'Shared Expenses, Zero Stress',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    letterSpacing: 0.5,
                  ),
            ).animate().fadeIn(delay: 800.ms, duration: 600.ms).slideY(begin: 0.18, end: 0, curve: Curves.easeOutCubic),
          ],
        ),
      ),
    );
  }
}
