import 'package:flutter/material.dart';
import '../domain/models/mascot_pose.dart';
import '../domain/models/tour_step.dart';
import '../domain/tour_registry.dart';
import '../presentation/mascots/mascot_stage.dart';

/// The 10 curated walkthrough chapters for the Smart Budget Hub,
/// guiding the user through AI Insights, Monthly Budget Gauge, Safe-to-Spend,
/// Analytics, History, Vault, Category Micro-Budgets, Fixed Bills, and Savings Goal Buckets.
class BudgetTourChapters {
  static List<TourChapter> getChapters([BuildContext? context]) {
    final Size screenSize;
    if (context != null) {
      screenSize = MediaQuery.sizeOf(context);
    } else {
      screenSize = const Size(390, 844);
    }
    final double cardWidth = screenSize.width - 32;
    final double halfCardWidth = (cardWidth - 12) / 2;

    return [
      // Chapter 1: AI Spending Insights — Gemmy showers gems excitedly
      TourChapter(
        id: 0,
        badgeText: '🤖 AI SPENDING INSIGHTS',
        title: 'Intelligent Financial Forecasts',
        description:
            'Get instant AI analysis on your spending patterns, unusual charges, and smart recommendations to keep you comfortably under budget.',
        mascotLayout: MascotStageLayout.gemmyOnly,
        gemmyPose: GemmyPose.gemShower,
        targetWidgetKey: TourRegistry.budgetInsightsKey,
        fallbackRect: Rect.fromLTWH(16, 116, cardWidth, 68),
        targetCornerRadius: 16.0,
        fx: TourFxType.gemTwinkle,
      ),

      // Chapter 2: Monthly Budget Status & Limit Gauge — Notey points out current status
      TourChapter(
        id: 1,
        badgeText: '📊 MONTHLY BUDGET GAUGE',
        title: 'Total Spent & Progress Tracking',
        description:
            'Track your cumulative spending against your monthly limit. The live progress gauge alerts you as you approach your threshold, keeping you in complete control.',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.point,
        targetWidgetKey: TourRegistry.budgetMainCardKey,
        fallbackRect: Rect.fromLTWH(16, 196, cardWidth, 220),
        targetCornerRadius: 20.0,
        fx: TourFxType.sparkleBurst,
      ),

      // Chapter 3: Safe-to-Spend Daily Compass — Twins coin juggle
      TourChapter(
        id: 2,
        badgeText: '🎯 SAFE-TO-SPEND',
        title: 'Your Daily Spending Compass',
        description:
            'We dynamically calculate your exact **Safe-to-Spend** daily limit based on remaining days and fixed bills, so you always know what you can freely spend today.',
        mascotLayout: MascotStageLayout.twinsOnly,
        twinsPose: TwinsPose.coinJuggle,
        targetWidgetKey: TourRegistry.budgetSafeToSpendKey,
        fallbackRect: Rect.fromLTWH(16, 436, cardWidth, 180),
        targetCornerRadius: 20.0,
        fx: TourFxType.sparkleBurst,
      ),

      // Chapter 4: Analytics & Spending Trends
      TourChapter(
        id: 3,
        badgeText: '📈 SPENDING TRENDS',
        title: 'Analytics & Trend Forecasting',
        description:
            'Tap **View All** under Analytics to visualize spending trajectories, analyze multi-month trends, and explore category distributions across your spaces.',
        mascotLayout: MascotStageLayout.twinsOnly,
        twinsPose: TwinsPose.handoff,
        targetWidgetKey: TourRegistry.budgetAnalyticsKey,
        fallbackRect: Rect.fromLTWH(16, 636, halfCardWidth, 84),
        targetCornerRadius: 20.0,
        fx: TourFxType.sparkleBurst,
      ),

      // Chapter 5: All Previous Month Expenses & History
      TourChapter(
        id: 4,
        badgeText: '📜 EXPENSE HISTORY',
        title: 'All Previous Month Expenses',
        description:
            'Tap **View All** under My Expenses to review all your previous months\' statements, audit receipts, and inspect historical expense details.',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.readingGlasses,
        targetWidgetKey: TourRegistry.budgetExpensesKey,
        fallbackRect: Rect.fromLTWH(16 + halfCardWidth + 12, 636, halfCardWidth, 84),
        targetCornerRadius: 20.0,
        fx: TourFxType.sparkleBurst,
      ),

      // Chapter 6: SettleSmart Vault
      TourChapter(
        id: 5,
        badgeText: '🛡️ SETTLESMART VAULT',
        title: 'Home & Appliance Protection',
        description:
            'Keep all your appliance receipts, extended warranties, repair records, and service technician contacts organized in one secure vault.',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.readingGlasses,
        targetWidgetKey: TourRegistry.budgetVaultKey,
        fallbackRect: Rect.fromLTWH(16, 730, cardWidth, 72),
        targetCornerRadius: 16.0,
        fx: TourFxType.sparkleBurst,
      ),

      // Chapter 7: Category Micro-Budgets — Twins juggle coins
      TourChapter(
        id: 6,
        badgeText: '📊 MICRO-BUDGETS',
        title: 'Granular Category Caps',
        description:
            'Set custom spending limits for Groceries, Dining, Transit, and Shopping to ensure no single habit breaks your monthly plan.',
        mascotLayout: MascotStageLayout.twinsOnly,
        twinsPose: TwinsPose.coinJuggle,
        targetWidgetKey: TourRegistry.budgetCategoriesKey,
        fallbackRect: Rect.fromLTWH(16, 814, cardWidth, 72),
        targetCornerRadius: 16.0,
        fx: TourFxType.coinArc,
      ),

      // Chapter 8: Fixed Bills & Subscriptions
      TourChapter(
        id: 7,
        badgeText: '📅 FIXED BILLS',
        title: 'Rent & Automatic Subscriptions',
        description:
            'Add rent, utilities, Netflix, and recurring memberships. They are auto-deducted from your monthly pool so your remaining budget stays 100% accurate.',
        mascotLayout: MascotStageLayout.noteyOnly,
        noteyPose: NoteyPose.point,
        targetWidgetKey: TourRegistry.budgetFixedBillsKey,
        fallbackRect: Rect.fromLTWH(16, 898, cardWidth, 72),
        targetCornerRadius: 16.0,
        fx: TourFxType.sparkleBurst,
      ),

      // Chapter 9: Savings Goal Buckets — Gemmy showers golden gems
      TourChapter(
        id: 8,
        badgeText: '💰 SAVINGS GOAL BUCKETS',
        title: 'Lock In Your Rollover Surplus',
        description:
            'When you spend less than your budget, rollover savings are unlocked! Allocate your surplus into dedicated goal buckets like Vacations or Rainy Day funds.',
        mascotLayout: MascotStageLayout.gemmyOnly,
        gemmyPose: GemmyPose.gemShower,
        targetWidgetKey: TourRegistry.budgetSavingsKey,
        fallbackRect: Rect.fromLTWH(16, 982, cardWidth, 72),
        targetCornerRadius: 16.0,
        fx: TourFxType.gemTwinkle,
      ),

      // Chapter 10: Budget Ready Celebration — Notey throws money, Twins party!
      const TourChapter(
        id: 9,
        badgeText: '🎉 SMART & IN CONTROL',
        title: 'Your Financial Command Center',
        description:
            'Your personal and household finances are now powered by SettleSmart. Spend with clarity and watch your savings compound!',
        mascotLayout: MascotStageLayout.duoNoteyAndTwins,
        noteyPose: NoteyPose.throwMoney,
        twinsPose: TwinsPose.party,
        fx: TourFxType.confettiRain,
        isBrandScreen: true,
        isFinal: true,
      ),
    ];
  }
}
