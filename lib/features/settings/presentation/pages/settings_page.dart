import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/router/route_names.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:homehq/core/widgets/currency_picker_bottom_sheet.dart';
import 'package:homehq/core/widgets/loading_overlay.dart';
import 'package:homehq/core/widgets/legal_policy_dialog.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/features/mascot/core/mascot_feature_flag.dart';
import 'package:homehq/core/services/notification_preferences_service.dart';
import 'package:homehq/core/services/subscription_service.dart';
import 'package:homehq/core/widgets/premium_guard.dart';
import 'package:homehq/features/settings/presentation/widgets/notification_preferences_sheet.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const Duration _themeTransitionDuration = Duration(milliseconds: 350);
  static const Curve _themeTransitionCurve = Curves.easeInOutCubic;

  Widget _buildGradientIcon({
    required IconData icon,
    required List<Color> gradientColors,
    required Color shadowColor,
  }) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(13),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withValues(alpha: 0.28),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(icon, size: 20, color: Colors.white),
    );
  }

  Widget _buildSectionHeader({
    required BuildContext context,
    required String title,
    Widget? trailingBadge,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AnimatedDefaultTextStyle(
            duration: _themeTransitionDuration,
            curve: _themeTransitionCurve,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
            child: Text(title),
          ),
          if (trailingBadge != null) trailingBadge,
        ],
      ),
    );
  }

  Widget _buildGroupCard({
    required BuildContext context,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return AnimatedContainer(
      duration: _themeTransitionDuration,
      curve: _themeTransitionCurve,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
          width: 0.9,
        ),
        boxShadow: AppColors.shadowLevel1(theme.brightness),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }

  Widget _buildDivider(bool isDark) {
    return AnimatedContainer(
      duration: _themeTransitionDuration,
      curve: _themeTransitionCurve,
      height: 1,
      margin: const EdgeInsets.only(left: 70, right: 16),
      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
    );
  }

  Widget _buildActionTile({
    required BuildContext context,
    required Widget leadingIcon,
    required String title,
    String? subtitle,
    Widget? trailingWidget,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              leadingIcon,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: _themeTransitionDuration,
                      curve: _themeTransitionCurve,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: isDestructive
                            ? const Color(0xFFEF4444)
                            : (isDark ? Colors.white : const Color(0xFF0F172A)),
                      ),
                      child: Text(title),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      AnimatedDefaultTextStyle(
                        duration: _themeTransitionDuration,
                        curve: _themeTransitionCurve,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: isDestructive
                              ? const Color(0xFFEF4444).withValues(alpha: 0.8)
                              : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                        ),
                        child: Text(
                          subtitle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailingWidget ??
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: isDestructive
                        ? const Color(0xFFEF4444).withValues(alpha: 0.7)
                        : (isDark ? Colors.white38 : Colors.black26),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTourSmartBudgetTile(BuildContext context, {required bool isDark, required bool isGuest}) {
    if (isGuest) {
      return _buildTourSmartBudgetContent(
        context,
        isDark: isDark,
        isUnlocked: true,
      );
    }
    if (Hive.isBoxOpen('settings_box')) {
      return ValueListenableBuilder<Box<dynamic>>(
        valueListenable: Hive.box<dynamic>('settings_box').listenable(keys: ['monthly_budget']),
        builder: (context, _, _) {
          return _buildTourSmartBudgetContent(
            context,
            isDark: isDark,
            isUnlocked: TourService.hasSmartBudget,
          );
        },
      );
    }
    return _buildTourSmartBudgetContent(
      context,
      isDark: isDark,
      isUnlocked: TourService.hasSmartBudget,
    );
  }

  Widget _buildTourSmartBudgetContent(
    BuildContext context, {
    required bool isDark,
    required bool isUnlocked,
  }) {
    return _buildActionTile(
      context: context,
      leadingIcon: isUnlocked
          ? _buildGradientIcon(
              icon: Icons.savings_rounded,
              gradientColors: const [Color(0xFF059669), Color(0xFF10B981)],
              shadowColor: const Color(0xFF10B981),
            )
          : _buildGradientIcon(
              icon: Icons.lock_outline_rounded,
              gradientColors: isDark
                  ? const [Color(0xFF334155), Color(0xFF475569)]
                  : const [Color(0xFF94A3B8), Color(0xFF64748B)],
              shadowColor: Colors.black26,
            ),
      title: 'Tour Smart Budget',
      subtitle: isUnlocked
          ? 'Experience the Smart Budget walkthrough again'
          : 'Set up your smart budget first to unlock',
      trailingWidget: isUnlocked
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_rounded,
                    size: 11,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Locked',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
      onTap: () {
        if (isUnlocked) {
          HapticFeedback.mediumImpact();
          TourService.startBudgetTour();
          context.push('/budget');
        } else {
          _showLockedBudgetTourSheet(context, isDark);
        }
      },
    );
  }

  void _showLockedBudgetTourSheet(BuildContext context, bool isDark) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.72 : 0.55),
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161F28) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
                blurRadius: 36,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF059669)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.35 : 0.22),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Smart Budget Required',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.3,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text(
                      'Set up your monthly smart budget first to unlock the interactive walkthrough.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF047857), Color(0xFF059669), Color(0xFF10B981)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF10B981).withValues(alpha: 0.30),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          context.push('/budget');
                        },
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.tune_rounded, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Set Up Smart Budget',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Maybe Later',
                      style: TextStyle(
                        color: isDark ? Colors.white54 : const Color(0xFF94A3B8),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildThemeOption(
    BuildContext context, {
    required String title,
    required IconData icon,
    required ThemeMode mode,
    required ThemeMode currentMode,
    required bool isDark,
  }) {
    final isSelected = mode == currentMode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (!isSelected) {
            HapticFeedback.selectionClick().catchError((_) {});
            context.read<SettingsBloc>().add(UpdateTheme(mode));
          }
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: _themeTransitionDuration,
          curve: _themeTransitionCurve,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? const Color(0xFF1B4332) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isSelected
                ? Border.all(
                    color: isDark
                        ? const Color(0xFF10B981).withValues(alpha: 0.45)
                        : Colors.black.withValues(alpha: 0.08),
                    width: 1,
                  )
                : Border.all(color: Colors.transparent, width: 1),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: isDark
                          ? const Color(0xFF10B981).withValues(alpha: 0.28)
                          : Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : const [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? (isDark ? const Color(0xFF86EFAC) : const Color(0xFF1B4332))
                    : (isDark ? Colors.white60 : const Color(0xFF64748B)),
              ),
              const SizedBox(width: 6),
              AnimatedDefaultTextStyle(
                duration: _themeTransitionDuration,
                curve: _themeTransitionCurve,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? (isDark ? Colors.white : const Color(0xFF0F172A))
                      : (isDark ? Colors.white60 : const Color(0xFF64748B)),
                ),
                child: Text(title),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authState = context.watch<AuthBloc>().state;
    final isGuest = authState is! Authenticated;

    return AnimatedContainer(
      duration: _themeTransitionDuration,
      curve: _themeTransitionCurve,
      color: isDark ? const Color(0xFF101412) : const Color(0xFFF3F5F1),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Settings'),
          centerTitle: true,
        ),
        body: BlocConsumer<AuthBloc, AuthState>(
          listenWhen: (previous, current) =>
              (previous is Authenticated && current is Unauthenticated) ||
              current is AuthError ||
              current is AuthLoading,
          listener: (context, state) {
            if (state is AuthError) {
              LoadingOverlay.hide();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.message)),
              );
            } else if (state is AuthLoading) {
              LoadingOverlay.show(context);
            } else if (state is Unauthenticated) {
              LoadingOverlay.hide();
              context.go('/dashboard');
            }
          },
          builder: (context, state) {
            if (state is AuthLoading) {
              return const Center(
                child: CustomLoadingIndicator(size: 140),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                // 1. APPEARANCE & DISPLAY
                _buildSectionHeader(
                  context: context,
                  title: 'APPEARANCE & DISPLAY',
                ),
                BlocBuilder<SettingsBloc, SettingsState>(
                  builder: (context, settingsState) {
                    return _buildGroupCard(
                      context: context,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                          child: Row(
                            children: [
                              _buildGradientIcon(
                                icon: Icons.palette_rounded,
                                gradientColors: const [Color(0xFF7C3AED), Color(0xFFA855F7)],
                                shadowColor: const Color(0xFFA855F7),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Theme',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    AnimatedDefaultTextStyle(
                                      duration: _themeTransitionDuration,
                                      curve: _themeTransitionCurve,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                      ),
                                      child: const Text('Select your preferred interface style'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                          child: AnimatedContainer(
                            duration: _themeTransitionDuration,
                            curve: _themeTransitionCurve,
                            height: 44,
                            padding: const EdgeInsets.all(3.5),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                              ),
                            ),
                            child: Row(
                              children: [
                                _buildThemeOption(
                                  context,
                                  title: 'System',
                                  icon: Icons.brightness_auto_rounded,
                                  mode: ThemeMode.system,
                                  currentMode: settingsState.themeMode,
                                  isDark: isDark,
                                ),
                                const SizedBox(width: 4),
                                _buildThemeOption(
                                  context,
                                  title: 'Light',
                                  icon: Icons.light_mode_rounded,
                                  mode: ThemeMode.light,
                                  currentMode: settingsState.themeMode,
                                  isDark: isDark,
                                ),
                                const SizedBox(width: 4),
                                _buildThemeOption(
                                  context,
                                  title: 'Dark',
                                  icon: Icons.dark_mode_rounded,
                                  mode: ThemeMode.dark,
                                  currentMode: settingsState.themeMode,
                                  isDark: isDark,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.04, end: 0);
                  },
                ),

                // 2. PREFERENCES
                _buildSectionHeader(
                  context: context,
                  title: 'PREFERENCES',
                ),
                BlocBuilder<SettingsBloc, SettingsState>(
                  builder: (context, settingsState) {
                    return _buildGroupCard(
                      context: context,
                      children: [
                        _buildActionTile(
                          context: context,
                          leadingIcon: _buildGradientIcon(
                            icon: Icons.attach_money_rounded,
                            gradientColors: const [Color(0xFFD97706), Color(0xFFF59E0B)],
                            shadowColor: const Color(0xFFF59E0B),
                          ),
                          title: 'Currency',
                          subtitle: settingsState.currencyCode,
                          trailingWidget: AnimatedContainer(
                            duration: _themeTransitionDuration,
                            curve: _themeTransitionCurve,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: (isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706)).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: (isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706)).withValues(alpha: 0.25),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  settingsState.currencyCode,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                    color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.unfold_more_rounded,
                                  size: 14,
                                  color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
                                ),
                              ],
                            ),
                          ),
                          onTap: () async {
                            await HapticFeedback.lightImpact();
                            if (!context.mounted) return;
                            final result = await CurrencyPickerBottomSheet.show(context, settingsState.currencyCode);
                            if (result != null && context.mounted) {
                              unawaited(HapticFeedback.selectionClick());
                              context.read<SettingsBloc>().add(UpdateCurrency(result));
                              final auth = context.read<AuthBloc>().state;
                              if (auth is! Authenticated) {
                                context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                              }
                            }
                          },
                        ),
                        _buildDivider(isDark),
                        _buildActionTile(
                          context: context,
                          leadingIcon: _buildGradientIcon(
                            icon: Icons.notifications_active_rounded,
                            gradientColors: const [Color(0xFF2563EB), Color(0xFF3B82F6)],
                            shadowColor: const Color(0xFF3B82F6),
                          ),
                          title: 'Notifications',
                          subtitle: 'Tap to customize chores, alarms & expense alerts',
                          trailingWidget: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                value: settingsState.notificationsEnabled,
                                activeThumbColor: const Color(0xFF10B981),
                                onChanged: (value) {
                                  HapticFeedback.selectionClick();
                                  context.read<SettingsBloc>().add(UpdateNotifications(value));
                                  NotificationPreferencesService.setMasterEnabled(value);
                                },
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: isDark ? Colors.white38 : Colors.black38,
                                size: 20,
                              ),
                            ],
                          ),
                          onTap: () {
                            NotificationPreferencesSheet.show(context);
                          },
                        ),
                      ],
                    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.04, end: 0);
                  },
                ),

                // 3. EXPERIENCE & SUPPORT
                _buildSectionHeader(
                  context: context,
                  title: 'EXPERIENCE & SUPPORT',
                ),
                _buildGroupCard(
                  context: context,
                  children: [
                    _SettleSmartProTile(
                      isDark: isDark,
                      tileBuilder: ({
                        required subtitle,
                        required trailingWidget,
                        required onTap,
                      }) => _buildActionTile(
                        context: context,
                        leadingIcon: _buildGradientIcon(
                          icon: Icons.workspace_premium_rounded,
                          gradientColors: const [Color(0xFF059669), Color(0xFF10B981)],
                          shadowColor: const Color(0xFF10B981),
                        ),
                        title: 'SettleSmart Pro',
                        subtitle: subtitle,
                        trailingWidget: trailingWidget,
                        onTap: onTap,
                      ),
                    ),
                    if (!isGuest) ...[
                      _buildDivider(isDark),
                      _buildActionTile(
                        context: context,
                        leadingIcon: _buildGradientIcon(
                          icon: Icons.sports_esports_rounded,
                          gradientColors: const [Color(0xFFD97706), Color(0xFFF59E0B)],
                          shadowColor: const Color(0xFFF59E0B),
                        ),
                        title: 'Notey Companion & Playground',
                        subtitle: 'Custom outfits, moods, mini-games & streaks',
                        trailingWidget: Icon(
                          Icons.chevron_right_rounded,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          context.pushNamed(RouteNames.mascot);
                        },
                      ),
                    ],
                    _buildDivider(isDark),
                    ValueListenableBuilder<bool>(
                      valueListenable: MascotFeatureFlag.notifier,
                      builder: (context, enabled, _) {
                        return _buildActionTile(
                          context: context,
                          leadingIcon: _buildGradientIcon(
                            icon: Icons.face_retouching_natural_rounded,
                            gradientColors: const [Color(0xFF10B981), Color(0xFF34D399)],
                            shadowColor: const Color(0xFF34D399),
                          ),
                          title: 'Notey Mascot Companion',
                          subtitle: enabled ? 'Active on Dashboard & Smart Budget' : 'Hidden from Dashboard & Smart Budget',
                          trailingWidget: Switch(
                            value: enabled,
                            activeThumbColor: const Color(0xFF10B981),
                            onChanged: (val) {
                              HapticFeedback.selectionClick();
                              MascotFeatureFlag.setEnabled(val);
                            },
                          ),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            MascotFeatureFlag.toggle();
                          },
                        );
                      },
                    ),
                    _buildDivider(isDark),
                    _buildActionTile(
                      context: context,
                      leadingIcon: _buildGradientIcon(
                        icon: Icons.auto_awesome_rounded,
                        gradientColors: const [Color(0xFFCFA44E), Color(0xFFE5C07B)],
                        shadowColor: const Color(0xFFE5C07B),
                      ),
                      title: 'Tour App',
                      subtitle: 'Experience the interactive walkthrough again',
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/dashboard');
                        }
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          TourService.reset();
                        });
                      },
                    ),
                    _buildDivider(isDark),
                    _buildTourSmartBudgetTile(context, isDark: isDark, isGuest: isGuest),
                    _buildDivider(isDark),
                    _buildActionTile(
                      context: context,
                      leadingIcon: _buildGradientIcon(
                        icon: Icons.help_outline_rounded,
                        gradientColors: const [Color(0xFF0F766E), Color(0xFF14B8A6)],
                        shadowColor: const Color(0xFF14B8A6),
                      ),
                      title: 'Help',
                      subtitle: 'Guides, tutorials & support',
                      onTap: () {
                        HapticFeedback.lightImpact();
                        context.pushNamed(RouteNames.help);
                      },
                    ),
                    _buildDivider(isDark),
                    _buildActionTile(
                      context: context,
                      leadingIcon: _buildGradientIcon(
                        icon: Icons.privacy_tip_outlined,
                        gradientColors: const [Color(0xFF059669), Color(0xFF10B981)],
                        shadowColor: const Color(0xFF10B981),
                      ),
                      title: 'Privacy Policy',
                      subtitle: 'How we protect your data & rights',
                      onTap: () {
                        HapticFeedback.lightImpact();
                        LegalPolicyViewer.showPrivacy(context);
                      },
                    ),
                    _buildDivider(isDark),
                    _buildActionTile(
                      context: context,
                      leadingIcon: _buildGradientIcon(
                        icon: Icons.description_outlined,
                        gradientColors: const [Color(0xFF2563EB), Color(0xFF3B82F6)],
                        shadowColor: const Color(0xFF3B82F6),
                      ),
                      title: 'Terms of Service',
                      subtitle: 'Rules & service agreement',
                      onTap: () {
                        HapticFeedback.lightImpact();
                        LegalPolicyViewer.showTerms(context);
                      },
                    ),
                    _buildDivider(isDark),
                    _buildActionTile(
                      context: context,
                      leadingIcon: _buildGradientIcon(
                        icon: Icons.receipt_long_outlined,
                        gradientColors: const [Color(0xFF7C3AED), Color(0xFF8B5CF6)],
                        shadowColor: const Color(0xFF8B5CF6),
                      ),
                      title: 'Refund Policy',
                      subtitle: 'Store in-app purchase & billing terms',
                      onTap: () {
                        HapticFeedback.lightImpact();
                        LegalPolicyViewer.showRefund(context);
                      },
                    ),
                    _buildDivider(isDark),
                    _buildActionTile(
                      context: context,
                      leadingIcon: _buildGradientIcon(
                        icon: Icons.info_outline_rounded,
                        gradientColors: const [Color(0xFF4338CA), Color(0xFF6366F1)],
                        shadowColor: const Color(0xFF6366F1),
                      ),
                      title: 'About SettleSmart',
                      subtitle: 'Version 1.0.0 • Business details',
                      onTap: () {
                        HapticFeedback.lightImpact();
                        showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(height: 8),
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF10B981).withValues(alpha: 0.3),
                                        blurRadius: 16,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 32),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'SettleSmart',
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'Version 1.0.0',
                                    style: TextStyle(
                                      color: Color(0xFF10B981),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'Smart collaborative expense splitting, household chores, and AI financial insights.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark ? Colors.white70 : const Color(0xFF64748B),
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                                  decoration: BoxDecoration(
                                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Column(
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Developer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                          Text('Shahryar Akhtar', style: TextStyle(fontSize: 12, color: Color(0xFF10B981), fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                      SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Support', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                          Text('settlesmart.app@gmail.com', style: TextStyle(fontSize: 12, color: Color(0xFF10B981))),
                                        ],
                                      ),
                                      SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Website', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                          Text('https://settle-smart.app', style: TextStyle(fontSize: 12, color: Color(0xFF3B82F6))),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '© 2026 SettleSmart Inc.\nAll rights reserved.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark ? Colors.white38 : Colors.black38,
                                  ),
                                ),
                              ],
                            ),
                            actions: [
                              Center(
                                child: TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.04, end: 0),

                // 4. ACCOUNT MANAGEMENT (Authenticated only)
                if (!isGuest) ...[
                  _buildSectionHeader(
                    context: context,
                    title: 'ACCOUNT MANAGEMENT',
                  ),
                  _buildGroupCard(
                    context: context,
                    children: [
                      _buildActionTile(
                        context: context,
                        leadingIcon: _buildGradientIcon(
                          icon: Icons.logout_rounded,
                          gradientColors: const [Color(0xFFD97706), Color(0xFFEA580C)],
                          shadowColor: const Color(0xFFEA580C),
                        ),
                        title: 'Sign Out',
                        subtitle: 'Log out of this device securely',
                        onTap: () {
                          HapticFeedback.lightImpact();
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                              title: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEA580C).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Icons.logout_rounded,
                                      color: Color(0xFFEA580C),
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  const Text('Sign Out?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                                ],
                              ),
                              content: const Text(
                                'Are you sure you want to sign out? Your cached data will remain secure on this device.',
                                style: TextStyle(fontSize: 14),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(dialogContext).pop(),
                                  child: Text(
                                    'Cancel',
                                    style: TextStyle(
                                      color: isDark ? Colors.white70 : const Color(0xFF64748B),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFEA580C),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    elevation: 0,
                                  ),
                                  onPressed: () {
                                    Navigator.of(dialogContext).pop();
                                    LoadingOverlay.show(context);
                                    context.read<AuthBloc>().add(const SignOutRequested());
                                  },
                                  child: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      _buildDivider(isDark),
                      _buildActionTile(
                        context: context,
                        isDestructive: true,
                        leadingIcon: _buildGradientIcon(
                          icon: Icons.delete_forever_rounded,
                          gradientColors: const [Color(0xFFDC2626), Color(0xFFEF4444)],
                          shadowColor: const Color(0xFFEF4444),
                        ),
                        title: 'Delete Account',
                        subtitle: 'Permanently wipe your data & account',
                        onTap: () {
                          HapticFeedback.lightImpact();
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => DeleteAccountDialog(
                              onConfirm: () {
                                LoadingOverlay.show(context);
                                context.read<AuthBloc>().add(const DeleteAccountRequested());
                              },
                            ),
                          );
                        },
                      ),
                    ],
                  ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.04, end: 0),
                ],

                const SizedBox(height: 28),
                Center(
                  child: Column(
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: _themeTransitionDuration,
                        curve: _themeTransitionCurve,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.38),
                        ),
                        child: const Text('SettleSmart • Version 1.0.0'),
                      ),
                      const SizedBox(height: 4),
                      AnimatedDefaultTextStyle(
                        duration: _themeTransitionDuration,
                        curve: _themeTransitionCurve,
                        style: TextStyle(
                          fontSize: 11,
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.25),
                        ),
                        child: const Text('Smart collaborative expense splitting'),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 350.ms),
              ],
            );
          },
        ),
      ),
    );
  }
}

