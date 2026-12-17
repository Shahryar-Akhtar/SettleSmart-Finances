import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'sign_up_bottom_sheet.dart';
import 'package:homehq/core/services/subscription_service.dart';
import 'package:homehq/core/widgets/premium_guard.dart';

class GuestGuard {
  static const int maxGuestExpenses = 3;
  static const int maxGuestChores = 3;

  /// Returns the current number of demo expenses added by the guest.
  static int get guestExpenseCount {
    try {
      final inMemory = ExpenseCacheManager.getHouseholdExpenses('demo');
      if (inMemory.isNotEmpty) return inMemory.length;
      if (Hive.isBoxOpen('settings_box')) {
        final raw = Hive.box<dynamic>('settings_box').get('cached_expenses_demo');
        if (raw is List) return raw.length;
      }
      if (Hive.isBoxOpen('expenses_box')) {
        final raw = Hive.box<dynamic>('expenses_box').get('cached_expenses_demo');
        if (raw is List) return raw.length;
      }
    } catch (_) {}
    return 0;
  }

  /// Returns the current number of demo chores added by the guest.
  static int get guestChoreCount {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final raw = Hive.box<dynamic>('settings_box').get('cached_chores_demo');
        if (raw is List) return raw.length;
      }
    } catch (_) {}
    return 0;
  }

  /// Checks if a guest can add another expense (limit of 3).
  static bool canGuestAddExpense() {
    return guestExpenseCount < maxGuestExpenses;
  }

  /// Checks if a guest can add another chore (limit of 3).
  static bool canGuestAddChore() {
    return guestChoreCount < maxGuestChores;
  }

  /// Checks if the user is authenticated. If they are, executes the [action].
  /// If they are not (guest mode), shows the [SignUpBottomSheet].
  static Future<void> execute(BuildContext context, VoidCallback action) async {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final isPremium = await SubscriptionService.isPremium();
      if (isPremium) {
        action();
      } else {
        if (!context.mounted) return;
        await PremiumGuard.showPaywall(context: context);
        final isPremiumAfter = await SubscriptionService.isPremium();
        if (isPremiumAfter) {
          action();
        }
      }
    } else {
      await SignUpBottomSheet.show(context);
    }
  }

  /// Executes [action] to add an expense. In guest mode, allows up to 3 expenses;
  /// after 3, displays the [SignUpBottomSheet].
  static Future<void> executeAddExpense(BuildContext context, VoidCallback action) async {
    if (isAuthenticated(context)) {
      await execute(context, action);
    } else {
      if (canGuestAddExpense()) {
        action();
      } else {
        await SignUpBottomSheet.show(context);
      }
    }
  }

  /// Executes [action] to add a chore. In guest mode, allows up to 3 chores;
  /// after 3, displays the [SignUpBottomSheet].
  static Future<void> executeAddChore(BuildContext context, VoidCallback action) async {
    if (isAuthenticated(context)) {
      await execute(context, action);
    } else {
      if (canGuestAddChore()) {
        action();
      } else {
        await SignUpBottomSheet.show(context);
      }
    }
  }

  /// Returns true if the user is authenticated, false otherwise.
  static bool isAuthenticated(BuildContext context) {
    try {
      return context.read<AuthBloc>().state is Authenticated;
    } catch (_) {
      return false;
    }
  }
}
