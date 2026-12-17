import 'package:hive_ce/hive.dart';
import 'package:intl/intl.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import '../domain/models/mascot_enums.dart';

/// Intelligent dialogue & emotional reaction engine for SettleSmart's Mascot.
/// Dynamically evaluates the user's real-time financial atmosphere, spending pace,
/// budget discipline, and friend activity to generate genuine contextual connection.
class MascotDialogueEngine {
  MascotDialogueEngine._();

  /// Resolves the default currency symbol configured in user settings/profile (defaults to '$').
  static String resolveDefaultCurrencySymbol() {
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final code = Hive.box<dynamic>('settings_box').get('currencyCode', defaultValue: 'USD') as String;
        return NumberFormat.simpleCurrency(name: code).currencySymbol;
      }
    } catch (_) {}
    return r'$';
  }

  /// Determines the mascot's emotional facial state (happy, celebrate, worried, sleepy)
  /// directly based on the user's budget and spending atmosphere.
  static MascotMood determineMood({
    required BudgetData? budgetData,
    double spentToday = 0.0,
    int? customHour,
    bool isGuest = false,
  }) {
    final hour = customHour ?? DateTime.now().hour;

    // Late night / early morning sleepiness
    if (hour >= 22 || hour < 6) {
      return MascotMood.sleepy;
    }

    if (isGuest) {
      return MascotMood.happy;
    }

    if (budgetData == null || budgetData.effectiveBudget <= 0) {
      return MascotMood.happy;
    }

    final totalBudget = budgetData.effectiveBudget;
    final spent = budgetData.spentThisMonth;
    final daysLeft = budgetData.daysLeftInMonth;
    final now = DateTime.now();
    final totalDaysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysPassed = (totalDaysInMonth - daysLeft).clamp(1, totalDaysInMonth);
    final daysPassedRatio = daysPassed / totalDaysInMonth;
    final spentRatio = spent / totalBudget;

    // 1. Over budget limit (depressed / worried)
    if (spentRatio >= 1.0) {
      return MascotMood.worried;
    }

    // 2. High spending warning (>= 85% of budget)
    if (spentRatio >= 0.85) {
      return MascotMood.worried;
    }

    // 3. User's stellar scenario: High budget, low spending, days progressing
    // e.g., 75,000 PKR budget, only 10,000 PKR spent with month advancing
    if (spentRatio <= 0.35 && daysLeft <= 20) {
      return MascotMood.celebrate;
    }

    // 4. Spending pace significantly under expected daily target
    if (spentRatio < daysPassedRatio * 0.7) {
      return MascotMood.celebrate;
    }

    // 5. Steady, on-track healthy spending
    if (spentRatio <= daysPassedRatio * 1.15) {
      return MascotMood.happy;
    }

    // 6. Slightly elevated but not yet critical
    return MascotMood.happy;
  }

  /// Generates a pool of deeply contextual, lively dialogues that reflect
  /// the user's exact numbers, daily activity, and friends balance.
  static List<String> generateDialogues({
    required BudgetData? budgetData,
    String? currencySymbol,
    double spentToday = 0.0,
    int streakDays = 1,
    int? customHour,
    bool isGuest = false,
  }) {
    final activeCurrency = (currencySymbol != null && currencySymbol.isNotEmpty)
        ? currencySymbol
        : resolveDefaultCurrencySymbol();
    final hour = customHour ?? DateTime.now().hour;
    final list = <String>[];

    // Guest mode uses fresh visitor-only dialogues without user recognition or streaks
    if (isGuest) {
      if (hour >= 22 || hour < 6) {
        return [
          'Hi there, night owl! I\'m Notey, your SettleSmart companion! 🌙',
          'Taking a late-night tour in Guest Mode? Feel free to drag me around! ⭐',
          'Create a free account anytime so I can track your personal savings safely! 💤',
        ];
      }
      return [
        'Hi there! I\'m Notey, your financial companion! 👋',
        'Welcome to SettleSmart! Tap or drag me around while you explore.',
        'Curious how group splitting & Smart Budget work? Take a look around! 📊',
        'Double-tap me to see my airborne backflip! 🤸',
        'Try adding a sample expense to test live spending insights! 💡',
        'Sign up or log in anytime to keep me styled & unlock custom outfits ✨',
      ];
    }

    // Late night messages
    if (hour >= 22 || hour < 6) {
      list.addAll([
        'Rest well tonight. Your savings are locked and guarded! 🌙',
        'Sleep soundly! The numbers will be waiting right here for you. 💤',
        'Late night checking in? Don\'t stress, your funds are safe! ⭐',
      ]);
      return list;
    }

    // No budget set yet
    if (budgetData == null || budgetData.effectiveBudget <= 0) {
      list.addAll([
        'Ready to track your finances with style! Tap me to wave. 👋',
        'Set up your Smart Budget whenever you\'re ready to take full control! 🎯',
        'Day $streakDays streak! Every check-in builds financial clarity. 🔥',
        'Double-tap me to see my backflip! 🤸',
      ]);
      return list;
    }

    final totalBudget = budgetData.effectiveBudget;
    final spent = budgetData.spentThisMonth;
    final remaining = budgetData.remaining;
    final daysLeft = budgetData.daysLeftInMonth;
    final spentRatio = spent / totalBudget;
    final now = DateTime.now();
    final totalDaysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysPassed = (totalDaysInMonth - daysLeft).clamp(1, totalDaysInMonth);
    final daysPassedRatio = daysPassed / totalDaysInMonth;

    final formattedSpent = _formatAmount(activeCurrency, spent);
    final formattedTotal = _formatAmount(activeCurrency, totalBudget);
    final formattedRemaining = _formatAmount(activeCurrency, remaining);

    // 1. Stellar Savings / Under-budget Discipline (User's special case)
    if (spentRatio <= 0.35 && daysLeft <= 20) {
      list.add('$formattedSpent of $formattedTotal used with only $daysLeft days left? Elite discipline! 🌟');
      list.add('We have $formattedRemaining still safe and sound. You\'re crushing it! ✨');
      list.add('At this pace, your savings are unstoppable this month! 🚀');
    } else if (spentRatio < daysPassedRatio * 0.7) {
      list.add('Cruising way under pace! $formattedRemaining untouched in your reserves. 🏆');
      list.add('Incredible control! Your future self is thanking you right now. 💎');
    } else if (spentRatio >= 1.0) {
      // Over budget
      list.add('Monthly limit reached! Let\'s stick to essentials and recover together. 🛡️');
      list.add('Tough month, but tracking it honestly is half the victory! 🌟');
      list.add('Don\'t worry! We\'ll reset strong next cycle. One smart choice at a time. 💪');
    } else if (spentRatio >= 0.85) {
      // Caution
      final pct = (spentRatio * 100).toInt();
      list.add('Budget is at $pct%! Keeping a vigilant eye with you. 👀');
      list.add('Only $formattedRemaining remaining for $daysLeft days. Tread lightly! ⚠️');
    } else {
      // Normal healthy track
      list.add('Balanced & steady! $formattedRemaining remaining for $daysLeft days. 👍');
      list.add('Everything is right on track. Steady consistency is king! 👑');
    }

    // 2. Daily spending sync
    if (spentToday <= 0) {
      list.add('Zero spending logged today! Your wallet is resting peacefully. 🛋️');
      list.add('Not a single expense today — pure financial peace of mind. 🍃');
    } else {
      final formattedToday = _formatAmount(activeCurrency, spentToday);
      list.add('Logged $formattedToday today — every tracked expense keeps us sharp! 📊');
    }

    // 3. Friends & Debts sync
    if (budgetData.pendingReceivables > 0) {
      final formattedRec = _formatAmount(activeCurrency, budgetData.pendingReceivables);
      list.add('Friends still owe you $formattedRec — want me to gently nudge them? 💸');
    }

    // 4. Streak celebration
    list.add('Day $streakDays streak! Showing up every day builds real wealth. 🔥');

    // 5. Playful interactive prompts
    list.add('Double-tap me to see my airborne backflip! 🤸');
    list.add('Drag me around whenever you need a smile! 😄');

    return list;
  }

  static String _formatAmount(String symbol, double amount) {
    final clean = amount.abs().toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return '$symbol$clean';
  }
}