class DeleteAccountDialog extends StatefulWidget {
  final VoidCallback onConfirm;

  const DeleteAccountDialog({super.key, required this.onConfirm});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  int _secondsRemaining = 10;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsRemaining > 1) {
        setState(() {
          _secondsRemaining--;
        });
      } else {
        _timer?.cancel();
        _timer = null;
        setState(() {
          _secondsRemaining = 0;
        });
        HapticFeedback.lightImpact();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.delete_forever_rounded,
              color: Color(0xFFEF4444),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          const Text('Delete Account?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This action cannot be undone. All your expenses, budgets, spaces, and personal data will be permanently wiped.',
            style: TextStyle(fontSize: 14, height: 1.35),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _secondsRemaining > 0
                  ? (isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9))
                  : const Color(0xFFEF4444).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _secondsRemaining > 0
                    ? (isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0))
                    : const Color(0xFFEF4444).withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                if (_secondsRemaining > 0) ...[
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      value: (10 - _secondsRemaining) / 10,
                      strokeWidth: 2,
                      color: const Color(0xFFEF4444),
                      backgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Delete unlocks in ${_secondsRemaining}s',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ] else ...[
                  const Icon(Icons.lock_open_rounded, size: 16, color: Color(0xFFEF4444)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Unlocked: Account deletion is now available.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: isDark ? Colors.white70 : const Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFEF4444),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.35),
            disabledForegroundColor: Colors.white.withValues(alpha: 0.6),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          onPressed: _secondsRemaining == 0
              ? () {
                  Navigator.of(context).pop();
                  widget.onConfirm();
                }
              : null,
          child: Text(
            _secondsRemaining > 0
                ? 'Delete Account (${_secondsRemaining}s)'
                : 'Delete Account',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

class _SettleSmartProTile extends StatefulWidget {
  final bool isDark;
  final Widget Function({
    required String subtitle,
    required Widget trailingWidget,
    required VoidCallback onTap,
  }) tileBuilder;

  const _SettleSmartProTile({
    required this.isDark,
    required this.tileBuilder,
  });

  @override
  State<_SettleSmartProTile> createState() => _SettleSmartProTileState();
}

class _SettleSmartProTileState extends State<_SettleSmartProTile> {
  late Future<bool> _isProFuture;

  @override
  void initState() {
    super.initState();
    _isProFuture = _fetchProStatus();
  }

  Future<bool> _fetchProStatus() async {
    if (!SubscriptionService.isConfigured) return false;
    return SubscriptionService.isPremium();
  }

  Future<void> _openPaywall() async {
    await HapticFeedback.lightImpact();
    if (!mounted) return;
    await PremiumGuard.showPaywall(context: context);
    if (!mounted) return;
    setState(() {
      _isProFuture = _fetchProStatus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isConfigured = SubscriptionService.isConfigured;
    return FutureBuilder<bool>(
      future: _isProFuture,
      builder: (context, snapshot) {
        final isPro = isConfigured && (snapshot.data ?? false);
        final badgeColor = isPro
            ? const Color(0xFF10B981)
            : (widget.isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706));
        final badgeText = isPro
            ? 'PRO ACTIVE'
            : (isConfigured ? '7-DAY TRIAL' : 'PREVIEW');
        final subtitle = isPro
            ? 'Subscription active · Tap to manage or restore'
            : 'Free ${SubscriptionService.freeTrialDays}-day trial · \$${SubscriptionService.monthlyIntroPriceUsd.toStringAsFixed(2)}/mo promo';

        return widget.tileBuilder(
          subtitle: subtitle,
          trailingWidget: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: badgeColor.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: isPro
                        ? const Color(0xFF10B981)
                        : (widget.isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309)),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: widget.isDark ? Colors.white54 : Colors.black45,
              ),
            ],
          ),
          onTap: _openPaywall,
        );
      },
    );
  }
}
