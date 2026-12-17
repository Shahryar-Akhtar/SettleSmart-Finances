import 'package:flutter/material.dart';
import '../../../../core/widgets/guest_guard.dart';
import '../domain/models/mascot_pose.dart';
import '../domain/models/tour_step.dart';
import '../domain/tour_registry.dart';
import '../presentation/mascots/mascot_stage.dart';

/// The 8 curated multi-page chapters for the SettleSmart onboarding tour,
/// guiding the user across Dashboard, Expenses, Chores, Friends, and Settings.
class TourChapters {
  static List<TourChapter> getChapters([BuildContext? context]) {
    final Size screenSize;
    if (context != null) {
      screenSize = MediaQuery.sizeOf(context);
    } else {
      screenSize = const Size(390, 844);
    }
    final double cardWidth = screenSize.width - 32;

    return [
      // Chapter 1: Welcome (Brand Intro) — Notey throws money, Twins juggle coins
      const TourChapter(
        id: 0,
        badgeText: '✦ WELCOME',
        title: 'Shared Expenses, Zero Stress',
        description:
            "Hi! I'm **Notey**, and these are the **Twins**! Welcome to your new financial sanctuary. We'll show you around your entire app in under 45 seconds.",
        mascotLayout: MascotStageLayout.duoNoteyAndTwins,
        noteyPose: NoteyPose.throwMoney,
        twinsPose: TwinsPose.coinJuggle,
        fx: TourFxType.sparkleBurst,
        isBrandScreen: true,
        targetTabIndex: 0,
      ),

      // Chapter 2: Smart Budget (Dashboard)
      TourChapter(
        id: 1,
        badgeText: '📊 SMART BUDGET',
        title: "Know What's Safe to Spend",
        description:
            'This card is your daily compass. Set a monthly target, and we calculate your exact **Safe-to-Spend today** so you never overspend by accident.',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.point,
        targetWidgetKey: TourRegistry.budgetCardKey,
        fallbackRect: Rect.fromLTWH(16, 116, cardWidth, 88),
        targetCornerRadius: 24.0,
        fx: TourFxType.sparkleBurst,
        targetTabIndex: 0,
      ),

      // Chapter 3: Instant Add & Scan (Dashboard)
      TourChapter(
        id: 2,
        badgeText: '⚡ QUICK ACTIONS',
        title: 'Snap, Scan, or Tap',
        description:
            'Got a receipt? Tap **Scan Receipt** and our AI reads the line items instantly. Or tap **Add Expense** to log groceries, bills, or coffees in seconds.',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.scan,
        targetWidgetKey: TourRegistry.quickActionsKey,
        fallbackRect: Rect.fromLTWH(16, 310, cardWidth, 100),
        targetCornerRadius: 18.0,
        fx: TourFxType.scanBeam,
        targetTabIndex: 0,
      ),

      // Chapter 4: Expenses Page (Tab 1)
      TourChapter(
        id: 3,
        badgeText: '💳 EXPENSES',
        title: 'Every Cent, Tracked',
        description:
            'All personal and household expenses live here. Filter by category, view monthly trends, or tap **Add Expense** to log your first transaction in seconds.',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.party,
        targetWidgetKey: TourRegistry.expensesFabKey,
        candidateKeys: [TourRegistry.expensesFabKey, TourRegistry.expensesEmptyAddKey],
        fallbackRect: Rect.fromLTWH(screenSize.width - 76, screenSize.height - 140, 60, 60),
        targetCornerRadius: 16.0,
        fx: TourFxType.sparkleBurst,
        targetTabIndex: 1, // Switch to Expenses Tab
      ),

      // Chapter 5: Chores Page (Tab 2)
      TourChapter(
        id: 4,
        badgeText: '🧹 CHORES & ROTATIONS',
        title: 'Fair Household Chores',
        description:
            'Assign chores, set rotating turns, and sync reminders with your household calendar. Tap **Add Chore** to schedule your first task!',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.point,
        targetWidgetKey: TourRegistry.choresFabKey,
        candidateKeys: [TourRegistry.choresFabKey, TourRegistry.choresEmptyAddKey],
        fallbackRect: Rect.fromLTWH(screenSize.width - 76, screenSize.height - 140, 60, 60),
        targetCornerRadius: 16.0,
        fx: TourFxType.sparkleBurst,
        targetTabIndex: 2, // Switch to Chores Tab
      ),

      // Chapter 6: Friends & Settle Up (Tab 3) — Twins juggle coins showing money flow
      TourChapter(
        id: 5,
        badgeText: (context != null && !GuestGuard.isAuthenticated(context))
            ? '🤝 FRIENDS & GROUPS'
            : '🤝 WHO OWES WHO',
        title: 'Fair, Friendly & Clear',
        description: (context != null && !GuestGuard.isAuthenticated(context))
            ? 'Track balances across **Friends** and **Space Groups**. The **Twins** automatically calculate who owes what so you can **Settle Up** with one tap!'
            : 'Add friends with a username tag or QR scan. The **Twins** automatically calculate who owes what, and you can **Settle Up** with one tap—zero awkward math!',
        mascotLayout: MascotStageLayout.twinsOnly,
        twinsPose: TwinsPose.coinJuggle,
        targetWidgetKey: (context != null && !GuestGuard.isAuthenticated(context))
            ? TourRegistry.guestFriendsPillKey
            : TourRegistry.friendsTagKey,
        fallbackRect: (context != null && !GuestGuard.isAuthenticated(context))
            ? Rect.fromLTWH(16, (MediaQuery.paddingOf(context).top + 56), cardWidth, 52)
            : Rect.fromLTWH(16, 92, cardWidth, 98),
        targetCornerRadius: 24.0,
        fx: TourFxType.coinArc,
        targetTabIndex: 3, // Switch to Friends Tab
      ),

      // Chapter 7: Spaces & Profile — Gemmy showers gems
      TourChapter(
        id: 6,
        badgeText: '🏠 SPACES & PROFILE',
        title: 'Spaces for Home, Trips & Flatmates',
        description:
            'Tap your **Profile** to manage **Spaces**—organize expenses for personal life, flatmates, or group trips. Create spaces, join with an invite code, and switch contexts effortlessly!',
        mascotLayout: MascotStageLayout.gemmyOnly,
        gemmyPose: GemmyPose.gemShower,
        targetWidgetKey: TourRegistry.profileAvatarKey,
        fallbackRect: const Rect.fromLTWH(16, 52, 48, 48),
        targetCornerRadius: 24.0,
        fx: TourFxType.gemTwinkle,
        targetTabIndex: 0, // Dashboard where Profile Avatar is located
      ),

      // Chapter 8: Final Celebration — Notey throws money, Twins party!
      const TourChapter(
        id: 7,
        badgeText: '🎉 READY',
        title: 'Your Journey Starts Here',
        description:
            "Everything is clean, organized, and ready for your first expense. Let's make managing money together **completely effortless**!",
        mascotLayout: MascotStageLayout.duoNoteyAndTwins,
        noteyPose: NoteyPose.throwMoney,
        twinsPose: TwinsPose.party,
        fx: TourFxType.confettiRain,
        isBrandScreen: true,
        isFinal: true,
        targetTabIndex: 0,
      ),
    ];
  }
}
