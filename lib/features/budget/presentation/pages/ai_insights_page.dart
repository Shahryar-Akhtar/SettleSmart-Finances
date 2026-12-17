import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/core/services/gemini_service.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/core/theme/app_colors.dart';

class InsightCardData {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const InsightCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  });
}

class AIInsightsPage extends StatefulWidget {
  const AIInsightsPage({super.key});

  @override
  State<AIInsightsPage> createState() => _AIInsightsPageState();
}

class _AIInsightsPageState extends State<AIInsightsPage> {
  final BudgetService _budgetService = BudgetService();
  String _heroInsight = '';
  List<InsightCardData> _cards = [];
  bool _isLoading = true;
  bool _isAiRefining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generateInsight();
  }

  String _getHouseholdId() {
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded && hState.activeHouseholdId != null) {
      return hState.activeHouseholdId!;
    }
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      return authState.user.activeHouseholdId ??
          authState.user.personalHouseholdId ??
          '';
    }
    return '';
  }

  NumberFormat _formatter(String currency) {
    final fmt = NumberFormat.simpleCurrency(name: currency);
    fmt.maximumFractionDigits = 0;
    fmt.minimumFractionDigits = 0;
    return fmt;
  }

  String _computeLocalHeroInsight(BudgetData data, String currency) {
    final spent = data.spentThisMonth;
    final budget = data.monthlyBudget;
    final daysLeft = data.daysLeftInMonth;
    final categories = data.spentByCategoryThisMonth;

    if (spent == 0) {
      return 'Your spending for this month is looking completely fresh. Keep logging your expenses as they occur to stay in full control!';
    }

    String topCat = 'General';
    double topAmount = 0.0;
    categories.forEach((cat, amt) {
      if (amt > topAmount) {
        topAmount = amt;
        topCat = cat;
      }
    });

    final fmt = _formatter(currency);
    final topSpentStr = fmt.format(topAmount);

    if (budget > 0) {
      final remaining = (budget + data.rollover) - (data.fixedBillsTotal + spent);
      final percentUsed = (spent / budget) * 100;

      if (remaining > 0 && daysLeft > 0) {
        final dailyAllowance = remaining / daysLeft;
        final dailyStr = fmt.format(dailyAllowance);

        if (percentUsed > 80) {
          return "You've used ${percentUsed.toStringAsFixed(0)}% of your monthly budget. With $daysLeft days left, keeping daily spend around $dailyStr will help you finish the month strong!";
        } else {
          return "Pacing well! You have $dailyStr per day remaining for the next $daysLeft days. Your top expense category so far is $topCat ($topSpentStr).";
        }
      } else if (remaining <= 0) {
        return "You have reached your variable spending goal for the month. Focus on essential needs and pause non-critical $topCat expenses to minimize overflow.";
      }
    }

    return "So far this month, your largest spending category is $topCat at $topSpentStr. Maintaining steady habits over the remaining $daysLeft days will maximize your savings.";
  }

  List<InsightCardData> _buildStructuredCards({
    required BudgetData budgetData,
    required String currency,
    required List<Map<String, dynamic>> rawExpenses,
  }) {
    final fmt = _formatter(currency);
    final List<InsightCardData> list = [];
    final now = DateTime.now();
    final day = now.day;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final spent = budgetData.spentThisMonth;

    // 1. Pacing & Projection Card
    if (budgetData.effectiveBudget > 0 && day > 0) {
      final projected = (spent / day) * daysInMonth;
      if (projected > budgetData.effectiveBudget) {
        final over = projected - budgetData.effectiveBudget;
        list.add(InsightCardData(
          title: 'Current pace may exceed budget',
          subtitle: 'Based on recent spending, your estimated month-end total is ${fmt.format(projected)}—about ${fmt.format(over)} over budget.',
          icon: Icons.account_balance_wallet_rounded,
          color: const Color(0xFFEF4444),
        ));
      } else {
        final under = budgetData.effectiveBudget - projected;
        list.add(InsightCardData(
          title: 'Spending is on track with budget',
          subtitle: 'At your current pace, estimated month-end spend is ${fmt.format(projected)} (${fmt.format(under)} under budget).',
          icon: Icons.check_circle_rounded,
          color: const Color(0xFF10B981),
        ));
      }
    }

    // 2. Month-over-Month Velocity
    if (budgetData.spentLastMonth > 0) {
      final spentLast = budgetData.spentLastMonth;
      final diff = (spent - spentLast).abs();
      final pct = ((spent - spentLast) / spentLast * 100).round();

      if (spent <= spentLast) {
        list.add(InsightCardData(
          title: 'Spending is ${pct.abs()}% lower',
          subtitle: "You've recorded ${fmt.format(diff)} less than at this point last month.",
          icon: Icons.trending_down_rounded,
          color: const Color(0xFF10B981),
        ));
      } else {
        list.add(InsightCardData(
          title: 'Spending is ${pct.abs()}% higher',
          subtitle: "You've recorded ${fmt.format(diff)} more than at this point last month.",
          icon: Icons.trending_up_rounded,
          color: const Color(0xFFF59E0B),
        ));
      }
    }

    // 3. Small Expenses Leakage (The "Latte Factor")
    final double smallThreshold = (currency == 'PKR' || currency == 'INR') ? 500.0 : 15.0;
    final smallExpenses = rawExpenses.where((e) {
      final amt = double.tryParse(e['amount']?.toString() ?? '0') ?? 0.0;
      return amt > 0 && amt <= smallThreshold;
    }).toList();

    if (smallExpenses.length >= 2) {
      final smallTotal = smallExpenses.fold<double>(0.0, (sum, e) {
        return sum + (double.tryParse(e['amount']?.toString() ?? '0') ?? 0.0);
      });

      list.add(InsightCardData(
        title: 'Small expenses add up',
        subtitle: 'These ${smallExpenses.length} expenses each cost ${fmt.format(smallThreshold)} or less. Together, they total ${fmt.format(smallTotal)}.',
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFF3B82F6),
      ));
    }

    // 4. Data Hygiene Alert (Uncategorized expenses)
    final uncategorized = rawExpenses.where((e) {
      final cat = (e['category']?.toString() ?? '').toLowerCase().trim();
      return cat == 'other' || cat == 'general' || cat.isEmpty;
    }).toList();

    if (uncategorized.isNotEmpty) {
      final count = uncategorized.length;
      final title = count == 1
          ? '1 expense needs a category'
          : '$count expenses need a category';
      final subtitle = count == 1
          ? 'Giving this expense a specific category will make your spending breakdown accurate.'
          : 'Giving these expenses a specific category will make your spending breakdown accurate.';

      list.add(InsightCardData(
        title: title,
        subtitle: subtitle,
        icon: Icons.category_rounded,
        color: const Color(0xFFF97316),
        onTap: () {
          final now = DateTime.now();
          final start = DateTime(now.year, now.month, 1);
          final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
          context.pushNamed('personal_expenses', extra: {
            'startDate': start,
            'endDate': end,
            'category': 'Other',
          });
        },
      ));
    }

    // 5. Top Spending Category
    if (budgetData.spentByCategoryThisMonth.isNotEmpty) {
      String topCat = '';
      double topAmt = 0.0;
      budgetData.spentByCategoryThisMonth.forEach((cat, amt) {
        if (amt > topAmt) {
          topAmt = amt;
          topCat = cat;
        }
      });

      if (topAmt > 0) {
        final pct = spent > 0 ? ((topAmt / spent) * 100).round() : 0;
        final icon = AppColors.getCategoryIcon(topCat);

        list.add(InsightCardData(
          title: '$topCat is your largest spend',
          subtitle: '$topCat accounts for $pct% of your recorded spending this month (${fmt.format(topAmt)}).',
          icon: icon,
          color: AppColors.getCategoryColor(topCat),
        ));
      }
    }

    return list;
  }

  Future<void> _generateInsight({bool isRefresh = false}) async {
    if (!mounted) return;

    if (!isRefresh && _cards.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    } else {
      setState(() {
        _isAiRefining = true;
        _error = null;
      });
    }

    try {
      final householdId = _getHouseholdId();
      if (householdId.isEmpty) {
        throw Exception('No active space found. Please select or create a space.');
      }

      final budgetData = await _budgetService.computeBudgetData(householdId);
      final box = Hive.box<dynamic>('settings_box');
      final myCurrency = box.get('currencyCode', defaultValue: 'USD') as String;

      // Query raw expenses for micro-spend & category hygiene analysis
      List<Map<String, dynamic>> rawExpenses = [];
      try {
        final now = DateTime.now();
        final startOfMonth = DateTime(now.year, now.month, 1).toIso8601String();
        final List<dynamic> data = await Supabase.instance.client
            .from('expenses')
            .select('amount, category')
            .eq('household_id', householdId)
            .gte('date', startOfMonth);
        rawExpenses = List<Map<String, dynamic>>.from(data);
      } catch (_) {}

      // Generate structured cards immediately
      final cards = _buildStructuredCards(
        budgetData: budgetData,
        currency: myCurrency,
        rawExpenses: rawExpenses,
      );

      // Instant local baseline insight
      final localHero = _computeLocalHeroInsight(budgetData, myCurrency);

      // Display the entire UI INSTANTLY in sub-50ms
      if (mounted) {
        setState(() {
          if (_heroInsight.isEmpty) {
            _heroInsight = localHero;
          }
          _cards = cards;
          _isLoading = false;
          _isAiRefining = true;
        });
      }

      // Generate hero AI advice in background without blocking the UI
      final prompt = '''
You are a highly intelligent financial advisor for SettleSmart. 
Write a short, punchy, friendly 2-sentence actionable strategic insight for the user based on their budget:
- Currency: $myCurrency
- Monthly Budget: ${budgetData.monthlyBudget}
- Rollover: ${budgetData.rollover}
- Total Spent: ${budgetData.spentThisMonth}
- Top Category: ${jsonEncode(budgetData.spentByCategoryThisMonth)}
- Days Left: ${budgetData.daysLeftInMonth}

CRITICAL: Use $myCurrency for any currency symbols. Be concise, conversational, and direct. No markdown formatting.
''';

      try {
        final heroText = await GeminiService.generateText(
          prompt: prompt,
          timeout: const Duration(seconds: 8),
        );
        if (heroText.trim().isNotEmpty && mounted) {
          setState(() {
            _heroInsight = heroText.trim();
          });
        }
      } catch (e) {
        debugPrint('[AIInsightsPage] Background Gemini update fallback to rule engine: $e');
      } finally {
        if (mounted) {
          setState(() {
            _isAiRefining = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
          _isAiRefining = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0D120F) : const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: const Text('AI Spending Insights'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: _isLoading
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SettleSmartMascotLoader(
                      size: 140,
                      background: isDark
                          ? SettleSmartLoaderBackground.dark
                          : SettleSmartLoaderBackground.light,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Analyzing Spending Patterns',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.2,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ).animate().fadeIn(duration: 400.ms),
                    const SizedBox(height: 8),
                    Text(
                      'SettleSmart AI is reviewing your transactions, category distributions, and safe pacing...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        fontWeight: FontWeight.w400,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ).animate().fadeIn(duration: 500.ms),
                  ],
                ),
              ),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 64, color: theme.colorScheme.error),
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: _generateInsight,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  children: [
                    // Grand AI Strategic Advisor Hero Card (Large & High-Impact)
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  const Color(0xFF161F28),
                                  const Color(0xFF1D262B),
                                  const Color(0xFF182026),
                                ]
                              : [
                                  const Color(0xFFFFFBEB),
                                  const Color(0xFFFEF3C7),
                                  const Color(0xFFFDE68A),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFFFBBF24).withValues(alpha: 0.45)
                              : const Color(0xFFF59E0B).withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFEAB308).withValues(alpha: isDark ? 0.22 : 0.2),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header: AI Icon + Title & Badge
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: isDark
                                        ? [const Color(0xFFFACC15).withValues(alpha: 0.3), const Color(0xFFEAB308).withValues(alpha: 0.15)]
                                        : [const Color(0xFFF59E0B), const Color(0xFFD97706)],
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.auto_awesome_rounded,
                                  color: isDark ? const Color(0xFFFDE047) : Colors.white,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SETTLESMART INTELLIGENCE',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2,
                                        color: isDark ? const Color(0xFFFDE047) : const Color(0xFF92400E),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'AI Strategic Advisor',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.3,
                                        color: isDark ? Colors.white : const Color(0xFF78350F),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: (isDark ? const Color(0xFFFACC15) : const Color(0xFFF59E0B)).withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: (isDark ? const Color(0xFFFDE047) : const Color(0xFFD97706)).withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_isAiRefining)
                                      Padding(
                                        padding: const EdgeInsets.only(right: 5),
                                        child: SizedBox(
                                          width: 8,
                                          height: 8,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.5,
                                            color: isDark ? const Color(0xFFFDE047) : const Color(0xFFB45309),
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFFFDE047) : const Color(0xFFB45309),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _isAiRefining ? 'AI SYNCING' : 'LIVE ADVICE',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                        color: isDark ? const Color(0xFFFDE047) : const Color(0xFF92400E),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          // Subtle Elegant Divider
                          Divider(
                            color: (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)).withValues(alpha: 0.2),
                            height: 1,
                            thickness: 1,
                          ),

                          const SizedBox(height: 16),

                          // Prominent AI Briefing Message Body
                          Text(
                            _heroInsight,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w600,
                              height: 1.55,
                              letterSpacing: 0.1,
                              color: isDark ? const Color(0xFFFEF9C3) : const Color(0xFF713F12),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Smart Meta Footer inside the card
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.insights_rounded,
                                      size: 15,
                                      color: isDark ? const Color(0xFFFDE047).withValues(alpha: 0.8) : const Color(0xFF92400E),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Real-time spending analysis',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isDark ? const Color(0xFFFEF08A).withValues(alpha: 0.8) : const Color(0xFF92400E).withValues(alpha: 0.85),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: _isAiRefining ? null : () => _generateInsight(isRefresh: true),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: (isDark ? const Color(0xFFFDE047) : const Color(0xFF92400E)).withValues(alpha: 0.25),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_isAiRefining)
                                        SizedBox(
                                          width: 12,
                                          height: 12,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.5,
                                            color: isDark ? const Color(0xFFFDE047) : const Color(0xFF92400E),
                                          ),
                                        )
                                      else
                                        Icon(
                                          Icons.refresh_rounded,
                                          size: 14,
                                          color: isDark ? const Color(0xFFFDE047) : const Color(0xFF92400E),
                                        ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _isAiRefining ? 'Syncing...' : 'Refresh',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? const Color(0xFFFDE047) : const Color(0xFF92400E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.05),

                    const SizedBox(height: 24),

                    // Section Title: Key Insights
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Key Insights',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'What stands out in your recorded spending this month.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Structured Insight Cards List
                    ..._cards.asMap().entries.map((entry) {
                      final card = entry.value;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF161F28) : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.07)
                                : Colors.black.withValues(alpha: 0.05),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: card.onTap != null
                                ? () {
                                    HapticFeedback.lightImpact();
                                    card.onTap!();
                                  }
                                : null,
                            borderRadius: BorderRadius.circular(18),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Colored Icon Block
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: card.color.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(card.icon, color: card.color, size: 22),
                                  ),
                                  const SizedBox(width: 14),
                                  // Title & Subtitle
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          card.title,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: isDark ? Colors.white : Colors.black87,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          card.subtitle,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            height: 1.4,
                                            color: isDark ? Colors.white70 : Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (card.onTap != null) ...[
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 18,
                                      color: card.color,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ).animate().fadeIn(duration: 400.ms, delay: (100 * entry.key).ms).slideX(begin: 0.05);
                    }),

                    const SizedBox(height: 24),
                  ],
                ),
    );
  }
}
