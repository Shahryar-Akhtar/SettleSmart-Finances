import 'package:flutter/material.dart';
import '../../../core/mascot_streak_service.dart';
import '../../../core/mascot_game_service.dart';
import '../../controllers/notey_animation_controller.dart';

class DailyStreakCard extends StatefulWidget {
  final NoteyAnimationController noteyController;
  final void Function(String unlockId, String reason)? onUnlock;
  final List<String> unlockedItems;

  const DailyStreakCard({
    super.key,
    required this.noteyController,
    this.onUnlock,
    this.unlockedItems = const [],
  });

  @override
  State<DailyStreakCard> createState() => _DailyStreakCardState();
}

class _DailyStreakCardState extends State<DailyStreakCard> {
  @override
  void initState() {
    super.initState();
    _checkAndSyncStreak();
  }

  Future<void> _checkAndSyncStreak() async {
    final incremented = await MascotStreakService.recordAppVisit();
    final streak = MascotStreakService.streak;
    await MascotGameService.checkAndAwardStreakCoins(streak);

    if (mounted) {
      if (streak >= 3) {
        widget.onUnlock?.call('hat', '3-day streak');
      }
      if (streak >= 7) {
        widget.onUnlock?.call('shades', '7-day streak');
      }

      if (incremented) {
        widget.noteyController.playWave(text: 'Day $streak streak! Great to see you!');
      }
      setState(() {});
    }
  }

  String _formatWindowRemaining() {
    final remaining = MascotStreakService.timeRemainingInStreak();
    if (remaining <= Duration.zero) {
      return 'Expires at midnight';
    }
    final hours = remaining.inHours;
    final mins = remaining.inMinutes % 60;
    if (hours > 0) {
      return '$hours hrs left today';
    }
    return '$mins mins left today';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: MascotStreakService.streakNotifier,
      builder: (context, streakDays, _) {
        final filledDots = streakDays.clamp(0, 7);

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0B2E29),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF10B981).withValues(alpha: 0.28),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top title row & streak pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Daily streak',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Baloo 2',
                              color: Color(0xFFF5EFE0),
                            ),
                          ),
                        ),
                        SizedBox(width: 6),
                        Text('🔥', style: TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF34D399).withValues(alpha: 0.35),
                        width: 0.9,
                      ),
                    ),
                    child: Text(
                      _formatWindowRemaining(),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF6EE7B7),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Streak Count & 7 Circles
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$streakDays',
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Baloo 2',
                          color: Color(0xFFF6DFA4),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'day streak',
                        style: TextStyle(
                          color: Color(0xFFA9C0B8),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  // 7 Streak Dots
                  Row(
                    children: [
                      for (int i = 0; i < 7; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < filledDots
                                ? const Color(0xFF34D399)
                                : Colors.transparent,
                            border: Border.all(
                              color: i < filledDots
                                  ? const Color(0xFF34D399)
                                  : const Color(0xFF34D399).withValues(alpha: 0.25),
                              width: 2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
