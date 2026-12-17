import 'dart:async';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:flutter/services.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/app_avatar.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/core/events/app_events.dart';
import 'friend_details_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_event.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/friends/presentation/widgets/qr_invite_dialog.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart';
import 'package:share_plus/share_plus.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:intl/intl.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/chat_service.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/core/services/currency_exchange_service.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/core/widgets/floating_pill_fab_location.dart';
import 'package:homehq/features/chat/presentation/widgets/space_group_card.dart';
import 'package:homehq/features/expense/domain/usecases/get_balances.dart';
import 'package:homehq/features/household/data/models/household_member_model.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/widgets/space_switcher_sheet.dart';
import 'package:homehq/features/friends/data/services/friend_mascot_stats_service.dart';

class FriendsPage extends StatefulWidget {
  final AppUser? currentUser;

  const FriendsPage({super.key, this.currentUser});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> with WidgetsBindingObserver {
  int _selectedPillIndex = 0; // 0 = Friends, 1 = Space Groups
  Map<String, double> _friendBalances = {};
  Map<String, Map<String, double>> _friendCurrencyBreakdowns = {};
  String _userCurrency = 'USD';
  RealtimeChannel? _expensesSubscription;
  StreamSubscription<ConnectivityRestoredEvent>? _connectivitySub;
  StreamSubscription<MainTabChangedEvent>? _tabChangedSub;
  StreamSubscription<ExpenseCreatedEvent>? _expenseCreatedSub;
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;
  Timer? _debounceFetchTimer;
  bool _isFetchingBalances = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FriendMascotStatsService.initializeRealtimeSync();
    _loadCachedBalances();
    _calculateBalancesFromHive(shouldSetState: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authState = context.read<AuthBloc>().state;
      if (authState is Authenticated) {
        final uid = authState.user.uid;
        if (context.read<FriendsBloc>().state is FriendsInitial) {
          context.read<FriendsBloc>().add(WatchFriendsStarted(uid));
        }
        _setupRealtime();
        _fetchBalances();
      }
    });

    _tabChangedSub = AppEventBus.on<MainTabChangedEvent>().listen((event) {
      if (event.index == 3 && mounted) {
        _onSwitchedToFriendsTab();
      }
    });

