import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:homehq/core/widgets/settlesmart_logo_animation.dart';
import 'package:homehq/core/theme/app_colors.dart';

import '../widgets/onboarding_slide.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  int _currentPage = 0;
  static const int _totalPages = 6;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    final box = Hive.box('settings_box');
    await box.put('hasCompletedOnboarding', true);
  }

  void _goToNext() {
    HapticFeedback.lightImpact();
    if (_currentPage < _totalPages - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.fastOutSlowIn,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [const Color(0xFF0F172A), const Color(0xFF064E3B)]
                : [const Color(0xFFE2E8F0), const Color(0xFFD1FAE5)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Skip button
              Align(
                alignment: Alignment.centerRight,
                child: _currentPage < _totalPages - 1
                    ? TextButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          _controller.animateToPage(
                            _totalPages - 1,
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.fastOutSlowIn,
                          );
                        },
                        child: Text(
                          'Skip',
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black54,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : const SizedBox(height: 48),
              ),

              // Page content
              Expanded(
                child: PageView(
                  controller: _controller,
                  physics: const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    HapticFeedback.selectionClick();
                    setState(() => _currentPage = index);
                  },
                  children: [
                    _buildWelcomePage(theme),
                    _buildDashboardSlide(theme, isDark),
                    _buildExpenseSlide(theme, isDark),
                    _buildSpacesSlide(theme, isDark),
                    _buildSubscriptionPage(theme, isDark),
                    _buildGetStartedPage(theme, isDark),
                  ],
                ),
              ),

              // Floating Bottom Controls
              if (_currentPage < _totalPages - 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: AppColors.shadowLevel2(theme.brightness),
                      border: Border.all(
                        color: theme.colorScheme.outline.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SmoothPageIndicator(
                          controller: _controller,
                          count: _totalPages,
                          effect: ExpandingDotsEffect(
                            dotHeight: 8,
                            dotWidth: 8,
                            activeDotColor: theme.colorScheme.primary,
                            dotColor: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                            spacing: 8,
                          ),
                        ),
                        InkWell(
                          onTap: _goToNext,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: theme.colorScheme.primary.withValues(alpha: 0.4),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                )
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Next',
                                  style: TextStyle(
                                    color: theme.colorScheme.onPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(Icons.arrow_forward_rounded, size: 18, color: theme.colorScheme.onPrimary),
                              ],
                            ),
                          ),
                        )
                        .animate()
                        .shimmer(delay: 2.seconds, duration: 1.seconds)
                        .scale(begin: const Offset(0.95, 0.95), end: const Offset(1, 1), curve: Curves.easeOut),
                      ],
                    ),
                  ).animate().slideY(begin: 1.0, end: 0, duration: 600.ms, curve: Curves.easeOutCubic),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomePage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.2),
                  blurRadius: 40,
                  spreadRadius: 10,
                )
              ],
            ),
            child: Builder(builder: (context) => SettleSmartLogoAnimation(size: 140, animate: true, background: Theme.of(context).brightness == Brightness.dark ? SettleSmartLogoBackground.dark : SettleSmartLogoBackground.light)),
          )
              .animate()
              .fadeIn(duration: 800.ms)
              .scale(
                begin: const Offset(0.5, 0.5),
                end: const Offset(1.0, 1.0),
                duration: 800.ms,
                curve: Curves.elasticOut,
              ),
          const SizedBox(height: 48),
          Text(
            'Welcome to\nSettle Smart',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
              height: 1.2,
            ),
          ).animate().fadeIn(delay: 300.ms, duration: 600.ms).slideY(begin: 0.2, end: 0, curve: Curves.easeOutQuint),
          const SizedBox(height: 16),
          Text(
            'Shared Expenses, Zero Stress',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0.5,
              fontWeight: FontWeight.w500,
            ),
          ).animate().fadeIn(delay: 500.ms, duration: 600.ms).slideY(begin: 0.2, end: 0, curve: Curves.easeOutQuint),
        ],
      ),
    );
  }

  Widget _buildDashboardSlide(ThemeData theme, bool isDark) {
    return OnboardingSlide(
      title: 'Smart Dashboard',
      description: 'Track your spending, see trends, and stay on top of your budget — all in one glance.',
      mockup: _buildMockupCard(
        theme,
        isDark,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.savings_rounded, color: Colors.green.shade400, size: 28),
                const SizedBox(width: 12),
                Text('Safe to Spend', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 16),
            Text('\$1,454.78', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: Colors.green.shade500)),
            const SizedBox(height: 8),
            Container(
              height: 8,
              width: double.infinity,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: 0.6,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.green.shade400,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseSlide(ThemeData theme, bool isDark) {
    return OnboardingSlide(
      title: 'Expense Management',
      description: 'Split expenses with friends, import bank statements, and let AI categorize everything.',
      mockup: _buildMockupCard(
        theme,
        isDark,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.receipt_long_rounded, color: Colors.blue.shade600, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dinner at Mario\'s', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Split with 3 friends', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            Text('\$84.50', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }

  Widget _buildSpacesSlide(ThemeData theme, bool isDark) {
    return OnboardingSlide(
      title: 'Spaces & Chores',
      description: 'Create spaces, assign chores, and keep everyone accountable — all in one place.',
      mockup: _buildMockupCard(
        theme,
        isDark,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(backgroundColor: Colors.purple.shade100, child: Text('A', style: TextStyle(color: Colors.purple.shade900, fontWeight: FontWeight.bold))),
                const SizedBox(width: 4),
                CircleAvatar(backgroundColor: Colors.orange.shade100, child: Text('B', style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.bold))),
                const SizedBox(width: 16),
                Text('The Dream Team', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: Colors.green.shade400),
                  const SizedBox(width: 12),
                  const Text('Take out trash', style: TextStyle(fontWeight: FontWeight.w500, decoration: TextDecoration.lineThrough)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMockupCard(ThemeData theme, bool isDark, {required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerLow : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.shadowLevel3(theme.colorScheme.primary, theme.brightness),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.05 : 0.4),
          width: 1.5,
        ),
      ),
      child: child,
    );
  }

  Widget _buildSubscriptionPage(ThemeData theme, bool isDark) {
    return OnboardingSlide(
      title: 'Start Free, Stay Smart',
      description: 'Get full access to every premium feature with a simple, affordable plan.',
      mockup: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark 
              ? [const Color(0xFFB45309), const Color(0xFF78350F)]
              : [Colors.amber.shade300, Colors.amber.shade500],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppColors.shadowLevel3(theme.colorScheme.primary, theme.brightness),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.star_rounded, color: isDark ? Colors.amber.shade200 : Colors.white, size: 32),
                const SizedBox(width: 12),
                Text('Premium Plan', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: isDark ? Colors.amber.shade100 : Colors.white)),
              ],
            ),
            const SizedBox(height: 16),
            _buildBenefitRow(theme, Icons.check_circle_rounded, isDark ? Colors.amber.shade200 : Colors.white, '7 days completely free', 'Included for every new user', isDark),
            const SizedBox(height: 10),
            _buildBenefitRow(theme, Icons.local_offer_rounded, isDark ? Colors.amber.shade200 : Colors.white, 'Intro Offer: \$1.49/mo for first 3 months', 'Then \$4.99/mo (Cheaper than a cup of coffee!)', isDark),
            const SizedBox(height: 10),
            _buildBenefitRow(theme, Icons.workspace_premium_rounded, isDark ? Colors.amber.shade200 : Colors.white, 'Or go Yearly for \$39.99/year', 'Save 33% every year · Cancel anytime', isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitRow(ThemeData theme, IconData icon, Color color, String title, String subtitle, bool isDark) {
    const textColor = Colors.white;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: textColor)),
              Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: textColor.withValues(alpha: 0.8))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGetStartedPage(ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.3),
                  blurRadius: 40,
                  spreadRadius: 10,
                )
              ],
            ),
            child: Icon(Icons.rocket_launch_rounded, size: 80, color: theme.colorScheme.primary)
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(begin: const Offset(1, 1), end: const Offset(1.1, 1.1), duration: 1.seconds),
          )
              .animate()
              .fadeIn(duration: 800.ms)
              .scale(begin: const Offset(0.5, 0.5), end: const Offset(1.0, 1.0), curve: Curves.easeOutBack),
          const SizedBox(height: 48),
          Text(
            'You\'re All Set!',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ).animate().fadeIn(delay: 200.ms, duration: 500.ms).slideY(begin: 0.2, end: 0, curve: Curves.easeOutQuint),
          const SizedBox(height: 16),
          Text(
            'Explore the app freely with interactive demo tours to get started.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ).animate().fadeIn(delay: 400.ms, duration: 500.ms).slideY(begin: 0.2, end: 0, curve: Curves.easeOutQuint),
          const SizedBox(height: 48),

          // Primary CTA: Continue as Guest
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppColors.shadowLevel2(theme.brightness),
            ),
            width: double.infinity,
            height: 60,
            child: FilledButton.icon(
              onPressed: () async {
                HapticFeedback.lightImpact();
                await _completeOnboarding();
                if (mounted) context.go('/dashboard');
              },
              icon: const Icon(Icons.explore_rounded),
              label: const Text('Explore as Guest', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ).animate().fadeIn(delay: 600.ms, duration: 500.ms).slideY(begin: 0.1, end: 0).shimmer(delay: 1.seconds),
        ],
      ),
    );
  }
}
