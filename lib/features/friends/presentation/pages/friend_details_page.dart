import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/utils/image_utils.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/data/models/household_member_model.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:homehq/features/expense/presentation/bloc/balance_bloc.dart';
import 'package:homehq/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_list_bloc.dart';
import 'package:homehq/features/mascot/presentation/widgets/mascot_celebration_dialog.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/friends/data/services/friend_mascot_stats_service.dart';
import 'package:homehq/features/mascot/presentation/widgets/notey_mascot.dart';
import 'package:homehq/features/mascot/domain/models/mascot_enums.dart';

class FriendDetailsPage extends StatefulWidget {
  final String friendId;
  final String friendName;
  final String currentUserId;
  final String? friendPhotoUrl;
  final double? initialBalance;
  final Map<String, double>? initialCurrencyBreakdown;

  const FriendDetailsPage({
    super.key,
    required this.friendId,
    required this.friendName,
    required this.currentUserId,
    this.friendPhotoUrl,
    this.initialBalance,
    this.initialCurrencyBreakdown,
  });

  @override
  State<FriendDetailsPage> createState() => _FriendDetailsPageState();
}

class _FriendDetailsPageState extends State<FriendDetailsPage> {
  List<ExpenseModel>? _sharedExpenses;
  bool _isLoading = true;
  double _netBalance = 0.0; // Converted to user's default currency (Positive = friend owes me, Negative = I owe friend)
  Map<String, double> _currencyBalances = {};
  double _totalSharedVolume = 0.0;
  Map<String, String> _householdNames = {};
  Map<String, String> _householdCurrencies = {};
  String? _primaryDebtHouseholdId;
  bool _hasPendingRequest = false;
  String _userCurrency = 'USD';
  StreamSubscription<ExpenseCreatedEvent>? _expenseCreatedSub;
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;

  NumberFormat _formatFor(String? currencyCode) {
    final code = (currencyCode != null && currencyCode.isNotEmpty) ? currencyCode : _userCurrency;
    final format = NumberFormat.simpleCurrency(name: code);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    return format;
  }

  String? _buildBreakdownText() {
    final nonZero = _currencyBalances.entries.where((e) => e.value.abs() > 0.01).toList();
    if (nonZero.isEmpty) return null;
    if (nonZero.length == 1 && nonZero.first.key == _userCurrency) {
      return null;
    }

    final hasPositive = nonZero.any((entry) => entry.value > 0.01);
    final hasNegative = nonZero.any((entry) => entry.value < -0.01);

    final parts = nonZero.map((e) {
      final formatted = _formatFor(e.key).format(e.value.abs());
      if (hasPositive && hasNegative) {
        return e.value > 0.01 ? '+$formatted' : '-$formatted';
      }
      return formatted;
    }).toList();

    return '(${parts.join(' • ')})';
  }

