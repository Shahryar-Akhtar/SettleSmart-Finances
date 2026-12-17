import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/mascot_audio_haptic.dart';
import '../../core/mascot_game_service.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';
import '../controllers/notey_animation_controller.dart';
import 'notey_mascot.dart';

enum MascotCelebrationType { settled, savingsGoal, receiptScan }

/// Luxury celebration dialogs powered by Notey for key milestone events:
/// 1. Settling a bill with a roommate/friend
/// 2. Reaching 100% of a savings goal bucket (unlocks the Gold Crown)
/// 3. AI OCR receipt scan reaction (chomp, eating, and burp sparkle)
class MascotCelebrationDialog extends StatefulWidget {
  final MascotCelebrationType type;
  final String? friendName;
  final String? goalName;
  final String? merchantName;
  final double? amount;
  final VoidCallback? onComplete;

  const MascotCelebrationDialog({
    super.key,
    required this.type,
    this.friendName,
    this.goalName,
    this.merchantName,
    this.amount,
    this.onComplete,
  });

  /// Displays the celebratory dialog when a bill/expense is marked as settled.
  static Future<void> showBillSettled(
    BuildContext context, {
    String? friendName,
    double? amount,
  }) async {
    MascotAudioHaptic.playFanfare();
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black54,
      builder: (ctx) => MascotCelebrationDialog(
        type: MascotCelebrationType.settled,
        friendName: friendName,
        amount: amount,
      ),
    );
  }

  /// Displays the milestone celebration dialog when a savings goal hits 100%.
  /// Automatically awards and unlocks the Gold Crown in Notey's wardrobe.
  static Future<void> showGoalReached(
    BuildContext context, {
    required String goalName,
    double? targetAmount,
  }) async {
    MascotAudioHaptic.playFanfare();
    // Unlock Gold Crown for hitting the savings goal
    await MascotGameService.unlockItem('crown');

    if (!context.mounted) return;
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black54,
      builder: (ctx) => MascotCelebrationDialog(
        type: MascotCelebrationType.savingsGoal,
        goalName: goalName,
        amount: targetAmount,
      ),
    );
  }

  /// Displays the interactive receipt scan reaction dialog where Notey chomps
  /// down the receipt with playful sound effects and burps sparkles.
  static Future<void> showReceiptScanReaction(
    BuildContext context, {
    required String merchantName,
    double? amount,
    VoidCallback? onComplete,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black54,
      builder: (ctx) => MascotCelebrationDialog(
        type: MascotCelebrationType.receiptScan,
        merchantName: merchantName,
        amount: amount,
        onComplete: onComplete,
      ),
    );
  }

  @override
  State<MascotCelebrationDialog> createState() => _MascotCelebrationDialogState();
}

class _MascotCelebrationDialogState extends State<MascotCelebrationDialog>
    with TickerProviderStateMixin {
  late final NoteyAnimationController _noteyController;

  @override
  void initState() {
    super.initState();
    _noteyController = NoteyAnimationController(vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      switch (widget.type) {
        case MascotCelebrationType.settled:
          _noteyController.playBackflip();
          _noteyController.say('Woohoo! All clear! 🎉');
          break;
        case MascotCelebrationType.savingsGoal:
          _noteyController.setOutfit(const MascotOutfit(head: HeadAccessory.crown));
          _noteyController.playCelebrate();
          _noteyController.say('You did it! 👑');
          break;
        case MascotCelebrationType.receiptScan:
          _noteyController.playScanReceipt(onComplete: () {
            widget.onComplete?.call();
          });
          break;
      }
    });
  }

  @override
  void dispose() {
    _noteyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    const emeraldPrimary = Color(0xFF10B981);

    final cardBg = isDark
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF11221B), Color(0xFF091410)],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFF0FDF4)],
          );

    final borderColor = isDark
        ? emeraldPrimary.withValues(alpha: 0.35)
        : emeraldPrimary.withValues(alpha: 0.25);

    String badgeText;
    IconData badgeIcon;
    String titleText;
    String subtitleText;
    String buttonText;

    switch (widget.type) {
      case MascotCelebrationType.settled:
        badgeText = 'ALL SETTLED UP';
        badgeIcon = Icons.check_circle_rounded;
        titleText = 'Bill Settled!';
        final friend = widget.friendName?.trim();
        subtitleText = friend != null && friend.isNotEmpty
            ? 'Awesome teamwork! The balance with $friend is completely squared away.'
            : 'Awesome teamwork! The balance is completely settled and squared away.';
        buttonText = 'Awesome!';
        break;

      case MascotCelebrationType.savingsGoal:
        badgeText = '100% GOAL ACHIEVED 👑';
        badgeIcon = Icons.military_tech_rounded;
        titleText = 'Savings Goal Reached!';
        final goal = widget.goalName ?? 'Savings';
        subtitleText =
            'Congratulations! You hit 100% of your "$goal" savings goal. Notey unlocked the Gold Crown in your Wardrobe!';
        buttonText = 'Celebrate!';
        break;

      case MascotCelebrationType.receiptScan:
        badgeText = 'AI RECEIPT DIGITIZED ✨';
        badgeIcon = Icons.document_scanner_rounded;
        titleText = 'Receipt Scanned!';
        final merchant = widget.merchantName?.trim();
        subtitleText = merchant != null && merchant.isNotEmpty
            ? 'Notey processed and organized all line items from $merchant.'
            : 'Notey processed and organized all line items from your receipt.';
        buttonText = 'Continue to Expense';
        break;
    }

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            decoration: BoxDecoration(
              gradient: cardBg,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: borderColor, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? emeraldPrimary.withValues(alpha: 0.22)
                      : Colors.black.withValues(alpha: 0.08),
                  blurRadius: 36,
                  spreadRadius: 2,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Dismiss button
                Positioned(
                  top: 14,
                  right: 14,
                  child: IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: isDark ? Colors.white60 : Colors.black45,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Badge Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: emeraldPrimary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: emeraldPrimary.withValues(alpha: 0.35),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(badgeIcon, color: emeraldPrimary, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              badgeText,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: emeraldPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Mascot Animation Rig
                      SizedBox(
                        height: 140,
                        child: Center(
                          child: NoteyMascot(
                            controller: _noteyController,
                            size: 115,
                            interactive: true,
                            showSpeechBubble: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Title
                      Text(
                        titleText,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),

                      // Subtitle
                      Text(
                        subtitleText,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: isDark ? Colors.white70 : Colors.black54,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 22),

                      // Action Button
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: emeraldPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).pop();
                          },
                          child: Text(
                            buttonText,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
