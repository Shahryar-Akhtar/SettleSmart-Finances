import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';
import '../../core/mascot_audio_haptic.dart';
import '../../core/mascot_dialogue_engine.dart';
import '../../core/mascot_session_manager.dart';
import '../../core/mascot_streak_service.dart';
import '../../core/mascot_settings_service.dart';
import '../controllers/notey_animation_controller.dart';
import 'notey_mascot.dart';

/// A seamless, living Mascot Companion for SettleSmart.
/// Lives directly on the Home Dashboard and the Smart Budget page without
/// any enclosing card containers or rigid button frames.
/// Provides full drag-and-drop physics, tap wave/hops, double-tap backflips,
/// hugging, and deep contextual dialogue synced with the user's finances.
class MascotCompanion extends StatefulWidget {
  final BudgetData? budgetData;
  final double spentToday;
  final String? currencySymbol;
  final double size;
  final bool? isGuest;

  const MascotCompanion({
    super.key,
    this.budgetData,
    this.spentToday = 0.0,
    this.currencySymbol,
    this.size = 155.0,
    this.isGuest,
  });

  @override
  State<MascotCompanion> createState() => _MascotCompanionState();
}

class _MascotCompanionState extends State<MascotCompanion>
    with TickerProviderStateMixin {
  late final NoteyAnimationController _controller;
  List<String> _dialogues = [];
  int _dialogueIndex = 0;
  Timer? _initialSpeechTimer;
  String? _lastCurrencySymbol;
  bool _resolvedIsGuest = false;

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

  String _resolveCurrencySymbol() {
    if (widget.currencySymbol != null && widget.currencySymbol!.isNotEmpty) {
      return widget.currencySymbol!;
    }
    try {
      return context.currencyFormatter.currencySymbol;
    } catch (_) {
      return MascotDialogueEngine.resolveDefaultCurrencySymbol();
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
    _syncAtmosphere();
    if (!_resolvedIsGuest) {
      MascotStreakService.recordAppVisit();
    }
    MascotSettingsService.moodBudgetNotifier.addListener(_syncAtmosphere);
    MascotSettingsService.outfitNotifier.addListener(_syncOutfit);

    _initialSpeechTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted && _dialogues.isNotEmpty) {
        _controller.say(_dialogues.first, duration: const Duration(seconds: 4));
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
      _syncAtmosphere();
      if (!_resolvedIsGuest) {
        MascotStreakService.recordAppVisit();
      }
    }
    final cur = _resolveCurrencySymbol();
    if (_lastCurrencySymbol != cur) {
      _lastCurrencySymbol = cur;
      _syncAtmosphere();
    }
  }

  @override
  void didUpdateWidget(covariant MascotCompanion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isGuest != widget.isGuest) {
      final nextGuest = _resolveIsGuest(context, listen: false);
      if (nextGuest != _resolvedIsGuest) {
        _resolvedIsGuest = nextGuest;
        _syncOutfit();
        _syncAtmosphere();
        if (!_resolvedIsGuest) {
          MascotStreakService.recordAppVisit();
        }
      }
    }
    if (oldWidget.budgetData != widget.budgetData ||
        oldWidget.spentToday != widget.spentToday ||
        oldWidget.currencySymbol != widget.currencySymbol) {
      _syncAtmosphere();
    }
  }

  @override
  void dispose() {
    MascotSettingsService.moodBudgetNotifier.removeListener(_syncAtmosphere);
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

  void _syncAtmosphere() {
    final now = DateTime.now();
    final isNight = now.hour >= 21 || now.hour < 6;
    final mood = MascotSettingsService.moodFollowsBudget
        ? MascotDialogueEngine.determineMood(
            budgetData: widget.budgetData,
            spentToday: widget.spentToday,
            isGuest: _resolvedIsGuest,
          )
        : (isNight ? MascotMood.sleepy : MascotMood.happy);
    _controller.setMood(mood);

    final streak =
        _resolvedIsGuest ? 0 : MascotStreakService.streakNotifier.value;
    _dialogues = MascotDialogueEngine.generateDialogues(
      budgetData: widget.budgetData,
      currencySymbol: _resolveCurrencySymbol(),
      spentToday: widget.spentToday,
      streakDays: streak,
      isGuest: _resolvedIsGuest,
    );
    _dialogueIndex = 0;
  }

  void _onMascotTapped() {
    HapticFeedback.lightImpact();
    MascotAudioHaptic.playBoing();

    // Persistently increment streak if first interaction today (signed-in only)
    if (!_resolvedIsGuest) {
      MascotStreakService.recordInteraction();
    }

    // Advance to next contextual financial dialogue
    if (_dialogues.isNotEmpty) {
      _dialogueIndex = (_dialogueIndex + 1) % _dialogues.length;
      final speech = _dialogues[_dialogueIndex];
      _controller.say(speech, duration: const Duration(seconds: 4));
    }

    _controller.playHop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Elegant Floating Streak Badge (hidden in Guest mode)
          if (!_resolvedIsGuest)
            ValueListenableBuilder<int>(
              valueListenable: MascotStreakService.streakNotifier,
              builder: (context, streak, _) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF10B981).withValues(alpha: 0.14)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.4 : 0.28),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: 0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 12)),
                      const SizedBox(width: 4),
                      Text(
                        '$streak-Day Streak',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

          // Full Interactive Mascot (Physics Drag, Tap, Backflip, Hug, Speech Bubble)
          Center(
            child: SizedBox(
              width: widget.size,
              height: widget.size * (270.0 / 240.0),
              child: NoteyMascot(
                controller: _controller,
                outfit: _resolvedIsGuest
                    ? const MascotOutfit()
                    : MascotSettingsService.outfit,
                size: widget.size,
                interactive: true,
                showSpeechBubble: true,
                onCustomTap: _onMascotTapped,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
