import 'package:flutter/material.dart';

/// Registry holding GlobalKey targets for widgets highlighted during the onboarding tour.
class TourRegistry {
  static final GlobalKey budgetCardKey = GlobalKey(debugLabel: 'tour_budget_card');
  static final GlobalKey quickActionsKey = GlobalKey(debugLabel: 'tour_quick_actions');
  static final GlobalKey balanceCardKey = GlobalKey(debugLabel: 'tour_balance_card');
  static final GlobalKey spaceSwitcherKey = GlobalKey(debugLabel: 'tour_space_switcher');
  static final GlobalKey profileAvatarKey = GlobalKey(debugLabel: 'tour_profile_avatar');

  // Navigation tab targets
  static final GlobalKey dashboardTabKey = GlobalKey(debugLabel: 'tour_dashboard_tab');
  static final GlobalKey expensesTabKey = GlobalKey(debugLabel: 'tour_expenses_tab');
  static final GlobalKey expensesFabKey = GlobalKey(debugLabel: 'tour_expenses_fab');
  static final GlobalKey expensesEmptyAddKey = GlobalKey(debugLabel: 'tour_expenses_empty_add');
  static final GlobalKey choresTabKey = GlobalKey(debugLabel: 'tour_chores_tab');
  static final GlobalKey choresCalendarKey = GlobalKey(debugLabel: 'tour_chores_calendar');
  static final GlobalKey choresFabKey = GlobalKey(debugLabel: 'tour_chores_fab');
  static final GlobalKey choresEmptyAddKey = GlobalKey(debugLabel: 'tour_chores_empty_add');
  static final GlobalKey friendsTabKey = GlobalKey(debugLabel: 'tour_friends_tab');
  static final GlobalKey guestFriendsPillKey = GlobalKey(debugLabel: 'tour_guest_friends_pill');
  static final GlobalKey friendsTagKey = GlobalKey(debugLabel: 'tour_friends_tag');
  static final GlobalKey settingsKey = GlobalKey(debugLabel: 'tour_settings');

  // Smart Budget Hub targets
  static final GlobalKey budgetInsightsKey = GlobalKey(debugLabel: 'tour_budget_insights');
  static final GlobalKey budgetMainCardKey = GlobalKey(debugLabel: 'tour_budget_main_card');
  static final GlobalKey budgetSafeToSpendKey = GlobalKey(debugLabel: 'tour_budget_safe_to_spend');
  static final GlobalKey budgetGaugeKey = budgetMainCardKey; // Backwards compatibility
  static final GlobalKey budgetAnalyticsKey = GlobalKey(debugLabel: 'tour_budget_analytics');
  static final GlobalKey budgetExpensesKey = GlobalKey(debugLabel: 'tour_budget_expenses');
  static final GlobalKey budgetHistoryKey = budgetExpensesKey; // Backwards compatibility
  static final GlobalKey budgetVaultKey = GlobalKey(debugLabel: 'tour_budget_vault');
  static final GlobalKey budgetCategoriesKey = GlobalKey(debugLabel: 'tour_budget_categories');
  static final GlobalKey budgetFixedBillsKey = GlobalKey(debugLabel: 'tour_budget_fixed_bills');
  static final GlobalKey budgetSavingsKey = GlobalKey(debugLabel: 'tour_budget_savings');
}