    _expenseCreatedSub = AppEventBus.on<ExpenseCreatedEvent>().listen((event) {
      if (event.expense != null) {
        ExpenseCacheManager.saveExpenses([ExpenseModel.fromEntity(event.expense!)]);
      }
      if (mounted) _calculateBalancesFromHive();
    });

    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((event) {
      if (event.expenseId.isNotEmpty) {
        ExpenseCacheManager.removeExpense(event.expenseId);
      }
      if (mounted) _calculateBalancesFromHive();
    });

    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (mounted) {
        _calculateBalancesFromHive();
        _fetchBalances();
      }
    });

    _connectivitySub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      if (mounted) {
        final authState = context.read<AuthBloc>().state;
        if (authState is Authenticated) {
          final uid = authState.user.uid;
          context.read<FriendsBloc>().add(WatchFriendsStarted(uid));
          _calculateBalancesFromHive();
          _fetchBalances();
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _onSwitchedToFriendsTab();
    }
  }

  void _onSwitchedToFriendsTab() {
    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated ? authState.user.uid : widget.currentUser?.uid;
    if (currentUserId == null) return;

    // 1. Instant 0ms balance calculation from local Hive cache
    _calculateBalancesFromHive();

    // 2. Refresh friends stream to catch any new friend requests/accepted friends
    try {
      context.read<FriendsBloc>().add(WatchFriendsStarted(currentUserId));
    } catch (_) {}

    // 3. Refresh household spaces if on Space Groups tab
    try {
      context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
    } catch (_) {}

    // 4. Remote background sync with Supabase for expenses
    _fetchBalances();

    // 5. Sync own mascot stats and refresh cloud stats
    unawaited(FriendMascotStatsService.syncMyStatsToCloud());
  }

  void _loadCachedBalances() {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is! Authenticated) return;
      final currentUserId = authState.user.uid;
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final rawBal = box.get('cached_friend_balances_$currentUserId');
        final rawBrk = box.get('cached_friend_breakdowns_$currentUserId');
        if (rawBal is Map) {
          _friendBalances = Map<String, double>.from(rawBal);
        }
        if (rawBrk is Map) {
          final res = <String, Map<String, double>>{};
          rawBrk.forEach((k, v) {
            if (v is Map) {
              res[k.toString()] = Map<String, double>.from(v);
            }
          });
          _friendCurrencyBreakdowns = res;
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounceFetchTimer?.cancel();
    _connectivitySub?.cancel();
    _tabChangedSub?.cancel();
    _expenseCreatedSub?.cancel();
    _expenseDeletedSub?.cancel();
    _expensesSyncedSub?.cancel();
    if (_expensesSubscription != null) {
      try {
        Supabase.instance.client.removeChannel(_expensesSubscription!);
      } catch (_) {}
    }
    super.dispose();
  }

  void _setupRealtime() {
    if (!NetworkInfoService.lastKnownOnline) return;
    try {
      _expensesSubscription = Supabase.instance.client
          .channel('friends_balances_realtime')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'expenses',
            callback: (_) {
              _debounceFetchTimer?.cancel();
              _debounceFetchTimer = Timer(const Duration(milliseconds: 500), () {
                if (mounted) _fetchBalances();
              });
            },
          )
          .subscribe();
    } catch (_) {}
  }

  NumberFormat _formatCurrency(String? currencyCode) {
    final code = (currencyCode != null && currencyCode.isNotEmpty) ? currencyCode : _userCurrency;
    final format = NumberFormat.simpleCurrency(name: code);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    return format;
  }

  void _loadBalancesFromHive(String currentUserId, Map<String, String> hhCurrencies, List<ExpenseModel> allExpenses) {
    try {
      // 1. Instantly read households from HouseholdBloc state (in-memory, 0ms)
      try {
        final hState = context.read<HouseholdBloc>().state;
        if (hState is HouseholdsLoaded) {
          for (final h in hState.households) {
            if (h.id.isNotEmpty) {
              hhCurrencies[h.id] = (h.currency.isNotEmpty) ? h.currency : 'USD';
            }
          }
        }
      } catch (_) {}

      // 2. Fallback to settings_box Hive cache for households
      if (hhCurrencies.isEmpty && Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final rawHh = box.get('cached_households') ?? box.get('cached_households_$currentUserId');
        if (rawHh is List) {
          for (final h in rawHh) {
            if (h is Map) {
              final m = Map<String, dynamic>.from(h);
              final id = m['id']?.toString() ?? '';
              if (id.isNotEmpty) {
                hhCurrencies[id] = m['currency']?.toString() ?? 'USD';
              }
            }
          }
        }
      }

      // 3. Load cached expenses from RAM via ExpenseCacheManager (<0.1ms)
      final ramExpenses = ExpenseCacheManager.getAllCachedExpenses();
      if (ramExpenses.isNotEmpty) {
        allExpenses.addAll(ramExpenses);
        for (final exp in ramExpenses) {
          if (exp.householdId.isNotEmpty) {
            hhCurrencies.putIfAbsent(exp.householdId, () => 'USD');
          }
        }
      }

      // 4. Always merge cached expenses across all households in Hive 'expenses_box'
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        final existingIds = allExpenses.map((e) => e.id).toSet();
        for (final key in box.keys) {
          final keyStr = key.toString();
          if (keyStr.startsWith('cached_expenses_')) {
            final hhId = keyStr.substring('cached_expenses_'.length);
            if (hhId.isNotEmpty) {
              hhCurrencies.putIfAbsent(hhId, () => 'USD');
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
    } catch (_) {}
  }

  Map<String, dynamic> _computeFriendBalances({
    required String currentUserId,
    required Map<String, String> hhCurrencies,
    required List<ExpenseModel> allExpenses,
    required List<String> friendIds,
    required String userCurr,
  }) {
    final Map<String, double> balances = { for (final id in friendIds) id: 0.0 };
    final Map<String, Map<String, double>> breakdowns = { for (final id in friendIds) id: {} };

    // Group expenses by household
    final expensesByHousehold = <String, List<ExpenseModel>>{};
    for (final exp in allExpenses) {
      expensesByHousehold.putIfAbsent(exp.householdId, () => []).add(exp);
    }

    for (final hhId in hhCurrencies.keys) {
      final hhCurrency = hhCurrencies[hhId] ?? 'USD';
      final hhExpenses = expensesByHousehold[hhId] ?? [];
      if (hhExpenses.isEmpty) continue;

      // Load cached members for this household to pass to GetBalances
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

      // Fallback synthetic members from payers/splits if members not cached
      if (members.isEmpty) {
        final uids = <String>{currentUserId, ...friendIds};
        for (final exp in hhExpenses) {
          uids.addAll(exp.paidBy.keys);
          uids.addAll(exp.splits.keys);
        }
        for (final uid in uids) {
          members.add(HouseholdMember(
            uid: uid,
            displayName: uid == currentUserId ? 'You' : uid,
            email: '',
            role: 'member',
          ));
        }
      }

      List<Map<String, dynamic>> settlements = const [];
      try {
        settlements = sl<SettlementService>().getCachedCompletedSettlements(hhId);
      } catch (_) {}

      // Calculate the household balances using the exact same GetBalances algorithm as Dashboard!
      final calculatedBalances = GetBalances.calculateBalances(
        hhExpenses,
        members,
        settlements: settlements,
      );

      // Map balances involving currentUserId and any friend
      for (final b in calculatedBalances) {
        if (b.toUserId == currentUserId && friendIds.contains(b.fromUserId)) {
          // Friend owes current user
          final fId = b.fromUserId;
          final currMap = breakdowns[fId] ??= {};
          currMap[hhCurrency] = (currMap[hhCurrency] ?? 0.0) + b.amount;
        } else if (b.fromUserId == currentUserId && friendIds.contains(b.toUserId)) {
          // Current user owes friend
          final fId = b.toUserId;
          final currMap = breakdowns[fId] ??= {};
          currMap[hhCurrency] = (currMap[hhCurrency] ?? 0.0) - b.amount;
        }
      }
    }

    // Convert to user's primary currency
    for (final friendId in friendIds) {
      final currMap = breakdowns[friendId] ?? {};
      double total = 0.0;
      currMap.forEach((curr, amt) {
        total += CurrencyExchangeService.convert(amt, curr, userCurr);
      });
      balances[friendId] = total;
    }

    return {
      'balances': balances,
      'breakdowns': breakdowns,
    };
  }

  /// Instantly calculates friend balances from local Hive cache with 0ms latency.
  void _calculateBalancesFromHive({bool shouldSetState = true}) {
    try {
      final authState = context.read<AuthBloc>().state;
      final currentUserId = authState is Authenticated ? authState.user.uid : widget.currentUser?.uid;
      if (currentUserId == null) return;

      final hhCurrencies = <String, String>{};
      final List<ExpenseModel> allExpenses = [];
      _loadBalancesFromHive(currentUserId, hhCurrencies, allExpenses);

      final List<String> friendIds = [];
      final friendsState = context.read<FriendsBloc>().state;
      if (friendsState is FriendsLoaded) {
        friendIds.addAll(friendsState.accepted.map((f) => f.uid));
      } else {
        try {
          if (Hive.isBoxOpen('settings_box')) {
            final box = Hive.box<dynamic>('settings_box');
            final raw = box.get('cached_friends_$currentUserId') ?? box.get('cached_friends');
            if (raw is List) {
              for (final item in raw) {
                if (item is Map) {
                  final m = Map<String, dynamic>.from(item);
                  if (m['status'] == 'accepted') {
                    final id = (m['id'] ?? m['uid'])?.toString();
                    if (id != null && id.isNotEmpty) friendIds.add(id);
                  }
                }
              }
            }
          }
        } catch (_) {}
      }
      if (friendIds.isEmpty && _friendBalances.keys.isNotEmpty) {
        friendIds.addAll(_friendBalances.keys);
      }

      String userCurr = 'USD';
      try {
        final settingsState = context.read<SettingsBloc>().state;
        userCurr = settingsState.currencyCode;
      } catch (_) {}

      final result = _computeFriendBalances(
        currentUserId: currentUserId,
        hhCurrencies: hhCurrencies,
        allExpenses: allExpenses,
        friendIds: friendIds,
        userCurr: userCurr,
      );

      final balances = result['balances'] as Map<String, double>;
      final breakdowns = result['breakdowns'] as Map<String, Map<String, double>>;

      if (shouldSetState && mounted) {
        setState(() {
          _friendBalances = balances;
          _friendCurrencyBreakdowns = breakdowns;
          _userCurrency = userCurr;
        });
      } else {
        _friendBalances = balances;
        _friendCurrencyBreakdowns = breakdowns;
        _userCurrency = userCurr;
      }

      try {
        if (Hive.isBoxOpen('settings_box')) {
          final box = Hive.box<dynamic>('settings_box');
          unawaited(box.put('cached_friend_balances_$currentUserId', balances));
          unawaited(box.put('cached_friend_breakdowns_$currentUserId', breakdowns));
        }
      } catch (_) {}
    } catch (_) {}
  }

  Future<void> _fetchBalances() async {
    if (_isFetchingBalances) return;
    _isFetchingBalances = true;
    try {
      final authState = context.read<AuthBloc>().state;
      final currentUserId = authState is Authenticated ? authState.user.uid : widget.currentUser?.uid;
      if (currentUserId == null) return;

      final hhCurrencies = <String, String>{};
      List<ExpenseModel> allExpenses = [];

      if (!NetworkInfoService.lastKnownOnline) {
        _loadBalancesFromHive(currentUserId, hhCurrencies, allExpenses);
      } else {
        try {
          final supabase = Supabase.instance.client;
          // Load only user's households rather than scanning the entire households table
          final hhData = await supabase
              .from('household_members')
              .select('household_id, households(id, currency)')
              .eq('user_id', currentUserId);
          for (final row in hhData) {
            final h = row['households'] as Map<String, dynamic>?;
            if (h != null) {
              final hid = h['id']?.toString() ?? '';
              if (hid.isNotEmpty) {
                hhCurrencies[hid] = (h['currency'] as String?) ?? 'USD';
              }
            }
          }
          if (hhCurrencies.isEmpty) {
            _loadBalancesFromHive(currentUserId, hhCurrencies, allExpenses);
          }

          final hhIds = hhCurrencies.keys.toList();
          if (hhIds.isNotEmpty) {
            final response = await supabase
                .from('expenses')
                .select()
                .inFilter('household_id', hhIds)
                .order('date', ascending: false);

            allExpenses = response.map((e) => ExpenseModel.fromSupabase(e)).toList();

            try {
              await Future.wait(hhIds.map((hid) => sl<SettlementService>().getCompletedSettlements(hid)));
            } catch (_) {}
          }
        } catch (_) {
          _loadBalancesFromHive(currentUserId, hhCurrencies, allExpenses);
        }
      }

      if (!mounted) return;
      final friendsState = context.read<FriendsBloc>().state;
      final List<String> friendIds = [];
      if (friendsState is FriendsLoaded) {
        friendIds.addAll(friendsState.accepted.map((f) => f.uid));
      } else {
        try {
          if (Hive.isBoxOpen('settings_box')) {
            final box = Hive.box<dynamic>('settings_box');
            final raw = box.get('cached_friends_$currentUserId');
            if (raw is List) {
              for (final item in raw) {
                if (item is Map) {
                  final m = Map<String, dynamic>.from(item);
                  if (m['status'] == 'accepted') {
                    final id = (m['id'] ?? m['uid'])?.toString();
                    if (id != null && id.isNotEmpty) friendIds.add(id);
                  }
                }
              }
            }
          }
        } catch (_) {}
      }

      String userCurr = 'USD';
      if (mounted) {
        final settingsState = context.read<SettingsBloc>().state;
        userCurr = settingsState.currencyCode;
      }

      final result = _computeFriendBalances(
        currentUserId: currentUserId,
        hhCurrencies: hhCurrencies,
        allExpenses: allExpenses,
        friendIds: friendIds,
        userCurr: userCurr,
      );

      final balances = result['balances'] as Map<String, double>;
      final breakdowns = result['breakdowns'] as Map<String, Map<String, double>>;

      if (mounted) {
        setState(() {
          _friendBalances = balances;
          _friendCurrencyBreakdowns = breakdowns;
          _userCurrency = userCurr;
        });
        // Cache to Hive for instant loading next time
        try {
          if (Hive.isBoxOpen('settings_box')) {
            final box = Hive.box<dynamic>('settings_box');
            unawaited(box.put('cached_friend_balances_$currentUserId', balances));
            unawaited(box.put('cached_friend_breakdowns_$currentUserId', breakdowns));
          }
        } catch (_) {}
      }
    } catch (_) {} finally { _isFetchingBalances = false; }
  }

  Widget _buildBalanceSubtitle(String friendId, ThemeData theme, bool isDark) {
    final balance = _friendBalances[friendId];
    final breakdown = _friendCurrencyBreakdowns[friendId] ?? {};

    if (balance == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.3),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Calculating...',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
      );
    }

    final isSettled = balance.abs() <= 0.01;
    final isFriendOwesMe = balance > 0.01;

    final color = isSettled
        ? (isDark ? Colors.white.withValues(alpha: 0.45) : Colors.black.withValues(alpha: 0.45))
        : isFriendOwesMe
            ? (isDark ? const Color(0xFF86EFAC) : const Color(0xFF16A34A))
            : const Color(0xFFEF4444);

    final nonZero = breakdown.entries.where((e) => e.value.abs() > 0.01).toList();
    String breakdownSuffix = '';
    if (nonZero.length > 1 || (nonZero.length == 1 && nonZero.first.key != _userCurrency)) {
      final hasPositive = nonZero.any((entry) => entry.value > 0.01);
      final hasNegative = nonZero.any((entry) => entry.value < -0.01);

      final parts = nonZero.map((e) {
        final formatted = _formatCurrency(e.key).format(e.value.abs());
        if (hasPositive && hasNegative) {
          return e.value > 0.01 ? '+$formatted' : '-$formatted';
        }
        return formatted;
      }).toList();
      breakdownSuffix = ' (${parts.join(' • ')})';
    }

    final text = isSettled
        ? 'Settled up'
        : isFriendOwesMe
            ? 'Owes you ${_formatCurrency(_userCurrency).format(balance)}$breakdownSuffix'
            : 'You owe ${_formatCurrency(_userCurrency).format(balance.abs())}$breakdownSuffix';

    final icon = isSettled
        ? Icons.check_circle_outline_rounded
        : isFriendOwesMe
            ? Icons.arrow_downward_rounded
            : Icons.arrow_upward_rounded;

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSettled ? FontWeight.w500 : FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmRemoveFriend(BuildContext context, String name) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Icon(Icons.person_remove_rounded, color: Theme.of(context).colorScheme.error),
            const SizedBox(width: 12),
            const Expanded(child: Text('Remove Friend')),
          ],
        ),
        content: Text('Are you sure you want to remove $name from your friends list?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    ) ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authState = context.watch<AuthBloc>().state;
    final isGuest = authState is! Authenticated;
    final AppUser? activeUser = authState is Authenticated ? authState.user : null;
    final currentUserId = activeUser?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Friends'),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(60 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.25)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              key: (activeUser == null || activeUser.username == null)
                  ? TourRegistry.guestFriendsPillKey
                  : null,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF11171E) : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildPillOption(
                      title: 'Friends',
                      icon: Icons.person_outline_rounded,
                      isSelected: _selectedPillIndex == 0,
                      onTap: () {
                        if (_selectedPillIndex != 0) {
                          HapticFeedback.selectionClick().catchError((_) {});
                          setState(() => _selectedPillIndex = 0);
                          _calculateBalancesFromHive();
                          _fetchBalances();
                        }
                      },
                      isDark: isDark,
                    ),
                  ),
                  Expanded(
                    child: _buildPillOption(
                      title: 'Space Groups',
                      icon: Icons.groups_rounded,
                      isSelected: _selectedPillIndex == 1,
                      onTap: () {
                        if (_selectedPillIndex != 1) {
                          HapticFeedback.selectionClick().catchError((_) {});
                          setState(() => _selectedPillIndex = 1);
                          try {
                            context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                          } catch (_) {}
                        }
                      },
                      isDark: isDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: _selectedPillIndex == 0
            ? [
                IconButton(
                  icon: const Icon(Icons.qr_code),
                  tooltip: 'My QR Code',
                  onPressed: () async {
                    if (isGuest) {
                      await SignUpBottomSheet.show(context);
                      return;
                    }
                    final canProceed = await OfflineGuard.check(context, featureName: 'My QR Code');
                    if (!canProceed || !context.mounted) return;
                    if (activeUser != null) {
                      await showDialog<void>(
                        context: context,
                        builder: (_) => QrInviteDialog(userId: activeUser.uid),
                      );
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  tooltip: 'Scan QR Code',
                  onPressed: () async {
                    if (isGuest) {
                      await SignUpBottomSheet.show(context);
                      return;
                    }
                    final canProceed = await OfflineGuard.check(context, featureName: 'QR Code Scanner');
                    if (!canProceed || !context.mounted) return;
                    await context.push('/friends/scan');
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.share),
                  tooltip: 'Share Invite Link',
                  onPressed: () async {
                    if (isGuest) {
                      await SignUpBottomSheet.show(context);
                      return;
                    }
                    final canProceed = await OfflineGuard.check(context, featureName: 'Share Invite Link');
                    if (!canProceed || !context.mounted) return;
                    if (activeUser != null) {
                      final tag = activeUser.username ?? activeUser.uid;
                      final inviteUrl = 'https://settle-smart.app/invite.html?friend=$tag';
                      // ignore: deprecated_member_use
                      unawaited(Share.share(
                        '''Join me on SettleSmart to easily split our expenses! Tap the link below to connect with me instantly:

$inviteUrl

Or add me using my Tag in the app: $tag''',
                        subject: "Connect with me on SettleSmart!",
                      ));
                    }
                  },
                ),
              ]
            : const [],
      ),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is Authenticated) {
            context.read<FriendsBloc>().add(WatchFriendsStarted(state.user.uid));
            _fetchBalances();
          } else {
            setState(() {
              _friendBalances.clear();
              _friendCurrencyBreakdowns.clear();
            });
          }
        },
        child: _buildBody(context, isDark, isGuest, currentUserId, activeUser),
      ),
      floatingActionButtonLocation: const FloatingPillFabLocation(),
      floatingActionButton: _selectedPillIndex == 0
          ? Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.20 : 0.12),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.40 : 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: FloatingActionButton(
                heroTag: 'fab_friends',
                backgroundColor: Colors.transparent,
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                onPressed: () async {
                  unawaited(HapticFeedback.lightImpact().catchError((_) {}));
                  if (isGuest) {
                    await SignUpBottomSheet.show(context);
                    return;
                  }
                  final canProceed = await OfflineGuard.check(context, featureName: 'Add Friend');
                  if (!canProceed || !context.mounted) return;
                  if (activeUser != null) {
                    _showAddFriendDialog(context, activeUser.uid);
                  }
                },
                child: const Icon(Icons.person_add_rounded, color: Colors.white, size: 26),
              ),
            )
          : null,
    );
  }

  Widget _buildBody(
    BuildContext context,
    bool isDark,
    bool isGuest,
    String currentUserId,
    AppUser? activeUser,
  ) {
    final theme = Theme.of(context);
    if (_selectedPillIndex == 1) {
      return _buildSpaceGroupsTab(context, isDark, isGuest: isGuest);
    }
    return BlocConsumer<FriendsBloc, FriendsState>(
        listenWhen: (previous, current) => 
            current is FriendActionSuccess || current is FriendActionFailure || current is FriendsLoaded,
        listener: (context, state) {
          if (state is FriendsLoaded) {
            _fetchBalances();
          } else if (state is FriendActionSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
            _fetchBalances();
          } else if (state is FriendActionFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message), backgroundColor: Colors.red),
            );
          }
        },
        buildWhen: (previous, current) => 
            current is FriendsLoading || current is FriendsLoaded || current is FriendsError,
        builder: (context, state) {
          final effectiveState = (isGuest || state is FriendsInitial)
              ? const FriendsLoaded(<Friend>[])
              : state;
          if (effectiveState is FriendsLoading) {
            return Center(child: SettleSmartMascotLoader(size: 140, background: theme.brightness == Brightness.dark ? SettleSmartLoaderBackground.dark : SettleSmartLoaderBackground.light));
          } else if (effectiveState is FriendsError) {
            return Center(child: Text(effectiveState.message));
          } else if (effectiveState is FriendsLoaded) {
            final pending = effectiveState.pendingReceived;
            final accepted = effectiveState.accepted;
            final pendingSent = effectiveState.pendingSent;

            return RefreshIndicator(
              onRefresh: () async {
                if (isGuest) return;
                _calculateBalancesFromHive();
                context.read<FriendsBloc>().add(WatchFriendsStarted(currentUserId));
                await _fetchBalances();
              },
              color: AppColors.accentMint,
              child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 188),
              children: [
                if (activeUser != null && activeUser.username != null) ...[
                  _MyTagCard(tag: activeUser.username!),
                  const SizedBox(height: 24),
                ],
                if (pending.isNotEmpty) ...[
                  const _SectionHeader(title: 'Friend Requests'),
                  const SizedBox(height: 16),
                  ...pending.asMap().entries.map((entry) {
                    final index = entry.key;
                    final friend = entry.value;
                    return _FriendRequestCard(
                      name: friend.displayName.isNotEmpty ? friend.displayName : friend.email,
                      photoUrl: friend.photoUrl,
                      title: Text(friend.displayName.isNotEmpty ? friend.displayName : friend.email, style: const TextStyle(fontWeight: FontWeight.bold)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: isDark ? 0.2 : 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: IconButton(
                              icon: Icon(Icons.check_rounded, color: isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332), size: 20),
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                              onPressed: () async {
                                final canProceed = await OfflineGuard.check(context, featureName: 'Accept Friend Request');
                                if (!canProceed || !context.mounted) return;
                                context.read<FriendsBloc>().add(AcceptFriendRequestEvent(
                                  currentUserId: currentUserId,
                                  friendId: friend.uid,
                                ));
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.close_rounded, color: Color(0xFFEF4444), size: 20),
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                              onPressed: () async {
                                final canProceed = await OfflineGuard.check(context, featureName: 'Decline Friend Request');
                                if (!canProceed || !context.mounted) return;
                                context.read<FriendsBloc>().add(RemoveFriendEvent(
                                  currentUserId: currentUserId,
                                  friendId: friend.uid,
                                ));
                              },
                            ),
                          ),
                        ],
                      ),
                    ).animate(delay: Duration(milliseconds: 50 * index)).fadeIn(duration: 400.ms).slideY(begin: 0.05, end: 0);
                  }),
                  const Divider(height: 32),
                ],
                if (pendingSent.isNotEmpty) ...[
                  const _SectionHeader(title: 'Sent Requests'),
                  const SizedBox(height: 16),
                  ...pendingSent.asMap().entries.map((entry) {
                    final index = entry.key;
                    final friend = entry.value;
                    return _FriendRequestCard(
                      name: friend.displayName.isNotEmpty ? friend.displayName : friend.email,
                      photoUrl: friend.photoUrl,
                      title: Text(friend.displayName.isNotEmpty ? friend.displayName : friend.email, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: const Text('Request sent'),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: () {
                          context.read<FriendsBloc>().add(RemoveFriendEvent(
                            currentUserId: currentUserId,
                            friendId: friend.uid,
                          ));
                        },
                      ),
                    ).animate(delay: Duration(milliseconds: 50 * index)).fadeIn(duration: 400.ms).slideY(begin: 0.05, end: 0);
                  }),
                  const Divider(height: 32),
                ],
                const _SectionHeader(title: 'My Friends'),
                const SizedBox(height: 16),
                if (accepted.isNotEmpty) ...[
                  Builder(
                    builder: (context) {
                      FriendMascotStatsService.fetchAllFriendsStats(accepted.map((f) => f.uid).toList());
                      return const SizedBox.shrink();
                    },
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable: FriendMascotStatsService.revisionNotifier,
                    builder: (context, _, __) {
                      return _buildStreakLeaderboardBanner(
                        friends: accepted,
                        currentUserId: currentUserId,
                        currentUserName: activeUser?.displayName ?? 'You',
                        currentUserPhotoUrl: activeUser?.photoUrl,
                        theme: theme,
                        isDark: isDark,
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                if (accepted.isEmpty && pending.isEmpty && pendingSent.isEmpty)
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.5,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outline, size: 64, color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.4)),
                          const SizedBox(height: 16),
                          Text(
                            'No friends added yet',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap + to send a friend request',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (accepted.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text('No friends added yet.'),
                  ),
                ...accepted.asMap().entries.map((entry) {
                  final index = entry.key;
                  final friend = entry.value;
                  final friendName = friend.displayName.isNotEmpty ? friend.displayName : friend.email;

                  return _FriendCard(
                    name: friendName,
                    photoUrl: friend.photoUrl,
                    friendId: friend.uid,
                    title: ValueListenableBuilder<int>(
                      valueListenable: FriendMascotStatsService.revisionNotifier,
                      builder: (context, _, __) {
                        final freshStats = FriendMascotStatsService.getStats(
                          friend.uid,
                          displayName: friendName,
                          photoUrl: friend.photoUrl,
                          currentUserId: currentUserId,
                        );
                        final freshLb = FriendMascotStatsService.getStreakLeaderboard(
                          friends: accepted,
                          currentUserId: currentUserId,
                          currentUserName: activeUser?.displayName ?? 'You',
                        );
                        final freshIsLeader = freshLb.isNotEmpty && freshLb.first.userId == friend.uid;

                        return Row(
                          children: [
                            Flexible(
                              child: Text(
                                friendName,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildStreakBadge(freshStats.streak, isTop: freshIsLeader),
                          ],
                        );
                      },
                    ),
                    subtitle: _buildBalanceSubtitle(friend.uid, theme, isDark),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => FriendDetailsPage(
                            friendId: friend.uid,
                            friendName: friend.displayName.isNotEmpty ? friend.displayName : friend.email,
                            currentUserId: currentUserId,
                            friendPhotoUrl: friend.photoUrl,
                            initialBalance: _friendBalances[friend.uid],
                            initialCurrencyBreakdown: _friendCurrencyBreakdowns[friend.uid],
                          ),
                        ),
                      ).then((_) {
                        _calculateBalancesFromHive();
                        _fetchBalances();
                      });
                    },
                    trailing: IconButton(
                      icon: const Icon(Icons.person_remove),
                      onPressed: () async {
                        final canProceed = await OfflineGuard.check(context, featureName: 'Remove Friend');
                        if (!canProceed || !context.mounted) return;
                        final name = friend.displayName.isNotEmpty ? friend.displayName : friend.email;
                        final confirm = await _confirmRemoveFriend(context, name);
                        if (!confirm) return;
                        if (context.mounted) {
                          context.read<FriendsBloc>().add(RemoveFriendEvent(
                            currentUserId: currentUserId,
                            friendId: friend.uid,
                          ));
                        }
                      },
                    ),
                  ).animate(delay: Duration(milliseconds: 50 * index)).fadeIn(duration: 400.ms).slideY(begin: 0.05, end: 0);
                }),
              ],
            ),
          );
          }
          return const SizedBox.shrink();
        },
      );
  }

  Widget _buildStreakBadge(int streak, {bool isTop = false}) {
    if (streak <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isTop
            ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
            : const Color(0xFF10B981).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isTop
              ? const Color(0xFFFBBF24).withValues(alpha: 0.6)
              : const Color(0xFF34D399).withValues(alpha: 0.35),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(isTop ? '👑 ' : '🔥 ', style: const TextStyle(fontSize: 10)),
          Text(
            '${streak}d',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isTop ? const Color(0xFFFBBF24) : const Color(0xFF10B981),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreakLeaderboardBanner({
    required List<Friend> friends,
    required String currentUserId,
    required String currentUserName,
    String? currentUserPhotoUrl,
    required ThemeData theme,
    required bool isDark,
  }) {
    final leaderboard = FriendMascotStatsService.getStreakLeaderboard(
      friends: friends,
      currentUserId: currentUserId,
      currentUserName: currentUserName,
      currentUserPhotoUrl: currentUserPhotoUrl,
    );

    if (leaderboard.isEmpty) return const SizedBox.shrink();
    final leader = leaderboard.first;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF07211C) : const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Text('👑', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Streak Leaderboard',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Baloo 2',
                        fontSize: 16,
                        color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      leader.streak > 0
                          ? (leader.isCurrentUser
                              ? '🔥 You hold the #1 highest streak (${leader.streak} days)!'
                              : '🔥 ${leader.name} leads with a ${leader.streak}-day streak!')
                          : '✨ Visit daily with friends to start your streak!',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
                      ),
                      maxLines: 2,
                      softWrap: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: leader.streak > 0
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
                      : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: leader.streak > 0
                        ? const Color(0xFFFBBF24).withValues(alpha: 0.4)
                        : (isDark ? Colors.white12 : Colors.black12),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(leader.streak > 0 ? '🔥 ' : '🌱 ', style: const TextStyle(fontSize: 11)),
                    Text(
                      '${leader.streak}d',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: leader.streak > 0
                            ? const Color(0xFFFBBF24)
                            : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: leaderboard.take(4).map((LeaderboardEntry entry) {
                final is1st = entry.rank == 1;
                final is2nd = entry.rank == 2;
                final medal = is1st ? '👑' : is2nd ? '🥈' : '🥉';
                final borderColor = is1st
                    ? const Color(0xFFFBBF24)
                    : is2nd
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFFD97706);

                return Container(
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: borderColor.withValues(alpha: 0.5),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(medal, style: const TextStyle(fontSize: 13)),
                      const SizedBox(width: 6),
                      Text(
                        entry.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: entry.streak > 0
                              ? const Color(0xFF10B981).withValues(alpha: 0.15)
                              : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${entry.streak}d',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: entry.streak > 0
                                ? const Color(0xFF10B981)
                                : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillOption({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          borderRadius: BorderRadius.circular(20),
          border: isSelected
              ? Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.08),
                  width: 1,
                )
              : null,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.32 : 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.white60 : Colors.black54),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    fontSize: 14,
                    color: isSelected
                        ? Colors.white
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpaceGroupsTab(BuildContext context, bool isDark, {required bool isGuest}) {
    if (isGuest) {
      final guestDemoHousehold = Household.demo;

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 188),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const _SectionHeader(title: 'Your Space Groups'),
          const SizedBox(height: 12),
          SpaceGroupCard(
            household: guestDemoHousehold,
            isActive: true,
            lastMessageStream: const Stream.empty(),
            onTapOverride: () => SignUpBottomSheet.show(context),
          ),
          const SizedBox(height: 24),
          const _SectionHeader(title: 'Manage Spaces'),
          const SizedBox(height: 12),
          _buildSpaceManagementCards(context, isDark),
        ],
      );
    }

    return BlocBuilder<HouseholdBloc, HouseholdState>(
      builder: (context, hState) {
        if (hState is! HouseholdsLoaded) {
          return Center(
            child: SettleSmartMascotLoader(
              size: 140,
              background: isDark ? SettleSmartLoaderBackground.dark : SettleSmartLoaderBackground.light,
            ),
          );
        }

        final activeId = hState.activeHouseholdId;
        final households = List<Household>.from(hState.households);
        // Sort so active space is at the top, then shared spaces, then personal
        households.sort((a, b) {
          if (a.id == activeId) return -1;
          if (b.id == activeId) return 1;
          if (!a.isPersonal && b.isPersonal) return -1;
          if (a.isPersonal && !b.isPersonal) return 1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

        if (households.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.groups_rounded,
                    size: 64,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No Spaces Found',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Create or join a space to start chatting with your group.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: isDark ? Colors.white60 : Colors.black54),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => SpaceSwitcherSheet.show(context),
                    icon: const Icon(Icons.add_home_work_rounded),
                    label: const Text('Manage Spaces'),
                  ),
                ],
              ),
            ),
          );
        }

        final personalList = households
            .where((h) => h.isPersonal || h.name.toLowerCase() == 'personal')
            .toList();
        final otherList = households
            .where((h) => !(h.isPersonal || h.name.toLowerCase() == 'personal'))
            .toList();
        final sortedHouseholds = [...personalList, ...otherList];

        return RefreshIndicator(
          onRefresh: () async {
            context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
          },
          color: AppColors.accentMint,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 188),
            children: [
              const _SectionHeader(title: 'Your Space Groups'),
              const SizedBox(height: 12),

              ...sortedHouseholds.map((h) {
                final isActive = h.id == activeId;
                final members = isActive ? hState.members : null;
                return SpaceGroupCard(
                  household: h,
                  isActive: isActive,
                  members: members,
                );
              }),

              const SizedBox(height: 24),
              const _SectionHeader(title: 'Manage Spaces'),
              const SizedBox(height: 12),
              _buildSpaceManagementCards(context, isDark),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSpaceManagementCards(BuildContext context, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
          width: 1,
        ),
        boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
      ),
      child: Column(
        children: [
          // Create New Space
          InkWell(
            onTap: () {
              GuestGuard.execute(context, () async {
                final canProceed = await OfflineGuard.check(
                  context,
                  featureName: 'Creating a new space',
                );
                if (!canProceed) return;
                if (context.mounted) {
                  await context.push('/household/create');
                  if (context.mounted) {
                    context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                  }
                }
              });
            },
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                      ),
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.add_home_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Create New Space',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Start a shared household or budget space',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          ),
          Divider(
            height: 1,
            indent: 74,
            endIndent: 16,
            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.07),
          ),
          // Join Space with Code
          InkWell(
            onTap: () {
              GuestGuard.execute(context, () async {
                final canProceed = await OfflineGuard.check(
                  context,
                  featureName: 'Joining a space',
                );
                if (!canProceed) return;
                if (context.mounted) {
                  await context.push('/household/join');
                  if (context.mounted) {
                    context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                  }
                }
              });
            },
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFF8B5CF6)],
                      ),
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.vpn_key_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Join Space with Code',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Enter an invite code to join an existing space',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddFriendDialog(BuildContext context, String currentUserId) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return _AddFriendDialog(
          currentUserId: currentUserId,
          onSend: (username) {
            context.read<FriendsBloc>().add(SendFriendRequestEvent(
              currentUserId: currentUserId,
              targetIdentifier: username,
            ));
          },
        );
      },
    );
  }
}

