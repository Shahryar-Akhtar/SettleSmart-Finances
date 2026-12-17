import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';

/// Service managing the completion status of the onboarding tour in Hive.
class TourService {
  static const String _boxName = 'settings_box';
  static const String _key = 'hasCompletedTour';

  /// In-memory mock for testing without touching disk Hive boxes.
  @visibleForTesting
  static bool? mockCompleted;

  /// In-memory cache to guarantee synchronous state transitions
  static bool? _completedInMemory;

  /// ValueNotifier allowing any screen (like Settings) to trigger the tour on-demand.
  static final ValueNotifier<bool> tourTriggerNotifier = ValueNotifier<bool>(false);

  /// Returns true if the user has already finished or skipped the onboarding tour.
  static bool get isCompleted {
    if (mockCompleted != null) return mockCompleted!;
    if (_completedInMemory != null) return _completedInMemory!;
    try {
      if (!Hive.isBoxOpen(_boxName)) return false;
      final box = Hive.box<dynamic>(_boxName);
      return box.get(_key, defaultValue: false) as bool;
    } catch (_) {
      return false;
    }
  }

  /// Marks the onboarding tour as completed so it won't display automatically again.
  static Future<void> markComplete() async {
    _completedInMemory = true;
    tourTriggerNotifier.value = false;
    if (mockCompleted != null) {
      mockCompleted = true;
      return;
    }
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box<dynamic>(_boxName) : await Hive.openBox<dynamic>(_boxName);
      await box.put(_key, true);
    } catch (_) {}
  }

  /// Triggers the onboarding tour to run (either on first launch or manually from Settings).
  static void startTour() {
    _completedInMemory = false;
    tourTriggerNotifier.value = true;
  }

  /// Resets the tour completion flag (allowing replaying from Settings).
  static Future<void> reset() async {
    _completedInMemory = false;
    tourTriggerNotifier.value = true;
    if (mockCompleted != null) {
      mockCompleted = false;
      return;
    }
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box<dynamic>(_boxName) : await Hive.openBox<dynamic>(_boxName);
      await box.delete(_key);
    } catch (_) {}
  }

  // --- SMART BUDGET HUB TOUR ---
  static const String _budgetKey = 'hasCompletedBudgetTour';
  static const String _guestBudgetTourKey = 'hasTriedGuestBudgetTour';

  /// In-memory mock for testing whether the guest user has tried the budget tour.
  @visibleForTesting
  static bool? mockGuestBudgetTourTried;

  /// In-memory mock for testing whether the user has created a smart budget.
  @visibleForTesting
  static bool? mockHasSmartBudget;

  /// In-memory mock for testing without touching disk Hive boxes.
  @visibleForTesting
  static bool? mockBudgetTourCompleted;

  /// ValueNotifier allowing BudgetHubPage (or Settings) to trigger the budget tour.
  static final ValueNotifier<bool> budgetTourTriggerNotifier = ValueNotifier<bool>(false);

  /// Returns true if the user has created a smart budget (monthly_budget > 0).
  static bool get hasSmartBudget {
    if (mockHasSmartBudget != null) return mockHasSmartBudget!;
    try {
      if (!Hive.isBoxOpen(_boxName)) return false;
      final box = Hive.box<dynamic>(_boxName);
      final budget = (box.get('monthly_budget', defaultValue: 0.0) as num?)?.toDouble() ?? 0.0;
      return budget > 0.0;
    } catch (_) {
      return false;
    }
  }

  /// Returns true if the user has already finished or skipped the budget tour.
  static bool get isBudgetTourCompleted {
    if (mockBudgetTourCompleted != null) return mockBudgetTourCompleted!;
    try {
      if (!Hive.isBoxOpen(_boxName)) return false;
      final box = Hive.box<dynamic>(_boxName);
      return box.get(_budgetKey, defaultValue: false) as bool;
    } catch (_) {
      return false;
    }
  }

  /// Marks the budget tour as completed.
  static Future<void> markBudgetTourComplete() async {
    if (mockBudgetTourCompleted != null) {
      mockBudgetTourCompleted = true;
      budgetTourTriggerNotifier.value = false;
      return;
    }
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box<dynamic>(_boxName) : await Hive.openBox<dynamic>(_boxName);
      await box.put(_budgetKey, true);
    } catch (_) {}
    budgetTourTriggerNotifier.value = false;
  }

  /// Triggers the budget tour to run.
  static void startBudgetTour() {
    budgetTourTriggerNotifier.value = false;
    budgetTourTriggerNotifier.value = true;
  }

  /// Resets the budget tour completion flag.
  static Future<void> resetBudgetTour() async {
    if (mockBudgetTourCompleted != null) {
      mockBudgetTourCompleted = false;
      budgetTourTriggerNotifier.value = false;
      budgetTourTriggerNotifier.value = true;
      return;
    }
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box<dynamic>(_boxName) : await Hive.openBox<dynamic>(_boxName);
      await box.delete(_budgetKey);
    } catch (_) {}
    budgetTourTriggerNotifier.value = false;
    budgetTourTriggerNotifier.value = true;
  }

  /// Returns true if the guest user has already opened or tried the budget tour.
  static bool get hasTriedGuestBudgetTour {
    if (mockGuestBudgetTourTried != null) return mockGuestBudgetTourTried!;
    try {
      if (!Hive.isBoxOpen(_boxName)) return false;
      final box = Hive.box<dynamic>(_boxName);
      return box.get(_guestBudgetTourKey, defaultValue: false) as bool;
    } catch (_) {
      return false;
    }
  }

  /// Marks that the guest user has tried the budget tour.
  static Future<void> markGuestBudgetTourTried() async {
    if (mockGuestBudgetTourTried != null) {
      mockGuestBudgetTourTried = true;
      return;
    }
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<dynamic>(_boxName)
          : await Hive.openBox<dynamic>(_boxName);
      await box.put(_guestBudgetTourKey, true);
    } catch (_) {}
  }
}
