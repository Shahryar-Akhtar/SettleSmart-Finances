import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/router/route_names.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import '../../core/mascot_audio_haptic.dart';
import '../../core/mascot_dialogue_engine.dart';
import '../../core/mascot_session_manager.dart';
import '../../core/mascot_settings_service.dart';
import '../../core/mascot_streak_service.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';
import '../controllers/notey_animation_controller.dart';
import 'notey_mascot.dart';

/// A luxury companion card embedded into the Home Dashboard when the mascot
/// feature flag is enabled. Provides interactive Notey reactions, smart financial
/// dialogue based on active budget data, and one-tap access to games and wardrobe.
class MascotDashboardCard extends StatefulWidget {
  final BudgetData? budgetData;
  final bool? isGuest;

  const MascotDashboardCard({
    super.key,
    this.budgetData,
    this.isGuest,
  });

  @override
  State<MascotDashboardCard> createState() => _MascotDashboardCardState();
}

class _MascotDashboardCardState extends State<MascotDashboardCard>
    with TickerProviderStateMixin {
  late final NoteyAnimationController _controller;
  String _dialogue = 'Hello there! Tap me to play or say hi.';
  Timer? _initialSpeechTimer;
  bool _resolvedIsGuest = false;
  int _guestDialogueIndex = 0;

  bool _resolveIsGuest(BuildContext context, {required bool listen}) {
    if (widget.isGuest != null) return widget.isGuest!;
    try {
      final authState = listen
          ? context.watch<AuthBloc>().state
          : context.read<AuthBloc>().state;
      return authState is! Authenticated;
    } catch (_) {
      return MascotSessionManager.isGuestMode;
    }
  }

  @override
  void initState() {
    super.initState();
    _resolvedIsGuest = _resolveIsGuest(context, listen: false);
    _controller = NoteyAnimationController(vsync: this);
    _controller.setOutfit(
      _resolvedIsGuest ? const MascotOutfit() : MascotSettingsService.outfit,
    );
    if (!_resolvedIsGuest) {
      MascotStreakService.recordAppVisit();
    }
    MascotSettingsService.outfitNotifier.addListener(_syncOutfit);
    _evaluateMoodAndDialogue();

    _initialSpeechTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        _controller.say(_dialogue, duration: const Duration(seconds: 4));
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextGuest = _resolveIsGuest(context, listen: true);
    if (nextGuest != _resolvedIsGuest) {
      _resolvedIsGuest = nextGuest;
      _syncOutfit();
      _evaluateMoodAndDialogue();
      if (!_resolvedIsGuest) {
        MascotStreakService.recordAppVisit();
      }
    }
  }

  @override
  void didUpdateWidget(covariant MascotDashboardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isGuest != widget.isGuest) {
      final nextGuest = _resolveIsGuest(context, listen: false);
      if (nextGuest != _resolvedIsGuest) {
        _resolvedIsGuest = nextGuest;
        _syncOutfit();
        _evaluateMoodAndDialogue();
        if (!_resolvedIsGuest) {
          MascotStreakService.recordAppVisit();
        }
      }
    }
    if (oldWidget.budgetData != widget.budgetData) {
      _evaluateMoodAndDialogue();
    }
  }

  @override
  void dispose() {
    MascotSettingsService.outfitNotifier.removeListener(_syncOutfit);
    _initialSpeechTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _syncOutfit() {
    if (mounted) {
      _controller.setOutfit(
        _resolvedIsGuest ? const MascotOutfit() : MascotSettingsService.outfit,
      );
      setState(() {});
    }
  }

  void _evaluateMoodAndDialogue() {
    if (_resolvedIsGuest) {
      final guestLines = MascotDialogueEngine.generateDialogues(
        budgetData: null,
        isGuest: true,
      );
      _controller.setMood(
        MascotDialogueEngine.determineMood(
          budgetData: null,
          isGuest: true,
        ),
      );
      _dialogue = guestLines.isNotEmpty
          ? guestLines.first
          : 'Hi there! I am Notey. Sign in to unlock my full wardrobe & features!';
      return;
    }

    final now = DateTime.now();
    final hour = now.hour;
    final b = widget.budgetData;

    if (hour >= 22 || hour < 6) {
      _controller.setMood(MascotMood.sleepy);
      _dialogue = 'Rest well tonight. Your savings are safe! 🌙';
      return;
    }

    if (b != null && b.effectiveBudget > 0) {
      final ratio = b.spentThisMonth / b.effectiveBudget;
      if (ratio >= 1.0) {
        _controller.setMood(MascotMood.worried);
        _dialogue = 'Monthly limit reached! Careful with extra spends today. ⚠️';
      } else if (ratio >= 0.8) {
        _controller.setMood(MascotMood.worried);
        _dialogue = 'Budget is at ${(ratio * 100).toInt()}%! Keeping a close watch with you. 👀';
      } else if (ratio <= 0.4) {
        _controller.setMood(MascotMood.celebrate);
        _dialogue = 'Incredible financial discipline! Cruising well under budget. ✨';
      } else {
        _controller.setMood(MascotMood.happy);
        _dialogue = 'Balanced & steady! Everything looks right on track today. 🚀';
      }
    } else {
      _controller.setMood(MascotMood.happy);
      _dialogue = 'Ready to track your finances with style! Tap me to wave. 👋';
    }
  }

  void _onMascotTapped() {
    HapticFeedback.mediumImpact();
    MascotAudioHaptic.playBoing();

    if (_resolvedIsGuest) {
      final guestLines = MascotDialogueEngine.generateDialogues(
        budgetData: null,
        isGuest: true,
      );
      _guestDialogueIndex = (_guestDialogueIndex + 1) % guestLines.length;
      _controller.playWave(text: guestLines[_guestDialogueIndex]);
      setState(() {});
      return;
    }

    MascotStreakService.recordInteraction();
    final streak = MascotStreakService.streakNotifier.value;
    _controller.playWave(text: 'Day $streak streak! Always great to see you! ⭐');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 24.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF131A24),
                  const Color(0xFF0F161E),
                ]
              : [
                  const Color(0xFFFAFBFD),
                  const Color(0xFFF0F4F8),
                ],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : const Color(0xFF64748B).withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(18.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                  // Top bar: Mascot badge & Streak Pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.accentGold.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.accentGold.withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: AppColors.accentGold,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'COMPANION',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    color: isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!_resolvedIsGuest) ...[
                            const SizedBox(width: 8),
                            ValueListenableBuilder<int>(
                              valueListenable: MascotStreakService.streakNotifier,
                              builder: (context, streak, _) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFF10B981).withValues(alpha: 0.3),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('🔥', style: TextStyle(fontSize: 11)),
                                      const SizedBox(width: 4),
                                      Text(
                                        '$streak-Day Streak',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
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

                      // Playground link (signed-in accounts only)
                      if (!_resolvedIsGuest)
                        InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            context.pushNamed(RouteNames.mascot);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Playground',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark ? Colors.white70 : Colors.black87,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: isDark ? Colors.white60 : Colors.black54,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Mascot Row with Interactive Character & Dialogue Bubble
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Mascot Avatar
                      GestureDetector(
                        onTap: _onMascotTapped,
                        child: SizedBox(
                          width: 105,
                          height: 119,
                          child: NoteyMascot(
                            controller: _controller,
                            outfit: _resolvedIsGuest
                                ? const MascotOutfit()
                                : MascotSettingsService.outfit,
                            size: 105,
                            interactive: false,
                            showSpeechBubble: false,
                          ),
                        ),
                      ),

                      const SizedBox(width: 14),

                      // Speech Bubble & Quick buttons
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedBuilder(
                              animation: _controller,
                              builder: (context, _) {
                                final text = _controller.bubbleVisible && _controller.bubbleText.isNotEmpty
                                    ? _controller.bubbleText
                                    : _dialogue;
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(4),
                                      topRight: Radius.circular(16),
                                      bottomLeft: Radius.circular(16),
                                      bottomRight: Radius.circular(16),
                                    ),
                                    border: Border.all(
                                      color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    text,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      height: 1.35,
                                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                    side: BorderSide(
                                      color: AppColors.accentGold.withValues(alpha: 0.5),
                                      width: 0.9,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: _onMascotTapped,
                                  icon: const Icon(Icons.waving_hand_rounded, size: 13, color: AppColors.accentGold),
                                  label: const Text(
                                    'Say Hi',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                if (!_resolvedIsGuest)
                                  FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      context.pushNamed(RouteNames.mascot);
                                    },
                                    icon: const Icon(Icons.sports_esports_rounded, size: 13),
                                    label: const Text(
                                      'Games & Outfits',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ),
    );
  }
}
