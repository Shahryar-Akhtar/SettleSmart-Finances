import 'dart:async';

import 'package:homehq/core/widgets/currency_picker_bottom_sheet.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/core/services/chore_reminder_service.dart';
import 'package:homehq/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/core/utils/image_utils.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:homehq/features/dashboard/presentation/widgets/quick_actions_row.dart';
import 'package:homehq/features/dashboard/presentation/widgets/spending_analytics_card.dart';
import 'package:homehq/features/dashboard/presentation/widgets/summary_cards.dart';
import 'package:homehq/features/budget/presentation/widgets/budget_hero_card.dart';
import 'package:homehq/features/budget/presentation/widgets/budget_hero_card_skeleton.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';

import 'package:homehq/features/budget/services/budget_service.dart';

import 'package:homehq/features/expense/presentation/bloc/balance_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/chore/presentation/bloc/chore_list_bloc.dart';
import 'package:homehq/features/dashboard/presentation/widgets/balance_card.dart';
import 'package:homehq/features/expense/presentation/widgets/expense_card.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/router/main_shell.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/services/offline_sync_service.dart';
import 'package:homehq/features/dashboard/presentation/widgets/top_nav_glass_capsule.dart';
import 'package:homehq/features/expense/domain/usecases/delete_expense.dart';
import 'package:homehq/features/mascot/mascot.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final ScrollController _scrollController = ScrollController();
  bool _needsCurrencySelection = false;
  late DashboardBloc _dashboardBloc;
  late BalanceBloc _balanceBloc;
  final BudgetService _budgetService = BudgetService();
  Future<BudgetData>? _budgetDataFuture;
  bool _initialAnimationDone = false;
  Future<int>? _choreCountFuture;
  RealtimeChannel? _invitesChannel;
  StreamSubscription<ExpenseDeletedEvent>? _expenseDeletedSub;
  StreamSubscription<ExpenseCreatedEvent>? _expenseCreatedSub;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;
  StreamSubscription<ConnectivityRestoredEvent>? _connectivityRestoredSub;
  StreamSubscription<ChoresUpdatedEvent>? _choresUpdatedSub;
  StreamSubscription<MainTabChangedEvent>? _tabChangedSub;
  bool _isDashboardTabActive = MainShell.isTabActive(0);

  void _syncMascotSurfaceActive([int? overrideIndex]) {
    if (!mounted) return;
    final active = (overrideIndex != null
            ? (overrideIndex == 0 && MainShell.isShellForegroundNotifier.value)
            : MainShell.isTabActive(0));
    if (active != _isDashboardTabActive) {
      setState(() => _isDashboardTabActive = active);
    }
  }

  void _refreshBudget(String hid, {bool force = false}) {
    if (mounted) {
      setState(() {
        _choreCountFuture = _getAllHouseholdChoreCount(context);
      });
    } else {
      _choreCountFuture = _getAllHouseholdChoreCount(context);
    }
    final cached = _budgetService.getCachedData(hid);
    if (cached != null) {
      _budgetDataFuture = Future.value(cached);
      if (mounted) {
        setState(() {});
      }
    }
    _budgetService
        .computeBudgetData(hid, forceRefresh: force)
        .then((data) {
          if (mounted) {
            setState(() {
              _budgetDataFuture = Future.value(data);
            });
          }
        })
        .catchError((_) {});
  }

  void _showCurrencySelectionDialog() async {
    final result = await CurrencyPickerBottomSheet.show(context, 'PKR');
    if (result != null) {
      final box = Hive.box('settings_box');
      context.read<SettingsBloc>().add(UpdateCurrency(result));
      await box.put('has_selected_currency', true);
      final authState = context.mounted ? context.read<AuthBloc>().state : null;
      if (authState is! Authenticated && context.mounted) {
        context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
      }
      if (authState is! Authenticated && !TourService.isCompleted) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (!TourService.isCompleted) {
            final curAuth = context.mounted
                ? context.read<AuthBloc>().state
                : null;
            if (curAuth is! Authenticated) {
              TourService.startTour();
            }
          }
        });
      }
      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded) {
        final personalHousehold = hState.households
            .where((h) => h.name == 'Personal')
            .firstOrNull;
        if (personalHousehold != null) {
          try {
            await Supabase.instance.client
                .from('households')
                .update({'currency': result})
                .eq('id', personalHousehold.id);
          } catch (_) {}
        }
      }
      if (mounted) setState(() {});
    } else {
      await Hive.box('settings_box').put('has_selected_currency', true);
    }
  }

  @override
  void initState() {
    super.initState();
    _isDashboardTabActive = MainShell.isTabActive(0);
    MainShell.activeTabNotifier.addListener(_syncMascotSurfaceActive);
    MainShell.isShellForegroundNotifier.addListener(_syncMascotSurfaceActive);
    _dashboardBloc = sl<DashboardBloc>();
    _balanceBloc = sl<BalanceBloc>();
    final client = Supabase.instance.client;
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId != null) {
      try {
        _invitesChannel = client
            .channel('dashboard_invites_$currentUserId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'household_invites',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'invited_user',
                value: currentUserId,
              ),
              callback: (payload) {
                if (mounted) {
                  setState(() {
                    _choreCountFuture = _getAllHouseholdChoreCount(context);
                  });
                }
              },
            )
            .subscribe();
      } catch (_) {}
    }

    ChoreReminderService.syncAllHouseholdReminders();
    _choreCountFuture = _getAllHouseholdChoreCount(context);

    final box = Hive.box('settings_box');
    _needsCurrencySelection =
        !(box.get('has_selected_currency', defaultValue: false) as bool);

    final authState = context.read<AuthBloc>().state;
    final isGuest = authState is! Authenticated;
    String householdId = isGuest ? 'demo' : '';
    if (!isGuest) {
      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded &&
          hState.activeHouseholdId != null &&
          hState.activeHouseholdId!.isNotEmpty) {
        householdId = hState.activeHouseholdId!;
        context.read<HouseholdBloc>().add(LoadMembersEvent(householdId));
      }
      if (householdId.isEmpty) {
        if (authState is Authenticated) {
          householdId =
              authState.user.activeHouseholdId ??
              authState.user.personalHouseholdId ??
              '';
        }
      }
      if (householdId.isEmpty) {
        final savedHid = box.get('last_active_household_id');
        if (savedHid is String && savedHid.isNotEmpty) {
          householdId = savedHid;
        }
      }
    }

    final initialCached = _budgetService.getCachedData(householdId);
    if (initialCached != null) {
      _budgetDataFuture = Future.value(initialCached);
    }

    if (householdId.isNotEmpty) {
      _dashboardBloc.add(WatchDashboard(householdId));
      _refreshBudget(householdId);
      _balanceBloc.add(LoadBalancesEvent(householdId));
      context.read<ChoreListBloc>().add(WatchChoresEvent(householdId));
    }

    _expenseDeletedSub = AppEventBus.on<ExpenseDeletedEvent>().listen((event) {
      if (mounted) {
        final hState = context.read<HouseholdBloc>().state;
        final currentHid = (hState is HouseholdsLoaded)
            ? (hState.activeHouseholdId ?? '')
            : '';
        if (currentHid.isEmpty || currentHid == event.householdId) {
          DashboardRepositoryImpl.clearCache(event.householdId);
          _dashboardBloc.add(RefreshDashboard(event.householdId));
          _refreshBudget(event.householdId, force: true);
          _balanceBloc.add(LoadBalancesEvent(event.householdId));
        }
      }
    });

    _expenseCreatedSub = AppEventBus.on<ExpenseCreatedEvent>().listen((event) {
      if (mounted) {
        final hState = context.read<HouseholdBloc>().state;
        final currentHid = (hState is HouseholdsLoaded)
            ? (hState.activeHouseholdId ?? '')
            : '';
        if (currentHid.isEmpty || currentHid == event.householdId) {
          DashboardRepositoryImpl.clearCache(event.householdId);
          _dashboardBloc.add(RefreshDashboard(event.householdId));
          _refreshBudget(event.householdId, force: true);
          _balanceBloc.add(LoadBalancesEvent(event.householdId));
        }
      }
    });

    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((event) {
      if (mounted) {
        final hState = context.read<HouseholdBloc>().state;
        final currentHid = (hState is HouseholdsLoaded)
            ? (hState.activeHouseholdId ?? '')
            : '';
        if (currentHid.isNotEmpty) {
          _dashboardBloc.add(RefreshDashboard(currentHid));
          _refreshBudget(currentHid, force: true);
          _balanceBloc.add(LoadBalancesEvent(currentHid));
        }
        if (event.count > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(
                    Icons.cloud_done_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    event.count == 1
                        ? '1 offline expense synced!'
                        : '${event.count} offline expenses synced!',
                  ),
                ],
              ),
              backgroundColor: Colors.teal.shade700,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    });

    _connectivityRestoredSub = AppEventBus.on<ConnectivityRestoredEvent>()
        .listen((_) {
          if (mounted) {
            final authState = context.read<AuthBloc>().state;
            if (authState is Authenticated &&
                authState.user.photoUrl != null &&
                authState.user.photoUrl!.isNotEmpty) {
              ImageUtils.cacheAvatarUrl(authState.user.photoUrl!);
            }
            OfflineExpenseSyncService.syncNow();
            final hState = context.read<HouseholdBloc>().state;
            final currentHid = (hState is HouseholdsLoaded)
                ? (hState.activeHouseholdId ?? '')
                : '';
            if (currentHid.isNotEmpty) {
              _dashboardBloc.add(RefreshDashboard(currentHid));
              _refreshBudget(currentHid, force: true);
              _balanceBloc.add(LoadBalancesEvent(currentHid));
              context.read<ChoreListBloc>().add(WatchChoresEvent(currentHid));
            }
            context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
            setState(() {});
          }
        });

    _choresUpdatedSub = AppEventBus.on<ChoresUpdatedEvent>().listen((_) {
      if (mounted) {
        setState(() {
          _choreCountFuture = _getAllHouseholdChoreCount(context);
        });
      }
    });

    _tabChangedSub = AppEventBus.on<MainTabChangedEvent>().listen((event) {
      if (!mounted) return;
      _syncMascotSurfaceActive(event.index);
      if (event.index == 0) {
        final authState = context.read<AuthBloc>().state;
        final hid = authState is Authenticated
            ? (context.read<HouseholdBloc>().state is HouseholdsLoaded
                ? (context.read<HouseholdBloc>().state as HouseholdsLoaded).activeHouseholdId ?? ''
                : '')
            : 'demo';
        if (hid.isNotEmpty) {
          _dashboardBloc.add(RefreshDashboard(hid));
        }
        setState(() {
          _choreCountFuture = _getAllHouseholdChoreCount(context);
        });
      }
    });
  }

  @override
  void dispose() {
    MainShell.activeTabNotifier.removeListener(_syncMascotSurfaceActive);
    MainShell.isShellForegroundNotifier.removeListener(_syncMascotSurfaceActive);
    _expenseDeletedSub?.cancel();
    _expenseCreatedSub?.cancel();
    _expensesSyncedSub?.cancel();
    _connectivityRestoredSub?.cancel();
    _choresUpdatedSub?.cancel();
    _tabChangedSub?.cancel();
    _dashboardBloc.close();
    _balanceBloc.close();
    _scrollController.dispose();

    if (_invitesChannel != null)
      Supabase.instance.client.removeChannel(_invitesChannel!);
    super.dispose();
  }

  Future<int> _getAllHouseholdChoreCount(BuildContext context) async {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is! Authenticated) {
        int guestChoreCount = 0;
        try {
          final box = Hive.box('settings_box');
          final raw = box.get('cached_chores_demo');
          if (raw is List) {
            final now = DateTime.now();
            final tomorrow = DateTime(now.year, now.month, now.day + 1);
            for (final item in raw) {
              if (item is Map) {
                final isCompleted =
                    item['is_completed'] == true || item['isCompleted'] == true;
                if (!isCompleted) {
                  final dueDateStr =
                      (item['due_date'] ?? item['dueDate']) as String?;
                  if (dueDateStr != null) {
                    final due = DateTime.tryParse(dueDateStr);
                    if (due != null && due.isBefore(tomorrow)) {
                      guestChoreCount++;
                    }
                  } else {
                    guestChoreCount++;
                  }
                }
              }
            }
          }
        } catch (_) {}
        return guestChoreCount;
      }

      List<String> householdIds = [];
      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded && hState.households.isNotEmpty) {
        householdIds = hState.households.map((h) => h.id).toList();
      } else {
        try {
          final box = Hive.box('settings_box');
          final raw = box.get('cached_households');
          if (raw is List) {
            householdIds = raw
                .map((item) => (item as Map)['id']?.toString() ?? '')
                .where((id) => id.isNotEmpty)
                .toList();
          }
        } catch (_) {}
      }

      if (!NetworkInfoService.lastKnownOnline) {
        int offlineChoreCount = 0;
        try {
          final box = Hive.box('settings_box');
          final now = DateTime.now();
          final tomorrow = DateTime(now.year, now.month, now.day + 1);
          for (final hid in householdIds) {
            final raw = box.get('cached_chores_$hid');
            if (raw is List) {
              for (final item in raw) {
                if (item is Map) {
                  final isCompleted =
                      item['is_completed'] == true ||
                      item['isCompleted'] == true;
                  if (!isCompleted) {
                    final dueDateStr =
                        (item['due_date'] ?? item['dueDate']) as String?;
                    if (dueDateStr != null) {
                      final due = DateTime.tryParse(dueDateStr);
                      if (due != null && due.isBefore(tomorrow)) {
                        offlineChoreCount++;
                      }
                    } else {
                      offlineChoreCount++;
                    }
                  }
                }
              }
            }
          }
        } catch (_) {}
        return offlineChoreCount;
      }

      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;

      if (householdIds.isEmpty && userId == null) return 0;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final todayStr = today.toIso8601String().split('T').first;

      int choreCount = 0;
      if (householdIds.isNotEmpty) {
        final data = await supabase
            .from('chores')
            .select(
              'id, assigned_to, assigned_to_name, rotation_list, due_date',
            )
            .inFilter('household_id', householdIds)
            .eq('is_completed', false)
            .lte('due_date', todayStr)
            .timeout(const Duration(seconds: 8));

        for (final row in data) {
          final assignedTo = (row['assigned_to'] as String? ?? '')
              .trim()
              .toLowerCase();
          final assignedToName = (row['assigned_to_name'] as String? ?? '')
              .trim()
              .toLowerCase();
          final rotationList = List<String>.from(
            (row['rotation_list'] as Iterable?) ?? [],
          );

          final isAnyone =
              assignedTo == 'anyone' ||
              assignedTo == 'everyone' ||
              assignedTo.isEmpty ||
              assignedToName == 'anyone' ||
              assignedToName == 'all members';

          final isAssignedToMe =
              userId != null &&
              ((row['assigned_to'] as String? ?? '') == userId ||
                  rotationList.contains(userId));

          if (isAnyone || isAssignedToMe) {
            choreCount++;
          }
        }
      }
      int count = choreCount;

      if (userId != null) {
        try {
          final invites = await supabase
              .from('household_invites')
              .select('id')
              .eq('invited_user', userId)
              .eq('status', 'pending')
              .timeout(const Duration(seconds: 5));
          count += invites.length;
        } catch (_) {}

        if (householdIds.isNotEmpty) {
          try {
            final settlements = await supabase
                .from('settlements')
                .select('id')
                .inFilter('household_id', householdIds)
                .eq('paid_to', userId)
                .eq('status', 'pending')
                .timeout(const Duration(seconds: 5));
            count += settlements.length;
          } catch (_) {}
        }
      }

      return count;
    } catch (e) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_needsCurrencySelection) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Icon(
                Icons.currency_exchange,
                size: 80,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                'Choose Your Currency',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32.0),
                child: Text(
                  'What currency do you want to use for your personal expenses and shared spaces?',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: Colors.grey),
                ),
              ),
              const SizedBox(height: 48),
              FilledButton.icon(
                onPressed: () async {
                  final result = await CurrencyPickerBottomSheet.show(
                    context,
                    'PKR',
                  );
                  if (result != null) {
                    final box = Hive.box('settings_box');
                    if (context.mounted)
                      context.read<SettingsBloc>().add(UpdateCurrency(result));
                    await box.put('has_selected_currency', true);
                    final hState = context.mounted
                        ? context.read<HouseholdBloc>().state
                        : null;
                    if (hState is HouseholdsLoaded) {
                      final personalHousehold = hState.households
                          .where((h) => h.name == 'Personal')
                          .firstOrNull;
                      if (personalHousehold != null) {
                        try {
                          await Supabase.instance.client
                              .from('households')
                              .update({'currency': result})
                              .eq('id', personalHousehold.id);
                        } catch (_) {}
                      }
                    }
                    if (mounted) {
                      setState(() => _needsCurrencySelection = false);
                    }
                    final authState = context.mounted
                        ? context.read<AuthBloc>().state
                        : null;
                    if (authState is! Authenticated && context.mounted) {
                      context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                    }
                    if (authState is! Authenticated &&
                        !TourService.isCompleted) {
                      Future.delayed(const Duration(milliseconds: 300), () {
                        if (!TourService.isCompleted) {
                          final curAuth = context.mounted
                              ? context.read<AuthBloc>().state
                              : null;
                          if (curAuth is! Authenticated) {
                            TourService.startTour();
                          }
                        }
                      });
                    }
                  }
                },
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Select Currency'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      );
    }

    final authState = context.watch<AuthBloc>().state;
    final isGuest = authState is! Authenticated;
    final hState = context.watch<HouseholdBloc>().state;
    final String userName;
    if (authState is Authenticated) {
      if (authState.user.displayName.trim().isNotEmpty) {
        userName = authState.user.displayName.trim();
      } else if (authState.user.email.isNotEmpty) {
        userName = authState.user.email.split('@').first;
      } else {
        userName = 'User';
      }
    } else if (authState is AuthLoading && authState.user != null) {
      if (authState.user!.displayName.trim().isNotEmpty) {
        userName = authState.user!.displayName.trim();
      } else if (authState.user!.email.isNotEmpty) {
        userName = authState.user!.email.split('@').first;
      } else {
        userName = 'User';
      }
    } else {
      userName = 'Guest User';
    }
    final userPhotoUrl = authState is Authenticated
        ? authState.user.photoUrl
        : (authState is AuthLoading ? authState.user?.photoUrl : null);
    final currentUserId = authState is Authenticated
        ? authState.user.uid
        : (authState is AuthLoading ? authState.user?.uid ?? '' : '');
    final householdId = authState is! Authenticated
        ? 'demo'
        : (hState is HouseholdsLoaded && hState.activeHouseholdId != null)
            ? hState.activeHouseholdId!
            : (authState.user.activeHouseholdId ?? '');
    String activeHouseholdName = isGuest ? 'Demo' : '';
    if (!isGuest && hState is HouseholdsLoaded) {
      final hid = householdId;
      if (hid.isNotEmpty) {
        for (final h in hState.households) {
          if (h.id == hid) {
            activeHouseholdName = h.name;
            break;
          }
        }
      }
      if (activeHouseholdName.isEmpty && hState.households.isNotEmpty) {
        activeHouseholdName = hState.households.first.name;
      }
    }
    final isPersonalSpace = activeHouseholdName.toLowerCase() == 'personal' ||
        (hState is HouseholdsLoaded &&
            hState.households.any((h) => h.id == householdId && h.name.toLowerCase() == 'personal'));

    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _dashboardBloc),
        BlocProvider.value(value: _balanceBloc),
      ],
      child: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is Unauthenticated) {
            _dashboardBloc.add(const ClearDashboard());
            _dashboardBloc.add(const WatchDashboard('demo'));
            _balanceBloc.add(const ClearBalancesEvent());
            setState(() {
              _budgetDataFuture = null;
            });
          }
        },
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                RefreshIndicator(
              onRefresh: () async {
                await OfflineExpenseSyncService.syncNow();
                if (mounted && householdId.isNotEmpty) {
                  _dashboardBloc.add(RefreshDashboard(householdId));
                  _refreshBudget(householdId, force: true);
                  _balanceBloc.add(LoadBalancesEvent(householdId));
                  context.read<HouseholdBloc>().add(
                    LoadMembersEvent(householdId),
                  );
                }
              },
              child: MultiBlocListener(
                listeners: [
                  BlocListener<HouseholdBloc, HouseholdState>(
                    listenWhen: (previous, current) {
                      if (previous is HouseholdsLoaded &&
                          current is HouseholdsLoaded) {
                        return previous.activeHouseholdId !=
                            current.activeHouseholdId;
                      }
                      return current is HouseholdsLoaded;
                    },
                    listener: (context, state) {
                      if (state is HouseholdsLoaded) {
                        final hid = state.activeHouseholdId ?? '';
                        if (hid.isNotEmpty) {
                          _dashboardBloc.add(WatchDashboard(hid));
                          _refreshBudget(hid);
                          _balanceBloc.add(const ClearBalancesEvent());
                          _balanceBloc.add(LoadBalancesEvent(hid));
                        }
                        if (mounted) {
                          setState(() {
                            _choreCountFuture = _getAllHouseholdChoreCount(
                              context,
                            );
                          });
                        }
                      }
                    },
                  ),
                  BlocListener<DashboardBloc, DashboardState>(
                    listenWhen: (previous, current) {
                      if (previous is DashboardLoaded &&
                          current is DashboardLoaded) {
                        return previous.summary.totalExpensesThisMonth !=
                                current.summary.totalExpensesThisMonth ||
                            previous.summary.totalSpentThisMonth !=
                                current.summary.totalSpentThisMonth;
                      }
                      return current is DashboardLoaded;
                    },
                    listener: (context, state) {
                      if (state is DashboardLoaded && householdId.isNotEmpty) {
                        _balanceBloc.add(LoadBalancesEvent(householdId));
                      }
                    },
                  ),
                  BlocListener<ChoreListBloc, ChoreListState>(
                    listener: (context, state) {
                      if (state is ChoreListLoaded && mounted) {
                        setState(() {
                          _choreCountFuture = _getAllHouseholdChoreCount(
                            context,
                          );
                        });
                      }
                    },
                  ),
                ],
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: PinnedTopNavHeaderDelegate(
                        height: 86.0,
                        child: TopNavGlassCapsule(
                          userPhotoUrl: userPhotoUrl,
                          userName: userName,
                          spaceName: activeHouseholdName,
                          isPersonalSpace: isPersonalSpace,
                          choreCountFuture: _choreCountFuture,
                          onNotificationTapped: () async {
                            await context.push('/notifications');
                            if (mounted) {
                              setState(() {
                                _choreCountFuture = _getAllHouseholdChoreCount(context);
                              });
                            }
                          },
                          onSettingsTapped: () => context.push('/settings'),
                          onProfileTapped: () => context.push('/profile'),
                        )
                        .animate(
                          autoPlay: !_initialAnimationDone,
                          target: _initialAnimationDone ? 1 : 0,
                        )
                        .fadeIn(duration: 400.ms)
                        .slideY(begin: 0.15, end: 0),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16.0, 10.0, 16.0, 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BlocConsumer<DashboardBloc, DashboardState>(
                              listener: (context, state) {
                                if (state is DashboardLoaded) {
                                  final authState = context
                                      .read<AuthBloc>()
                                      .state;
                                  if (authState is Authenticated) {
                                    final hid =
                                        authState.user.activeHouseholdId ??
                                        authState.user.personalHouseholdId ??
                                        '';
                                    if (hid.isNotEmpty) {
                                      // duplicate removed
                                    }
                                  }
                                }
                              },
                              builder: (context, state) {
                                final effectiveState =
                                    (state is DashboardInitial)
                                    ? DashboardLoaded(
                                        DashboardSummary(
                                          totalSpentThisMonth: 0,
                                          totalSpentToday: 0,
                                          totalSpentThisWeek: 0,
                                          averageDailySpending: 0,
                                          recentExpenses: const [],
                                          dailySpending: const [],
                                          spendingByCategory: const {},
                                          totalExpensesThisMonth: 0,
                                        ),
                                      )
                                    : state;
                                if (effectiveState is DashboardLoaded) {
                                  if (!_initialAnimationDone) {
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) {
                                          if (mounted)
                                            setState(
                                              () =>
                                                  _initialAnimationDone = true,
                                            );
                                        });
                                  }
                                }
                                if (effectiveState is DashboardLoading) {
                                  final screenHeight = MediaQuery.sizeOf(
                                    context,
                                  ).height;
                                  final topPadding = MediaQuery.paddingOf(
                                    context,
                                  ).top;
                                  final bottomPadding = MediaQuery.paddingOf(
                                    context,
                                  ).bottom;
                                  final availableHeight =
                                      (screenHeight -
                                              topPadding -
                                              bottomPadding -
                                              192)
                                          .clamp(280.0, 1200.0);
                                  return SizedBox(
                                    height: availableHeight,
                                    child: const Center(
                                      child: CustomLoadingIndicator(size: 140),
                                    ),
                                  );
                                } else if (effectiveState is DashboardError) {
                                  final screenHeight = MediaQuery.sizeOf(
                                    context,
                                  ).height;
                                  final topPadding = MediaQuery.paddingOf(
                                    context,
                                  ).top;
                                  final bottomPadding = MediaQuery.paddingOf(
                                    context,
                                  ).bottom;
                                  final availableHeight =
                                      (screenHeight -
                                              topPadding -
                                              bottomPadding -
                                              192)
                                          .clamp(280.0, 1200.0);
                                  return SizedBox(
                                    height: availableHeight,
                                    child: Center(
                                      child: Text(
                                        'Error: ${effectiveState.message}',
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                        ),
                                      ),
                                    ),
                                  );
                                } else if (effectiveState is DashboardLoaded) {
                                  final summary = effectiveState.summary;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      FutureBuilder<BudgetData>(
                                        future: isGuest
                                            ? Future.value(
                                                const BudgetData(
                                                  monthlyBudget: 0,
                                                  spentThisMonth: 0,
                                                  spentLastMonth: 0,
                                                  rollover: 0,
                                                  unallocatedRollover: 0,
                                                  effectiveBudget: 0,
                                                  remaining: 0,
                                                  safeToSpendPerDay: 0,
                                                  daysLeftInMonth: 30,
                                                  spentByCategoryThisMonth: {},
                                                  fixedBillsTotal: 0,
                                                  disposableBudget: 0,
                                                ),
                                              )
                                            : (_budgetDataFuture ??
                                                  Future.value(
                                                    _budgetService
                                                        .getCachedData(
                                                          householdId,
                                                        ),
                                                  )),
                                        builder: (context, snapshot) {
                                          final data =
                                              snapshot.data ??
                                              _budgetService.getCachedData(
                                                householdId,
                                              );
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 24.0,
                                            ),
                                            child: KeyedSubtree(
                                              key: TourRegistry.budgetCardKey,
                                              child: data != null
                                                  ? BudgetHeroCard(
                                                      budgetData: data,
                                                      onTap: () async {
                                                        await context.push(
                                                          '/budget',
                                                        );
                                                        _refreshBudget(
                                                          householdId,
                                                        );
                                                      },
                                                    )
                                                  : const BudgetHeroCardSkeleton(),
                                            ),
                                          );
                                        },
                                      ),
                                      SummaryCards(
                                            totalMonth:
                                                summary.totalSpentThisMonth,
                                            totalToday: summary.totalSpentToday,
                                            dailyAvg:
                                                summary.averageDailySpending,
                                          )
                                          .animate(
                                            autoPlay: !_initialAnimationDone,
                                            target: _initialAnimationDone
                                                ? 1
                                                : 0,
                                          )
                                          .fadeIn(
                                            duration: 400.ms,
                                            delay: 200.ms,
                                          )
                                          .slideY(begin: 0.1, end: 0),
                                      const SizedBox(height: 24),
                                      QuickActionsRow(
                                            key: TourRegistry.quickActionsKey,
                                            onExpenseAdded: () {
                                              _refreshBudget(householdId);
                                              _balanceBloc.add(
                                                LoadBalancesEvent(householdId),
                                              );
                                            },
                                          )
                                          .animate(
                                            autoPlay: !_initialAnimationDone,
                                            target: _initialAnimationDone
                                                ? 1
                                                : 0,
                                          )
                                          .fadeIn(
                                            duration: 400.ms,
                                            delay: 300.ms,
                                          )
                                          .scale(begin: const Offset(0.9, 0.9)),
                                      if (!isPersonalSpace) ...[
                                        const SizedBox(height: 32),
                                        Text(
                                              'Balances',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                            )
                                            .animate(
                                              autoPlay: !_initialAnimationDone,
                                              target: _initialAnimationDone
                                                  ? 1
                                                  : 0,
                                            )
                                            .fadeIn(
                                              duration: 400.ms,
                                              delay: 350.ms,
                                            ),
                                        const SizedBox(height: 16),
                                        BlocBuilder<BalanceBloc, BalanceState>(
                                          builder: (context, balanceState) {
                                            final isGuest =
                                                context.read<AuthBloc>().state
                                                    is! Authenticated;
                                            final effectiveBalanceState =
                                                (isGuest ||
                                                    balanceState is BalanceInitial ||
                                                    (balanceState is BalanceLoaded &&
                                                        balanceState.householdId != null &&
                                                        balanceState.householdId != householdId))
                                                ? const BalanceLoaded([])
                                                : balanceState;
                                            if (effectiveBalanceState
                                                is BalanceLoading) {
                                              return const CustomLoadingIndicator();
                                            } else if (effectiveBalanceState
                                                is BalanceLoaded) {
                                              final memberPhotoUrls = <String, String?>{};
                                              if (hState is HouseholdsLoaded) {
                                                for (final m in hState.members) {
                                                  memberPhotoUrls[m.uid] = m.photoUrl;
                                                }
                                              }
                                              return BalanceCard(
                                                    balances:
                                                        effectiveBalanceState
                                                            .balances,
                                                    currentUserId: currentUserId,
                                                    householdId: householdId,
                                                    memberPhotoUrls: memberPhotoUrls,
                                                  )
                                                  .animate(
                                                    autoPlay:
                                                        !_initialAnimationDone,
                                                    target: _initialAnimationDone
                                                        ? 1
                                                        : 0,
                                                  )
                                                  .fadeIn(
                                                    duration: 600.ms,
                                                    delay: 400.ms,
                                                  );
                                            }
                                            return const SizedBox.shrink();
                                          },
                                        ),
                                      ],
                                      const SizedBox(height: 32),
                                      FutureBuilder<BudgetData>(
                                            future: _budgetDataFuture,
                                            builder: (context, budgetSnap) {
                                              return SpendingAnalyticsCard(
                                                summary: summary,
                                                budgetData:
                                                    budgetSnap.data ??
                                                    _budgetService
                                                        .getCachedData(
                                                          householdId,
                                                        ),
                                                householdId: householdId,
                                              );
                                            },
                                          )
                                          .animate(
                                            autoPlay: !_initialAnimationDone,
                                            target: _initialAnimationDone
                                                ? 1
                                                : 0,
                                          )
                                          .fadeIn(
                                            duration: 600.ms,
                                            delay: 500.ms,
                                          ),
                                      const SizedBox(height: 32),
                                      Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Recent',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleLarge
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                              ),
                                              TextButton(
                                                onPressed: () {
                                                  context.go('/expenses');
                                                },
                                                child: const Text('See All'),
                                              ),
                                            ],
                                          )
                                          .animate(
                                            autoPlay: !_initialAnimationDone,
                                            target: _initialAnimationDone
                                                ? 1
                                                : 0,
                                          )
                                          .fadeIn(
                                            duration: 400.ms,
                                            delay: 800.ms,
                                          ),
                                      const SizedBox(height: 16),
                                      if (summary.recentExpenses.isEmpty)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 24.0,
                                          ),
                                          child: Center(
                                            child: Text(
                                              'No expenses yet',
                                              style: TextStyle(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                        )
                                      else
                                        ListView.separated(
                                              shrinkWrap: true,
                                              physics:
                                                  const NeverScrollableScrollPhysics(),
                                              itemCount:
                                                  summary.recentExpenses.length,
                                              separatorBuilder: (
                                                context,
                                                index,
                                              ) => const SizedBox(height: 8),
                                              itemBuilder: (context, index) {
                                                return ExpenseCard(
                                                  expense: summary
                                                      .recentExpenses[index],
                                                  onTap: () {
                                                    context.push(
                                                      '/expenses/edit/${summary.recentExpenses[index].id}',
                                                      extra: summary
                                                          .recentExpenses[index],
                                                    );
                                                  },
                                                  onDelete: () async {
                                                    final exp = summary
                                                        .recentExpenses[index];
                                                    BudgetService()
                                                        .removeOptimisticExpense(
                                                          exp.amount,
                                                          exp.category,
                                                          exp.householdId,
                                                        );
                                                    AppEventBus.emit(
                                                      ExpenseDeletedEvent(
                                                        householdId:
                                                            exp.householdId,
                                                        expenseId: exp.id,
                                                        amount: exp.amount,
                                                        category: exp.category,
                                                      ),
                                                    );
                                                    try {
                                                      await sl<DeleteExpense>()
                                                          .call(
                                                            DeleteExpenseParams(
                                                              householdId: exp
                                                                  .householdId,
                                                              expenseId: exp.id,
                                                            ),
                                                          );
                                                      if (context.mounted) {
                                                        ScaffoldMessenger.of(
                                                          context,
                                                        ).showSnackBar(
                                                          const SnackBar(
                                                            content: Text(
                                                              'Expense deleted successfully',
                                                            ),
                                                            behavior:
                                                                SnackBarBehavior
                                                                    .floating,
                                                          ),
                                                        );
                                                      }
                                                    } catch (_) {}
                                                  },
                                                );
                                              },
                                            )
                                            .animate(
                                              autoPlay: !_initialAnimationDone,
                                              target: _initialAnimationDone
                                                  ? 1
                                                  : 0,
                                            )
                                            .fadeIn(
                                              duration: 400.ms,
                                              delay: 900.ms,
                                            )
                                            .slideY(begin: 0.1, end: 0),
                                      const SizedBox(height: 120),
                                    ],
                                  );
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: MascotSettingsService.companionNotifier,
              builder: (context, enabled, _) {
                if (!enabled || !MascotFeatureFlag.isEnabled) return const SizedBox.shrink();
                return BlocBuilder<DashboardBloc, DashboardState>(
                  builder: (context, dashState) {
                    final spentToday = dashState is DashboardLoaded
                        ? dashState.summary.totalSpentToday
                        : 0.0;
                    return FutureBuilder<BudgetData>(
                      future: isGuest
                          ? Future.value(
                              const BudgetData(
                                monthlyBudget: 0,
                                spentThisMonth: 0,
                                spentLastMonth: 0,
                                rollover: 0,
                                unallocatedRollover: 0,
                                effectiveBudget: 0,
                                remaining: 0,
                                safeToSpendPerDay: 0,
                                daysLeftInMonth: 30,
                                spentByCategoryThisMonth: {},
                                fixedBillsTotal: 0,
                                disposableBudget: 0,
                              ),
                            )
                          : (_budgetDataFuture ??
                              Future.value(
                                _budgetService.getCachedData(householdId),
                              )),
                      builder: (context, snapshot) {
                        final data = snapshot.data ??
                            _budgetService.getCachedData(householdId);
                        if (data == null) return const SizedBox.shrink();
                        return MascotMovableCompanion(
                          anchorKey: TourRegistry.budgetCardKey,
                          scrollController: _scrollController,
                          budgetData: data,
                          spentToday: spentToday,
                          currencySymbol: context.currencyFormatter.currencySymbol,
                          enableButtonHug: true,
                          isSurfaceActive: _isDashboardTabActive,
                          isGuest: isGuest,
                        );
                      },
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    ),
  ),
);
  }
}