class _AddFriendDialog extends StatefulWidget {
  final String currentUserId;
  final ValueChanged<String> onSend;

  const _AddFriendDialog({
    required this.currentUserId,
    required this.onSend,
  });

  @override
  State<_AddFriendDialog> createState() => _AddFriendDialogState();
}

class _AddFriendDialogState extends State<_AddFriendDialog> {
  late final TextEditingController _usernameController;
  String? _errorMessage;
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _handleSend() async {
    final rawTag = _usernameController.text.trim();
    final tag = rawTag.toUpperCase();

    if (tag.isEmpty) {
      setState(() => _errorMessage = 'Please enter a 6-character Tag');
      return;
    }

    if (tag.length < 6) {
      setState(() => _errorMessage = 'Tag is incomplete (must be 6 characters)');
      return;
    }

    setState(() {
      _isChecking = true;
      _errorMessage = null;
    });

    try {
      final results = await Supabase.instance.client
          .from('profiles')
          .select('id, username')
          .ilike('username', tag)
          .limit(1);

      if (!mounted) return;

      if (results.isEmpty) {
        setState(() {
          _isChecking = false;
          _errorMessage = 'No user found with Tag "$tag". Please check the code.';
        });
        return;
      }

      final targetUserId = results.first['id'] as String;
      if (targetUserId == widget.currentUserId) {
        setState(() {
          _isChecking = false;
          _errorMessage = 'You cannot add your own Tag.';
        });
        return;
      }

      unawaited(HapticFeedback.selectionClick());
      widget.onSend(tag);
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _errorMessage = 'Unable to verify Tag. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: isDark ? const Color(0xFF161F28) : Colors.white,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: isDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.person_add_rounded,
              color: isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add Friend',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: isDark ? Colors.white : null,
                  ),
                ),
                Text(
                  'Connect via 6-digit Tag',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isDark ? Colors.white60 : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter your friend\'s 6-character Tag to send them an instant in-app friend request.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isDark ? Colors.white70 : theme.colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _usernameController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            buildCounter: (context, {required currentLength, required isFocused, required maxLength}) => null,
            inputFormatters: [
              LengthLimitingTextInputFormatter(6),
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
            ],
            onChanged: (val) {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
            },
            onSubmitted: (_) => _handleSend(),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: isDark ? Colors.white : null,
              letterSpacing: 2,
            ),
            decoration: InputDecoration(
              labelText: 'Friend\'s Tag',
              hintText: 'e.g. AB9X2Z',
              filled: true,
              fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
              prefixIcon: Icon(Icons.tag_rounded, size: 20, color: isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: _errorMessage != null
                      ? const Color(0xFFEF4444)
                      : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08)),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: _errorMessage != null ? const Color(0xFFEF4444) : (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)),
                  width: 1.5,
                ),
              ),
            ),
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, size: 15, color: Color(0xFFEF4444)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: Color(0xFFEF4444),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: _isChecking ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: isDark ? Colors.white60 : theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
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
                color: const Color(0xFF047857).withValues(alpha: isDark ? 0.32 : 0.2),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(
              color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.08),
              width: 1.1,
            ),
          ),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: _isChecking ? null : _handleSend,
            icon: _isChecking
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.send_rounded, size: 15, color: Colors.white),
            label: Text(
              _isChecking ? 'Checking...' : 'Send Request',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _MyTagCard extends StatefulWidget {
  final String tag;
  const _MyTagCard({required this.tag});

  @override
  State<_MyTagCard> createState() => _MyTagCardState();
}

class _MyTagCardState extends State<_MyTagCard> {
  bool _copied = false;

  void _handleCopy() {
    Clipboard.setData(ClipboardData(text: widget.tag));
    HapticFeedback.selectionClick();
    setState(() {
      _copied = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tag copied to clipboard')));
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _copied = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      key: TourRegistry.friendsTagKey,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
              : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF047857).withValues(alpha: isDark ? 0.32 : 0.2),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.tag_rounded, size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            'MY SETTLESMART TAG',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  widget.tag,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4.5,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _handleCopy,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    _copied ? Icons.check_rounded : Icons.copy_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      ],
    );
  }
}

