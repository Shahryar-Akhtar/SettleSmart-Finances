import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import '../../core/mascot_session_manager.dart';
import '../../core/mascot_settings_service.dart';
import '../../core/mascot_streak_service.dart';
import '../../domain/models/mascot_outfit.dart';
import '../widgets/notey_mascot.dart';

/// Modal bottom sheet displaying all settings, controls, and shortcuts for the mascot.
class MascotSettingsBottomSheet extends StatelessWidget {
  final bool? isGuest;

  const MascotSettingsBottomSheet({super.key, this.isGuest});

  static Future<void> show(BuildContext context) {
    HapticFeedback.mediumImpact();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const MascotSettingsBottomSheet(),
    );
  }

  bool _resolveIsGuest(BuildContext context) {
    if (isGuest != null) return isGuest!;
    try {
      return context.watch<AuthBloc>().state is! Authenticated;
    } catch (_) {
      return MascotSessionManager.isGuestMode;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final effectiveIsGuest = _resolveIsGuest(context);

    return Material(
      color: Colors.transparent,
      child: DefaultTextStyle(
        style: const TextStyle(
          decoration: TextDecoration.none,
          fontFamily: 'Inter',
        ),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0B1F17) : const Color(0xFF063A28),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: const Color(0xFF10B981).withValues(alpha: 0.25),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 24,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          padding: EdgeInsets.only(
            top: 14,
            left: 20,
            right: 20,
            bottom: MediaQuery.paddingOf(context).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Top Mascot Header Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF047857), Color(0xFF065F46)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF34D399).withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      // Mini static Notey avatar preview
                      SizedBox(
                        width: 64,
                        height: 72,
                        child: effectiveIsGuest
                            ? const NoteyMascot(
                                size: 64,
                                outfit: MascotOutfit(),
                                interactive: false,
                                showSpeechBubble: false,
                              )
                            : ValueListenableBuilder<MascotOutfit>(
                                valueListenable: MascotSettingsService.outfitNotifier,
                                builder: (context, outfit, _) {
                                  return NoteyMascot(
                                    size: 64,
                                    outfit: outfit,
                                    interactive: false,
                                    showSpeechBubble: false,
                                  );
                                },
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            effectiveIsGuest
                                ? const Text(
                                    'Notey',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      decoration: TextDecoration.none,
                                    ),
                                  )
                                : ValueListenableBuilder<String>(
                                    valueListenable: MascotSettingsService.nameNotifier,
                                    builder: (context, name, _) {
                                      return Text(
                                        name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          decoration: TextDecoration.none,
                                        ),
                                      );
                                    },
                                  ),
                            const SizedBox(height: 3),
                            Text(
                              'Smart Budget Mascot Companion',
                              style: TextStyle(
                                color: const Color(0xFF6EE7B7).withValues(alpha: 0.9),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            if (!effectiveIsGuest) ...[
                              const SizedBox(height: 6),
                              ValueListenableBuilder<int>(
                                valueListenable: MascotStreakService.streakNotifier,
                                builder: (context, streak, _) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                          '🔥',
                                          style: TextStyle(
                                            fontSize: 11,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '$streak-Day Streak',
                                          style: const TextStyle(
                                            color: Color(0xFF6EE7B7),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Settings Section Header
                const Text(
                  'COMPANION CONTROLS',
                  style: TextStyle(
                    color: Color(0xFF34D399),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 10),

                // Settings Container Card
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.09),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Active on Dashboard & Smart Budget
                      ValueListenableBuilder<bool>(
                        valueListenable: MascotSettingsService.companionNotifier,
                        builder: (context, enabled, _) {
                          return _buildSwitchTile(
                            icon: Icons.smart_toy_rounded,
                            title: 'Active Companion',
                            subtitle: 'Visible on Dashboard & Smart Budget',
                            value: enabled,
                            onChanged: (val) =>
                                MascotSettingsService.setCompanionEnabled(val),
                          );
                        },
                      ),
                      _buildDivider(),

                      // Sound Effects
                      ValueListenableBuilder<bool>(
                        valueListenable: MascotSettingsService.soundNotifier,
                        builder: (context, enabled, _) {
                          return _buildSwitchTile(
                            icon: Icons.volume_up_rounded,
                            title: 'Sound Effects',
                            subtitle: 'Boing, squeaks, and landing effects',
                            value: enabled,
                            onChanged: (val) =>
                                MascotSettingsService.setSoundEnabled(val),
                          );
                        },
                      ),
                      _buildDivider(),

                      // Volume Slider Tile
                      ValueListenableBuilder<bool>(
                        valueListenable: MascotSettingsService.soundNotifier,
                        builder: (context, soundEnabled, _) {
                          return ValueListenableBuilder<double>(
                            valueListenable: MascotSettingsService.volumeNotifier,
                            builder: (context, volume, _) {
                              return _buildVolumeTile(
                                enabled: soundEnabled,
                                volume: volume,
                                onChanged: (val) {
                                  MascotSettingsService.setVolume(val);
                                },
                              );
                            },
                          );
                        },
                      ),
                      _buildDivider(),

                      // Haptic Feedback
                      ValueListenableBuilder<bool>(
                        valueListenable: MascotSettingsService.hapticNotifier,
                        builder: (context, enabled, _) {
                          return _buildSwitchTile(
                            icon: Icons.vibration_rounded,
                            title: 'Haptic Feedback',
                            subtitle: 'Physical vibration on taps and tricks',
                            value: enabled,
                            onChanged: (val) =>
                                MascotSettingsService.setHapticEnabled(val),
                          );
                        },
                      ),
                      _buildDivider(),

                      // Mood Follows Budget
                      ValueListenableBuilder<bool>(
                        valueListenable: MascotSettingsService.moodBudgetNotifier,
                        builder: (context, enabled, _) {
                          return _buildSwitchTile(
                            icon: Icons.mood_rounded,
                            title: 'Mood Follows Budget',
                            subtitle: 'Mood syncs to your safe-to-spend pace',
                            value: enabled,
                            onChanged: (val) =>
                                MascotSettingsService.setMoodFollowsBudget(val),
                          );
                        },
                      ),
                      _buildDivider(),

                      // Idle Antics & Expressions
                      ValueListenableBuilder<bool>(
                        valueListenable: MascotSettingsService.idleAnticsNotifier,
                        builder: (context, enabled, _) {
                          return _buildSwitchTile(
                            icon: Icons.animation_rounded,
                            title: 'Idle Expressions',
                            subtitle: 'Playful blinks and ambient swaying',
                            value: enabled,
                            onChanged: (val) =>
                                MascotSettingsService.setIdleAnticsEnabled(val),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                if (!effectiveIsGuest) ...[
                  // Actions Header
                  const Text(
                    'WARDROBE & PLAYGROUND',
                    style: TextStyle(
                      color: Color(0xFF34D399),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Button to Open Full Wardrobe / Playground
                  InkWell(
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push('/mascot');
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF065F46), Color(0xFF047857)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF34D399).withValues(alpha: 0.4),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.checkroom_rounded,
                            color: Color(0xFF6EE7B7),
                            size: 22,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Outfits, Wardrobe & Mini-Games',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Customize hats, glasses, scarves & play Coin Catch',
                                  style: TextStyle(
                                    color: Color(0xFFD1FAE5),
                                    fontSize: 11.5,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVolumeTile({
    required bool enabled,
    required double volume,
    required ValueChanged<double> onChanged,
  }) {
    final pct = (volume * 100).round();
    final IconData volIcon = !enabled || volume <= 0.01
        ? Icons.volume_off_rounded
        : volume < 0.5
            ? Icons.volume_down_rounded
            : Icons.volume_up_rounded;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  volIcon,
                  color: enabled ? const Color(0xFF34D399) : Colors.white38,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Volume Level',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    Text(
                      enabled ? '$pct%' : 'Muted (Sound Effects off)',
                      style: TextStyle(
                        color: enabled
                            ? const Color(0xFF6EE7B7)
                            : Colors.white.withValues(alpha: 0.4),
                        fontSize: 11,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: const Color(0xFF10B981),
              inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
              thumbColor: const Color(0xFF34D399),
              overlayColor: const Color(0xFF10B981).withValues(alpha: 0.2),
              trackHeight: 3.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: enabled ? volume : 0.0,
              min: 0.0,
              max: 1.0,
              onChanged: enabled
                  ? (val) {
                      onChanged(val);
                      if (val == 0.0 || val == 1.0 || (val * 10).round() != (volume * 10).round()) {
                        HapticFeedback.selectionClick();
                      }
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: const Color(0xFF34D399), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 11,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeThumbColor: const Color(0xFF34D399),
            activeTrackColor: const Color(0xFF047857),
            onChanged: (val) {
              HapticFeedback.lightImpact();
              onChanged(val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 1,
      thickness: 0.8,
      color: Colors.white.withValues(alpha: 0.07),
      indent: 14,
      endIndent: 14,
    );
  }
}