  @override
  void initState() {
    super.initState();
    FriendMascotStatsService.initializeRealtimeSync();
    unawaited(FriendMascotStatsService.fetchFriendStats(widget.friendId));
    if (widget.initialBalance != null) {
      _netBalance = widget.initialBalance!;
    }
    if (widget.initialCurrencyBreakdown != null) {
      _currencyBalances = Map<String, double>.from(widget.initialCurrencyBreakdown!);
    }

    _loadFromCache(_userCurrency, shouldSetState: false);

    _expenseCreatedSub = AppEventBus.on<ExpenseCreatedEvent>().listen((event) {
      if (event.expense != null) {
        ExpenseCacheManager.saveExpenses([ExpenseModel.fromEntity(event.expense!)]);
      }
      if (mounted) _loadFromCache(_userCurrency);
    });

    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((event) {
      if (event.expenseId.isNotEmpty) {
        ExpenseCacheManager.removeExpense(event.expenseId);
      }
      if (mounted) _loadFromCache(_userCurrency);
    });

    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (mounted) {
        _loadFromCache(_userCurrency);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadSharedHistory();
      }
    });
  }

  @override
  void dispose() {
    _expenseCreatedSub?.cancel();
    _expenseDeletedSub?.cancel();
    _expensesSyncedSub?.cancel();
    super.dispose();
  }

  void _applyExpensesAndHouseholds({
    required List<ExpenseModel> allExpenses,
    required Map<String, String> hhMap,
    required Map<String, String> hhCurrencies,
    required String userCurr,
    bool shouldSetState = true,
  }) {
    final shared = <ExpenseModel>[];
    final allSharedAndSettlements = <ExpenseModel>[];

    for (final exp in allExpenses) {
      if (exp.category.trim().toLowerCase() == 'settlement' ||
          exp.title.trim().toLowerCase() == 'payment') {
        continue;
      }
      final bool friendPaid = exp.paidBy.containsKey(widget.friendId);
      final bool friendSplit = exp.splits.containsKey(widget.friendId);
      
      final bool iPaid = exp.paidBy.containsKey(widget.currentUserId);
      final bool iSplit = exp.splits.containsKey(widget.currentUserId);

      if ((friendPaid || friendSplit) && (iPaid || iSplit)) {
        shared.add(exp);
        if (!exp.isSettled) {
          allSharedAndSettlements.add(exp);
        }
      }
    }

    final Map<String, double> currencyBalances = {};
    final Map<String, double> hhNetDebts = {};

    for (final hhId in hhCurrencies.keys) {
      final expCurrency = hhCurrencies[hhId] ?? 'USD';
      final hhExpenses = allExpenses.where((e) => e.householdId == hhId).toList();
      if (hhExpenses.isEmpty) continue;

      final members = <HouseholdMember>[];
      try {
        if (Hive.isBoxOpen('settings_box')) {
          final box = Hive.box<dynamic>('settings_box');
          final raw = box.get('cached_members_$hhId');
          if (raw is List) {
            for (final m in raw) {
              if (m is Map) {
                final map = Map<String, dynamic>.from(m);
                members.add(HouseholdMemberModel.fromJson(map));
              }
            }
          }
        }
      } catch (_) {}

      if (members.isEmpty) {
        final uids = <String>{widget.currentUserId, widget.friendId};
        for (final exp in hhExpenses) {
          uids.addAll(exp.paidBy.keys);
          uids.addAll(exp.splits.keys);
        }
        for (final uid in uids) {
          members.add(HouseholdMember(
            uid: uid,
            displayName: uid == widget.currentUserId ? 'You' : uid,
            email: '',
            role: 'member',
          ));
        }
      }

      List<Map<String, dynamic>> settlements = const [];
      try {
        settlements = sl<SettlementService>().getCachedCompletedSettlements(hhId);
      } catch (_) {}

      // Calculate the space balances using the exact GetBalances algorithm
      final calculatedBalances = GetBalances.calculateBalances(
        hhExpenses,
        members,
        settlements: settlements,
      );

      for (final b in calculatedBalances) {
        if (b.toUserId == widget.currentUserId && b.fromUserId == widget.friendId) {
          // Friend owes current user
          currencyBalances[expCurrency] = (currencyBalances[expCurrency] ?? 0.0) + b.amount;
          hhNetDebts[hhId] = (hhNetDebts[hhId] ?? 0.0) + b.amount;
        } else if (b.fromUserId == widget.currentUserId && b.toUserId == widget.friendId) {
          // Current user owes friend
          currencyBalances[expCurrency] = (currencyBalances[expCurrency] ?? 0.0) - b.amount;
          hhNetDebts[hhId] = (hhNetDebts[hhId] ?? 0.0) - b.amount;
        }
      }
    }

    double convertedNetBalance = 0.0;
    currencyBalances.forEach((currency, balance) {
      convertedNetBalance += CurrencyExchangeService.convert(balance, currency, userCurr);
    });

    double totalVolumeInUserCurrency = 0.0;
    for (final exp in shared) {
      final expCurr = hhCurrencies[exp.householdId] ?? 'USD';
      totalVolumeInUserCurrency += CurrencyExchangeService.convert(exp.amount, expCurr, userCurr);
    }

    String? primaryDebtHhId;
    double maxDebtAbs = 0.0;
    for (final entry in hhNetDebts.entries) {
      if (entry.value.abs() > 0.01 && entry.value.abs() > maxDebtAbs) {
        maxDebtAbs = entry.value.abs();
        primaryDebtHhId = entry.key;
      }
    }
    primaryDebtHhId ??= hhMap.keys.firstOrNull;

    if (shouldSetState && mounted) {
      setState(() {
        _sharedExpenses = shared;
        _netBalance = convertedNetBalance;
        _currencyBalances = currencyBalances;
        _totalSharedVolume = totalVolumeInUserCurrency;
        _householdNames = hhMap;
        _householdCurrencies = hhCurrencies;
        _primaryDebtHouseholdId = primaryDebtHhId;
        _userCurrency = userCurr;
        _isLoading = false;
      });
    } else {
      _sharedExpenses = shared;
      _netBalance = convertedNetBalance;
      _currencyBalances = currencyBalances;
      _totalSharedVolume = totalVolumeInUserCurrency;
      _householdNames = hhMap;
      _householdCurrencies = hhCurrencies;
      _primaryDebtHouseholdId = primaryDebtHhId;
      _userCurrency = userCurr;
      _isLoading = false;
    }

    if (primaryDebtHhId != null && convertedNetBalance < -0.01) {
      sl<SettlementService>()
          .hasPendingRequest(primaryDebtHhId, widget.friendId)
          .then((hasPending) {
        if (mounted) {
          setState(() => _hasPendingRequest = hasPending);
        }
      }).catchError((_) {});
    }
  }

  void _loadFromCache(String userCurr, {bool shouldSetState = true}) {
    try {
      final hhMap = <String, String>{};
      final hhCurrencies = <String, String>{};
      final allExpenses = <ExpenseModel>[];

      // 1. Instantly read households from HouseholdBloc state (already in RAM)
      try {
        final hState = context.read<HouseholdBloc>().state;
        if (hState is HouseholdsLoaded) {
          for (final h in hState.households) {
            hhMap[h.id] = h.name;
            hhCurrencies[h.id] = h.currency;
          }
        }
      } catch (_) {}

      // Fallback: check Hive settings_box
      if (hhMap.isEmpty && Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final rawHh = box.get('cached_households_${widget.currentUserId}') ?? box.get('cached_households');
        if (rawHh is List) {
          for (final h in rawHh) {
            final m = Map<String, dynamic>.from(h as Map);
            final id = m['id']?.toString() ?? '';
            hhMap[id] = m['name']?.toString() ?? 'Space';
            hhCurrencies[id] = m['currency']?.toString() ?? 'USD';
          }
        }
      }

      // 2. Load cached expenses from RAM via ExpenseCacheManager (<0.1ms)
      final ramExpenses = ExpenseCacheManager.getAllCachedExpenses();
      if (ramExpenses.isNotEmpty) {
        allExpenses.addAll(ramExpenses);
        for (final exp in ramExpenses) {
          if (exp.householdId.isNotEmpty) {
            hhCurrencies.putIfAbsent(exp.householdId, () => 'USD');
            hhMap.putIfAbsent(exp.householdId, () => 'Space');
          }
        }
      }

      // 3. Always merge cached expenses across all households in Hive 'expenses_box'
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        final existingIds = allExpenses.map((e) => e.id).toSet();
        for (final key in box.keys) {
          final keyStr = key.toString();
          if (keyStr.startsWith('cached_expenses_')) {
            final hhId = keyStr.substring('cached_expenses_'.length);
            if (hhId.isNotEmpty) {
              hhCurrencies.putIfAbsent(hhId, () => 'USD');
              hhMap.putIfAbsent(hhId, () => 'Space');
              final rawExp = box.get(keyStr);
              if (rawExp is List) {
                for (final e in rawExp) {
                  if (e is Map) {
                    try {
                      final m = ExpenseModel.fromJson(Map<dynamic, dynamic>.from(e));
                      if (!existingIds.contains(m.id)) {
                        allExpenses.add(m);
                        existingIds.add(m.id);
                      }
                    } catch (_) {}
                  }
                }
              }
            }
          }
        }
      }

      if (allExpenses.isNotEmpty || hhMap.isNotEmpty) {
        _applyExpensesAndHouseholds(
          allExpenses: allExpenses,
          hhMap: hhMap,
          hhCurrencies: hhCurrencies,
          userCurr: userCurr,
          shouldSetState: shouldSetState,
        );
      }
    } catch (_) {}
  }

  Future<void> _loadSharedHistory() async {
    String userCurr = 'USD';
    if (mounted) {
      final settingsState = context.read<SettingsBloc>().state;
      userCurr = settingsState.currencyCode;
    }

    // 1. Immediately display cached shared expenses & balances (0ms latency, works offline)
    _loadFromCache(userCurr);

    try {
      final supabase = Supabase.instance.client;
      // Fetch households user belongs to
      final hhData = await supabase
          .from('household_members')
          .select('household_id, households(id, name, currency)')
          .eq('user_id', widget.currentUserId);
      final hhMap = <String, String>{};
      final hhCurrencies = <String, String>{};
      for (final row in hhData) {
        final h = row['households'] as Map<String, dynamic>?;
        if (h != null) {
          final hid = h['id']?.toString() ?? '';
          if (hid.isNotEmpty) {
            hhMap[hid] = (h['name'] as String?) ?? 'Space';
            hhCurrencies[hid] = (h['currency'] as String?) ?? 'USD';
          }
        }
      }

      final hhIds = hhCurrencies.keys.toList();
      final allExpenses = <ExpenseModel>[];
      if (hhIds.isNotEmpty) {
        final response = await supabase
            .from('expenses')
            .select()
            .inFilter('household_id', hhIds)
            .order('date', ascending: false);

        allExpenses.addAll(response.map((e) => ExpenseModel.fromSupabase(e)));

        try {
          await Future.wait(hhIds.map((hid) => sl<SettlementService>().getCompletedSettlements(hid)));
        } catch (_) {}
      }

      _applyExpensesAndHouseholds(
        allExpenses: allExpenses,
        hhMap: hhMap,
        hhCurrencies: hhCurrencies,
        userCurr: userCurr,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMarkAsPaidDialog(BuildContext context, String householdId, double amount) {
    showDialog<void>(
      context: context,
      builder: (context) {
        bool isLoading = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final formatted = _formatFor(_userCurrency).format(amount);
            return PopScope(
              canPop: !isLoading,
              child: AlertDialog(
                title: const Text('Mark as Paid'),
                content: Text('Confirm that ${widget.friendName} has paid you $formatted?'),
                actions: [
                  FilledButton(
                    onPressed: isLoading
                        ? null
                        : () async {
                            setDialogState(() => isLoading = true);
                            try {
                              await sl<SettlementService>().markAsPaid(
                                householdId: householdId,
                                paidBy: widget.friendId,
                                amount: amount,
                              );
                              if (context.mounted) {
                                Navigator.pop(context);
                                unawaited(
                                  MascotCelebrationDialog.showBillSettled(
                                    context,
                                    friendName: widget.friendName,
                                    amount: amount,
                                  ),
                                );
                                unawaited(_loadSharedHistory());
                                try {
                                  context.read<BalanceBloc>().add(LoadBalancesEvent(householdId));
                                } catch (_) {}
                                try {
                                  context.read<DashboardBloc>().add(LoadDashboard(householdId));
                                } catch (_) {}
                                try {
                                  context.read<ExpenseListBloc>().add(LoadExpenses(householdId));
                                } catch (_) {}
                              }
                            } catch (e) {
                              setDialogState(() => isLoading = false);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error: $e')),
                                );
                              }
                            }
                          },
                    child: isLoading
                        ? const CustomLoadingIndicator.button(size: 32)
                        : const Text('Confirm'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showSettleUpDialog(BuildContext context, String householdId, double amount) {
    showDialog<void>(
      context: context,
      builder: (context) {
        bool isLoading = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final formatted = _formatFor(_userCurrency).format(amount);
            return AlertDialog(
              title: Text('Settle Up with ${widget.friendName}'),
              content: Text(
                'Send a request to ${widget.friendName} to confirm you paid $formatted?',
              ),
              actions: [
                TextButton(
                  onPressed: isLoading ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          setDialogState(() => isLoading = true);
                          try {
                            await sl<SettlementService>().requestSettlement(
                              householdId: householdId,
                              paidTo: widget.friendId,
                              amount: amount,
                            );
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Settlement request sent!'),
                                ),
                              );
                              setState(() => _hasPendingRequest = true);
                            }
                          } catch (e) {
                            setDialogState(() => isLoading = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e')),
                              );
                            }
                          }
                        },
                  child: isLoading
                      ? const CustomLoadingIndicator.button(size: 32)
                      : const Text('Send Request'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openChat() {
    HapticFeedback.selectionClick();
    context.pushNamed(
      'chat',
      extra: {
        'friendId': widget.friendId,
        'friendName': widget.friendName,
        'friendPhotoUrl': widget.friendPhotoUrl,
        'currentUserId': widget.currentUserId,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
        title: Text(
          widget.friendName,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
            ),
            tooltip: 'Message ${widget.friendName}',
            onPressed: _openChat,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: (_isLoading || _sharedExpenses == null)
          ? Center(
              child: SettleSmartMascotLoader(
                size: 140,
                background: Theme.of(context).brightness == Brightness.dark
                    ? SettleSmartLoaderBackground.dark
                    : SettleSmartLoaderBackground.light,
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadSharedHistory,
              color: AppColors.accentMint,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: ValueListenableBuilder<int>(
                        valueListenable: FriendMascotStatsService.revisionNotifier,
                        builder: (context, _, __) => _buildHeroCard(theme, isDark),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: ValueListenableBuilder<int>(
                        valueListenable: FriendMascotStatsService.revisionNotifier,
                        builder: (context, _, __) => _buildMascotGamingCard(theme, isDark),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 16,
                            decoration: BoxDecoration(
                              color: AppColors.accentMint,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'SHARED EXPENSES',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_sharedExpenses?.length ?? 0}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_sharedExpenses == null || _sharedExpenses!.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(theme, isDark),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final exp = _sharedExpenses![index];
                            return _buildExpenseCard(context, exp, theme, isDark, index);
                          },
                          childCount: _sharedExpenses!.length,
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
            ),
    );
  }

  String _getFriendMascotSubtitle(FriendMascotStats stats) {
    final accessories = <String>[];
    if (stats.outfit.head != HeadAccessory.none) {
      accessories.add(stats.outfit.head.label);
    }
    if (stats.outfit.face != FaceAccessory.none) {
      accessories.add(stats.outfit.face.label);
    }
    if (stats.outfit.extra != ExtraAccessory.none) {
      accessories.add(stats.outfit.extra.label);
    }
    if (accessories.isNotEmpty) {
      return 'Wearing: ${accessories.join(' • ')}';
    }
    return 'Smart Budget companion & mini-game records';
  }

  Widget _buildMascotGamingCard(ThemeData theme, bool isDark) {
    final stats = FriendMascotStatsService.getStats(
      widget.friendId,
      displayName: widget.friendName,
      photoUrl: widget.friendPhotoUrl,
      currentUserId: widget.currentUserId,
    );

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF07211C) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.28 : 0.4),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Text('👋', style: TextStyle(fontSize: 16)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "${widget.friendName}'s Notey says hi! ✨",
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: const Color(0xFF064E3B),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? [
                              const Color(0xFF0F3B33),
                              const Color(0xFF07211C),
                            ]
                          : [
                              const Color(0xFFDCFCE7),
                              const Color(0xFFF0FDF4),
                            ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF34D399).withValues(alpha: isDark ? 0.35 : 0.6),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.2 : 0.1),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.sports_esports_rounded,
                    color: Color(0xFF34D399),
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${widget.friendName}'s Mascot & Arcade",
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Baloo 2',
                        fontSize: 16,
                      ),
                      maxLines: 2,
                      softWrap: true,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _getFriendMascotSubtitle(stats),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                        fontSize: 11.5,
                      ),
                      maxLines: 2,
                      softWrap: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: stats.streak > 0
                      ? const Color(0xFF10B981).withValues(alpha: 0.15)
                      : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: stats.streak > 0
                        ? const Color(0xFF34D399).withValues(alpha: 0.4)
                        : (isDark ? Colors.white12 : Colors.black12),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(stats.streak > 0 ? '🔥 ' : '💤 ', style: const TextStyle(fontSize: 11)),
                    Text(
                      stats.streak > 0 ? '${stats.streak}d streak' : 'No streak',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: stats.streak > 0
                            ? const Color(0xFF10B981)
                            : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMascotStatTile(
                  icon: '🎯',
                  label: 'Coin Catch',
                  value: stats.bestCoinCatch > 0 ? '${stats.bestCoinCatch} pts' : 'None yet',
                  theme: theme,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMascotStatTile(
                  icon: '🧠',
                  label: 'Pad Memory',
                  value: stats.bestPadMemory > 0 ? 'Lvl ${stats.bestPadMemory}' : 'None yet',
                  theme: theme,
                  isDark: isDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMascotStatTile({
    required String icon,
    required String label,
    required String value,
    required ThemeData theme,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332))
              .withValues(alpha: 0.12),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(icon, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 3),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isDark ? const Color(0xFFF5EFE0) : const Color(0xFF1B4332),
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(ThemeData theme, bool isDark) {
    final isOwed = _netBalance > 0.01;
    final isOwe = _netBalance < -0.01;
    final isSettled = !isOwed && !isOwe;
    final breakdownText = _buildBreakdownText();

    final Color statusColor = isOwed
        ? AppColors.debtGreen
        : isOwe
            ? AppColors.debtRed
            : AppColors.accentMint;

    final String statusTitle = isOwed
        ? '${widget.friendName} Owes You'
        : isOwe
            ? 'You Owe ${widget.friendName}'
            : 'All Settled Up';

    final String statusSubtitle = isOwed
        ? 'Net positive balance across shared expenses'
        : isOwe
            ? 'Outstanding balance across shared expenses'
            : 'Zero debt remaining between both of you';

    final IconData statusIcon = isOwed
        ? Icons.south_west_rounded
        : isOwe
            ? Icons.north_east_rounded
            : Icons.check_circle_rounded;

    final stats = FriendMascotStatsService.getStats(
      widget.friendId,
      displayName: widget.friendName,
      photoUrl: widget.friendPhotoUrl,
      currentUserId: widget.currentUserId,
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  const Color(0xFF141F18),
                  const Color(0xFF0C130F),
                ]
              : [
                  Colors.white,
                  const Color(0xFFF3FAF5),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark
              ? AppColors.accentMint.withValues(alpha: 0.22)
              : AppColors.accentMint.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: AppColors.shadowLevel2(theme.brightness),
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          // Avatar with dual glow ring & static friend mascot beside it
          Center(
            child: SizedBox(
              height: 92,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          statusColor,
                          statusColor.withValues(alpha: 0.3),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: statusColor.withValues(alpha: 0.25),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 42,
                      backgroundColor: isDark ? const Color(0xFF1B2820) : const Color(0xFFE8F5E9),
                      backgroundImage: getAvatarProvider(widget.friendPhotoUrl),
                      child: widget.friendPhotoUrl == null || widget.friendPhotoUrl!.isEmpty
                          ? Text(
                              widget.friendName.isNotEmpty ? widget.friendName[0].toUpperCase() : '?',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                              ),
                            )
                          : null,
                    ),
                  ),
                  // Static Friend Mascot at the right side of the friend's profile image
                  Positioned(
                    left: 62,
                    bottom: -6,
                    child: SizedBox(
                      width: 84,
                      height: 94,
                      child: NoteyMascot(
                        size: 82,
                        outfit: stats.outfit,
                        mood: stats.streak > 0 ? MascotMood.celebrate : MascotMood.happy,
                        interactive: false,
                        showSpeechBubble: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Name
          Text(
            widget.friendName,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 16),
          // Luxury Balance Status Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: statusColor.withValues(alpha: 0.35),
                width: 1.1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(statusIcon, color: statusColor, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusTitle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          if (isSettled)
                            Text(
                              'Settled',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                                letterSpacing: -0.5,
                              ),
                            )
                          else ...[
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  _formatFor(_userCurrency).format(_netBalance.abs()),
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: statusColor,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                if (breakdownText != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: isDark ? 0.20 : 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: statusColor.withValues(alpha: 0.35),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      breakdownText,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          Text(
                            statusSubtitle,
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!isSettled && _primaryDebtHouseholdId != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: FilledButton.tonal(
                      onPressed: (_netBalance < -0.01 && _hasPendingRequest)
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              OfflineGuard.run(
                                context,
                                featureName: _netBalance < -0.01
                                    ? 'Requesting a settlement'
                                    : 'Settling balances',
                                action: () {
                                  if (_netBalance < -0.01) {
                                    _showSettleUpDialog(
                                      context,
                                      _primaryDebtHouseholdId!,
                                      _netBalance.abs(),
                                    );
                                  } else {
                                    _showMarkAsPaidDialog(
                                      context,
                                      _primaryDebtHouseholdId!,
                                      _netBalance.abs(),
                                    );
                                  }
                                },
                              );
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: statusColor.withValues(alpha: isDark ? 0.22 : 0.16),
                        foregroundColor: statusColor,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: statusColor.withValues(alpha: 0.35),
                            width: 1.0,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _netBalance < -0.01
                                ? Icons.send_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 16,
                            color: statusColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _netBalance < -0.01
                                ? (_hasPendingRequest ? 'Pending Confirmation...' : 'Settle Up')
                                : 'Mark as Paid',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: statusColor,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          // Metric Summary Row
          Row(
            children: [
              Expanded(
                child: _buildMetricPill(
                  label: 'Shared Expenses',
                  value: '${_sharedExpenses?.length ?? 0}',
                  icon: Icons.receipt_long_rounded,
                  isDark: isDark,
                  theme: theme,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricPill(
                  label: 'Shared Volume',
                  value: _formatFor(_userCurrency).format(_totalSharedVolume),
                  icon: Icons.pie_chart_outline_rounded,
                  isDark: isDark,
                  theme: theme,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Quick Action Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: isDark ? 0.35 : 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.18 : 0.22),
                  width: 1.1,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _openChat,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Message ${widget.friendName.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricPill({
    required String label,
    required String value,
    required IconData icon,
    required bool isDark,
    required ThemeData theme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.accentMint),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseCard(
    BuildContext context,
    ExpenseModel exp,
    ThemeData theme,
    bool isDark,
    int index,
  ) {
    final cat = exp.category;
    final catColor = AppColors.getCategoryColor(cat);
    final catIcon = AppColors.getCategoryIcon(cat);

    final bool iPaid = exp.paidBy.containsKey(widget.currentUserId);
    final bool friendPaid = exp.paidBy.containsKey(widget.friendId);

    String payerLabel;
    Color payerColor;
    if (iPaid && friendPaid) {
      payerLabel = 'Both Paid';
      payerColor = Colors.orange;
    } else if (iPaid) {
      payerLabel = 'You Paid';
      payerColor = AppColors.accentMint;
    } else if (friendPaid) {
      payerLabel = '${widget.friendName} Paid';
      payerColor = isDark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB);
    } else {
      payerLabel = 'Split Space';
      payerColor = theme.colorScheme.onSurfaceVariant;
    }

    final double? mySplit = exp.splits[widget.currentUserId];
    final String householdName = _householdNames[exp.householdId] ?? 'Space';

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? catColor.withValues(alpha: 0.18)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black.withValues(alpha: 0.25) : Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _showExpenseDetailsSheet(context, exp, theme, isDark),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Category Icon
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: catColor.withValues(alpha: 0.28),
                      width: 1,
                    ),
                  ),
                  child: Icon(catIcon, color: catColor, size: 22),
                ),
                const SizedBox(width: 14),
                // Title & Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exp.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Space pill
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.roofing_rounded,
                                  size: 11,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 3),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 80),
                                  child: Text(
                                    householdName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Payer badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: payerColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(
                                payerLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: payerColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          // Date
                          Text(
                            DateFormat.MMMd().format(exp.date),
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Amount & Split Share
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatFor(_householdCurrencies[exp.householdId]).format(exp.amount),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (mySplit != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Your share: ${_formatFor(_householdCurrencies[exp.householdId]).format(mySplit)}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

  void _showExpenseDetailsSheet(BuildContext context, ExpenseModel exp, ThemeData theme, bool isDark) {
    HapticFeedback.selectionClick();
    final catColor = AppColors.getCategoryColor(exp.category);
    final catIcon = AppColors.getCategoryIcon(exp.category);
    final householdName = _householdNames[exp.householdId] ?? 'Space';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161F28) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: isDark ? 0.18 : 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: catColor.withValues(alpha: 0.3)),
                    ),
                    child: Icon(catIcon, color: catColor, size: 26),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exp.title,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${exp.category} • $householdName • ${DateFormat.yMMMd().format(exp.date)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatFor(_householdCurrencies[exp.householdId]).format(exp.amount),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),
              const Text(
                'Paid By',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              const SizedBox(height: 8),
              ...exp.paidBy.entries.map((e) {
                final isMe = e.key == widget.currentUserId;
                final isFriend = e.key == widget.friendId;
                final name = isMe
                    ? 'You'
                    : isFriend
                        ? widget.friendName
                        : (exp.paidByNames?[e.key] ?? 'Member');
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(name, style: TextStyle(fontWeight: isMe || isFriend ? FontWeight.bold : FontWeight.normal)),
                      Text(_formatFor(_householdCurrencies[exp.householdId]).format(e.value), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 16),
              const Text(
                'Split Shares',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              const SizedBox(height: 8),
              ...exp.splits.entries.map((e) {
                final isMe = e.key == widget.currentUserId;
                final isFriend = e.key == widget.friendId;
                final name = isMe
                    ? 'You'
                    : isFriend
                        ? widget.friendName
                        : (exp.paidByNames?[e.key] ?? 'Member');
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(name, style: TextStyle(fontWeight: isMe || isFriend ? FontWeight.bold : FontWeight.normal)),
                      Text(_formatFor(_householdCurrencies[exp.householdId]).format(e.value), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                );
              }),
              if (exp.notes != null && exp.notes!.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Notes',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                ),
                const SizedBox(height: 4),
                Text(
                  exp.notes!
                      .replaceFirst(RegExp(r'^Items breakdown:\s*', caseSensitive: false), '')
                      .replaceFirst(RegExp(r'^Item breakdown:\s*', caseSensitive: false), '')
                      .trim(),
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(ThemeData theme, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.accentMint.withValues(alpha: isDark ? 0.12 : 0.08),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.accentMint.withValues(alpha: 0.25),
                  width: 1.5,
                ),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                size: 56,
                color: AppColors.accentMint,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No Shared Expenses',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Expenses split between you and ${widget.friendName} across any shared space will appear here with net balance tracking.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn().slideY(begin: 0.08);
  }
}