Widget _buildAvatar(BuildContext context, String name, String photoUrl, [String? friendId]) {
  final colors = [
    Colors.blue, Colors.red, Colors.green, Colors.orange, Colors.purple, Colors.teal
  ];
  final color = colors[name.hashCode.abs() % colors.length];

  return Stack(
    clipBehavior: Clip.none,
    children: [
      AppAvatar(
        photoUrl: photoUrl.isNotEmpty ? photoUrl : null,
        name: name,
        radius: 22,
        backgroundColor: color.shade600,
        foregroundColor: Colors.white,
      ),
      if (friendId != null)
        ValueListenableBuilder<Set<String>>(
          valueListenable: sl<ChatService>().onlineUsers,
          builder: (context, onlineUsers, _) {
            final isOnline = onlineUsers.contains(friendId);
            if (!isOnline) return const SizedBox.shrink();
            return Positioned(
              bottom: -2,
              right: -2,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    width: 2,
                  ),
                ),
              ),
            );
          },
        ),
    ],
  );
}

class _FriendCard extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final String name;
  final String photoUrl;
  final String? friendId;
  final VoidCallback? onTap;

  const _FriendCard({
    required this.title,
    this.subtitle,
    this.trailing,
    required this.name,
    required this.photoUrl,
    this.friendId,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppColors.shadowLevel1(theme.brightness),
          border: Border.all(
            color: (isDark
                ? const Color(0xFF10B981).withValues(alpha: 0.14)
                : const Color(0xFF1B4332).withValues(alpha: 0.10)),
            width: 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: _buildAvatar(context, name, photoUrl, friendId),
            title: title,
            subtitle: subtitle,
            trailing: trailing,
          ),
        ),
      ),
    );
  }
}

class _FriendRequestCard extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final String name;
  final String photoUrl;

  const _FriendRequestCard({
    required this.title,
    this.subtitle,
    this.trailing,
    required this.name,
    required this.photoUrl,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.shadowLevel2(theme.brightness),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332),
                width: 4,
              ),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: _buildAvatar(context, name, photoUrl),
              title: title,
              subtitle: subtitle,
              trailing: trailing,
            ),
          ),
        ),
      ),
    );
  }
}
