import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/offline_sync_service.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/space_switcher_button.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_list_bloc.dart';
import 'package:homehq/features/expense/presentation/widgets/expense_card.dart';
import 'package:homehq/features/expense/presentation/widgets/expense_filter_sheet.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/core/widgets/floating_pill_fab_location.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';

class ExpenseListPage extends StatefulWidget {
  final String activeHouseholdId;
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;

  const ExpenseListPage({super.key, required this.activeHouseholdId, this.initialStartDate, this.initialEndDate});


  @override
  State<ExpenseListPage> createState() => _ExpenseListPageState();
}

class _ExpenseListPageState extends State<ExpenseListPage> {
  late ExpenseListBloc _expenseListBloc;
  StreamSubscription<ExpensesSyncedEvent>? _expensesSyncedSub;
  StreamSubscription<MainTabChangedEvent>? _tabChangedSub;

  @override
  void initState() {
    super.initState();
    _expenseListBloc = sl<ExpenseListBloc>();
    _loadExpenses();
    if (widget.initialStartDate != null && widget.initialEndDate != null) {
      _expenseListBloc.add(FilterByDateRange(widget.initialStartDate, widget.initialEndDate));
    }
    _expensesSyncedSub = AppEventBus.on<ExpensesSyncedEvent>().listen((_) {
      if (mounted) {
        final hState = context.read<HouseholdBloc>().state;
        if (hState is HouseholdsLoaded && (hState.activeHouseholdId ?? '').isNotEmpty) {
          _expenseListBloc.add(WatchExpensesEvent(hState.activeHouseholdId!));
        }
      }
    });
    _tabChangedSub = AppEventBus.on<MainTabChangedEvent>().listen((event) {
      if (mounted && event.index == 1) {
        _loadExpenses();
      }
    });
  }

  @override
  void didUpdateWidget(ExpenseListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeHouseholdId != oldWidget.activeHouseholdId && widget.activeHouseholdId.isNotEmpty) {
      _expenseListBloc.add(WatchExpensesEvent(widget.activeHouseholdId));
    }
  }

  void _loadExpenses() {
    String householdId = '';
    final authState = context.read<AuthBloc>().state;
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded &&
        (hState.activeHouseholdId ?? '').isNotEmpty &&
        (authState is! Authenticated || hState.activeHouseholdId != 'demo')) {
      householdId = hState.activeHouseholdId!;
    }
    if (householdId.isEmpty &&
        widget.activeHouseholdId.isNotEmpty &&
        (authState is! Authenticated || widget.activeHouseholdId != 'demo')) {
      householdId = widget.activeHouseholdId;
    }
    if (householdId.isEmpty) {
      if (authState is Authenticated) {
        householdId = authState.user.activeHouseholdId ??
            authState.user.personalHouseholdId ??
            '';
      }
    }
    if (householdId.isEmpty) {
      try {
        final box = Hive.box('settings_box');
        final profileRaw = box.get('cached_user_profile');
        if (profileRaw != null) {
          Map<dynamic, dynamic>? map;
          if (profileRaw is String) {
            try {
              map = jsonDecode(profileRaw) as Map<dynamic, dynamic>?;
            } catch (_) {}
          } else if (profileRaw is Map) {
            map = profileRaw;
          }
          final hid = (map?['active_household_id'] ?? map?['activeHouseholdId'] ?? '') as String;
          if (hid.isNotEmpty && (authState is! Authenticated || hid != 'demo')) {
            householdId = hid;
          }
          if (householdId.isEmpty) {
            final List<String> hhIds = ((map?['household_ids'] ?? map?['householdIds']) as List?)
                ?.map((e) => e.toString())
                .where((id) => authState is! Authenticated || id != 'demo')
                .toList() ?? <String>[];
            if (hhIds.isNotEmpty) householdId = hhIds.first;
          }
        }
      } catch (_) {}
    }

    if (householdId.isEmpty && authState is! Authenticated) {
      householdId = 'demo';
    }

    if (householdId.isNotEmpty) {
      _expenseListBloc.add(WatchExpensesEvent(householdId));
    }
  }

  @override
  void dispose() {
    _tabChangedSub?.cancel();
    _expensesSyncedSub?.cancel();
    _expenseListBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _expenseListBloc,
      child: MultiBlocListener(
        listeners: [
          BlocListener<AuthBloc, AuthState>(
            listener: (context, state) {
              if (state is Authenticated) {
                final hid = (context.read<HouseholdBloc>().state is HouseholdsLoaded)
                    ? (context.read<HouseholdBloc>().state as HouseholdsLoaded).activeHouseholdId ?? ''
                    : (state.user.activeHouseholdId ?? state.user.personalHouseholdId ?? '');
                if (hid.isNotEmpty && hid != 'demo') {
                  _expenseListBloc.add(WatchExpensesEvent(hid));
                } else {
                  _loadExpenses();
                }
              } else if (state is Unauthenticated) {
                _expenseListBloc.add(const WatchExpensesEvent('demo'));
              }
            },
          ),
          BlocListener<HouseholdBloc, HouseholdState>(
            listenWhen: (previous, current) {
              if (previous is HouseholdsLoaded && current is HouseholdsLoaded) {
                return previous.activeHouseholdId != current.activeHouseholdId;
              }
              return current is HouseholdsLoaded;
            },
            listener: (context, state) {
              if (state is HouseholdsLoaded) {
                final hid = state.activeHouseholdId ?? '';
                final isAuth = context.read<AuthBloc>().state is Authenticated;
                if (hid.isNotEmpty && (!isAuth || hid != 'demo')) {
                  _expenseListBloc.add(WatchExpensesEvent(hid));
                }
              }
            },
          ),
        ],
        child: const ExpenseListView(),
      ),
    );
  }
}

class ExpenseListView extends StatefulWidget {
  const ExpenseListView({super.key});

  @override
  State<ExpenseListView> createState() => _ExpenseListViewState();
}

class _ExpenseListViewState extends State<ExpenseListView> {
  final Set<String> _selectedExpenseIds = {};

  void _showFilterSheet(BuildContext context) {
    final bloc = context.read<ExpenseListBloc>();
    final state = bloc.state;
    DateTime? currentStart;
    DateTime? currentEnd;

    if (state is ExpenseListLoaded) {
      currentStart = state.startDate;
      currentEnd = state.endDate;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ExpenseFilterSheet(
        initialStartDate: currentStart,
        initialEndDate: currentEnd,
        onApply: (start, end) {
          bloc.add(FilterByDateRange(start, end));
        },
      ),
    );
  }

  String? _getCurrentUserId(BuildContext context) {
    try {
      final supaId = Supabase.instance.client.auth.currentUser?.id;
      if (supaId != null && supaId.isNotEmpty) return supaId;
    } catch (_) {}
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      return authState.user.uid;
    }
    return 'guest_user';
  }

  void _deleteSelectedExpenses(String householdId) {
    final bloc = context.read<ExpenseListBloc>();
    final state = bloc.state;
    final currentUserId = _getCurrentUserId(context);
    final hState = context.read<HouseholdBloc>().state;

    // Filter to ensure only expenses the user is authorized to delete are processed
    final List<String> authorizedIds = [];
    if (householdId == 'demo') {
      authorizedIds.addAll(_selectedExpenseIds);
    } else if (state is ExpenseListLoaded && currentUserId != null && hState is HouseholdsLoaded) {
      final household = hState.households.where((h) => h.id == householdId).firstOrNull;
      final isAdmin = household != null &&
          (household.createdBy == currentUserId || (household.roles[currentUserId] == 'admin'));

      for (final id in _selectedExpenseIds) {
        final expense = state.expenses.where((e) => e.id == id).firstOrNull;
        if (expense != null) {
          final isPayer = expense.paidBy.containsKey(currentUserId);
          if (isAdmin || isPayer) {
            authorizedIds.add(id);
          }
        }
      }
    } else {
      authorizedIds.addAll(_selectedExpenseIds);
    }

    if (authorizedIds.isEmpty) {
      setState(() {
        _selectedExpenseIds.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only the creator or space admin can delete these expenses.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Expenses'),
        content: Text(
          'Are you sure you want to delete ${authorizedIds.length} expenses?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final count = authorizedIds.length;
              for (final id in authorizedIds) {
                bloc.add(DeleteExpenseEvent(householdId, id));
              }
              setState(() {
                _selectedExpenseIds.clear();
              });
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(count == 1
                      ? 'Expense deleted successfully'
                      : '$count expenses deleted successfully'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _reloadList() {
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded && (hState.activeHouseholdId ?? '').isNotEmpty) {
      context.read<ExpenseListBloc>().add(WatchExpensesEvent(hState.activeHouseholdId!));
      return;
    }
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final hid = authState.user.activeHouseholdId ?? authState.user.personalHouseholdId ?? '';
      if (hid.isNotEmpty) {
        context.read<ExpenseListBloc>().add(WatchExpensesEvent(hid));
        return;
      }
    }
    try {
      final box = Hive.box('settings_box');
      final profileRaw = box.get('cached_user_profile');
      if (profileRaw != null) {
        Map<dynamic, dynamic>? map;
        if (profileRaw is String) {
          try {
            map = jsonDecode(profileRaw) as Map<dynamic, dynamic>?;
          } catch (_) {}
        } else if (profileRaw is Map) {
          map = profileRaw;
        }
        final hid = (map?['active_household_id'] ?? map?['activeHouseholdId'] ?? '') as String;
        if (hid.isNotEmpty) {
          context.read<ExpenseListBloc>().add(WatchExpensesEvent(hid));
          return;
        }
      }
    } catch (_) {}
  }
  
  String _formatDateRange(DateTime? start, DateTime? end) {
    final df = DateFormat('MMM d');
    if (start != null && end != null) {
      if (start.year == end.year && start.month == end.month && start.day == end.day) {
        return df.format(start);
      }
      return '${df.format(start)} – ${df.format(end)}';
    } else if (start != null) {
      return 'From ${df.format(start)}';
    } else if (end != null) {
      return 'Until ${df.format(end)}';
    }
    return 'Date Filter';
  }

  Widget _buildFilterBar(BuildContext context, ExpenseListLoaded state) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final allExpenses = state.expenses;
    final activeCategory = state.activeCategory;
    final startDate = state.startDate;
    final endDate = state.endDate;

    final hasDateFilter = startDate != null || endDate != null;
    final hasCategoryFilter = activeCategory != null;
    final activeFilterCount = (hasCategoryFilter ? 1 : 0) + (hasDateFilter ? 1 : 0);
    final hasAnyFilter = activeFilterCount > 0;

    final categoryCounts = <String, int>{};
    for (final e in allExpenses) {
      if (e.category.isNotEmpty &&
          e.category.toLowerCase() != 'settlement' &&
          e.title.toLowerCase() != 'payment') {
        categoryCounts[e.category] = (categoryCounts[e.category] ?? 0) + 1;
      }
    }

    final sortedCategories = categoryCounts.keys.toList()
      ..sort((a, b) => (categoryCounts[b] ?? 0).compareTo(categoryCounts[a] ?? 0));

    final primaryAccent = isDark ? AppColors.neonGreen : const Color(0xFF047857);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            // Filter Button Pill
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                HapticFeedback.lightImpact();
                _showFilterSheet(context);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: hasAnyFilter
                      ? primaryAccent.withValues(alpha: isDark ? 0.2 : 0.12)
                      : (isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6)),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hasAnyFilter
                        ? primaryAccent.withValues(alpha: 0.6)
                        : (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08)),
                    width: hasAnyFilter ? 1.4 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: hasAnyFilter ? primaryAccent : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: hasAnyFilter ? FontWeight.w700 : FontWeight.w600,
                        color: hasAnyFilter ? primaryAccent : theme.colorScheme.onSurface,
                      ),
                    ),
                    if (hasAnyFilter) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: primaryAccent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$activeFilterCount',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.black : Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Divider
            Container(
              width: 1,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08),
            ),

            // Active Date Range Pill
            if (hasDateFilter) ...[
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.read<ExpenseListBloc>().add(const FilterByDateRange(null, null));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: isDark ? 0.2 : 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.5),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today_rounded, size: 13, color: Colors.amber),
                      const SizedBox(width: 6),
                      Text(
                        _formatDateRange(startDate, endDate),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: isDark ? Colors.amber.shade200 : Colors.amber.shade900,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],

            // 'All' Category Chip
            _buildCategoryChip(
              context: context,
              label: 'All',
              count: allExpenses.length,
              isSelected: activeCategory == null,
              icon: Icons.all_inclusive_rounded,
              color: primaryAccent,
              onTap: () {
                HapticFeedback.selectionClick();
                context.read<ExpenseListBloc>().add(const FilterByCategory(null));
              },
            ),

            // Category Chips
            for (final cat in sortedCategories) ...[
              const SizedBox(width: 8),
              _buildCategoryChip(
                context: context,
                label: cat,
                count: categoryCounts[cat] ?? 0,
                isSelected: activeCategory?.toLowerCase() == cat.toLowerCase(),
                icon: AppColors.getCategoryIcon(cat),
                color: AppColors.getCategoryColor(cat),
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (activeCategory?.toLowerCase() == cat.toLowerCase()) {
                    context.read<ExpenseListBloc>().add(const FilterByCategory(null));
                  } else {
                    context.read<ExpenseListBloc>().add(FilterByCategory(cat));
                  }
                },
              ),
            ],

            // Reset Button
            if (hasAnyFilter) ...[
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  HapticFeedback.lightImpact();
                  final bloc = context.read<ExpenseListBloc>();
                  bloc.add(const FilterByCategory(null));
                  bloc.add(const FilterByDateRange(null, null));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh_rounded, size: 14, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Text(
                        'Reset',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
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
    );
  }

  Widget _buildCategoryChip({
    required BuildContext context,
    required String label,
    required int count,
    required bool isSelected,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: isDark ? 0.22 : 0.14)
              : (isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? color
                : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08)),
            width: isSelected ? 1.3 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? color : color.withValues(alpha: 0.8),
            ),
            const SizedBox(width: 5),
            Text(
              '$label ($count)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? (isDark ? Colors.white : color)
                    : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSelection(String expenseId) {
    setState(() {
      if (_selectedExpenseIds.contains(expenseId)) {
        _selectedExpenseIds.remove(expenseId);
      } else {
        _selectedExpenseIds.add(expenseId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isSelectionMode = _selectedExpenseIds.isNotEmpty;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authState = context.watch<AuthBloc>().state;
    final isGuest = authState is! Authenticated;
    final hState = context.watch<HouseholdBloc>().state;
    final householdId = isGuest
        ? 'demo'
        : ((hState is HouseholdsLoaded) ? hState.activeHouseholdId : null);
    String activeHouseholdName = isGuest ? 'Demo' : '';
    if (!isGuest && hState is HouseholdsLoaded &&
        householdId != null &&
        householdId.isNotEmpty) {
      for (final h in hState.households) {
        if (h.id == householdId) {
          activeHouseholdName = h.name;
          break;
        }
      }
      if (activeHouseholdName.isEmpty && hState.households.isNotEmpty) {
        activeHouseholdName = hState.households.first.name;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isSelectionMode ? '${_selectedExpenseIds.length} Selected' : 'Expenses'),
        leading: isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() {
                    _selectedExpenseIds.clear();
                  });
                },
              )
            : null,
        actions: [
          if (!isSelectionMode && activeHouseholdName.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: SpaceSwitcherButton(
                  spaceName: activeHouseholdName,
                ),
              ),
            ),
          if (isSelectionMode)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () {
                String? householdId;
                final hState = context.read<HouseholdBloc>().state;
                if (hState is HouseholdsLoaded) {
                  householdId = hState.activeHouseholdId;
                }

                if (householdId == null || householdId.isEmpty) {
                  final authState = context.read<AuthBloc>().state;
                  if (authState is Authenticated) {
                    householdId =
                        authState.user.activeHouseholdId ??
                        authState.user.personalHouseholdId;
                  }
                }

                if (householdId != null && householdId.isNotEmpty) {
                  _deleteSelectedExpenses(householdId);
                }
              },
            ),
        ],
      ),
      body: BlocConsumer<ExpenseListBloc, ExpenseListState>(
        listener: (context, state) {
          if (state is ExpenseListError) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        builder: (context, state) {
          final effectiveState = (state is ExpenseListInitial)
              ? const ExpenseListLoaded(expenses: [], filteredExpenses: [])
              : state;

          if (effectiveState is ExpenseListLoading) {
            return const CustomLoadingIndicator();
          } else if (effectiveState is ExpenseListLoaded) {
            final allExpenses = effectiveState.expenses;
            final expenses = effectiveState.filteredExpenses;

            if (allExpenses.isEmpty) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  final bottomInset = MediaQuery.paddingOf(context).bottom + 84.0;
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(32, 0, 32, bottomInset),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - bottomInset).clamp(0.0, double.infinity),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.receipt_long_rounded,
                                size: 64,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'No expenses yet',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add your first expense to track spending.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 28),
                            PremiumPrimaryButton(
                              key: TourRegistry.expensesEmptyAddKey,
                              onPressed: () {
                                GuestGuard.executeAddExpense(context, () async {
                                  final result = await context.push('/expenses/add');
                                  if (result != null && context.mounted) {
                                    WidgetsBinding.instance.addPostFrameCallback((_) {
                                      if (context.mounted) _reloadList();
                                    });
                                  }
                                });
                              },
                              icon: Icons.add_rounded,
                              label: 'Add Expense',
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            }

            final currentUserId = _getCurrentUserId(context);
            final hState = context.read<HouseholdBloc>().state;
            final Map<String, Household> householdMap = {};
            if (hState is HouseholdsLoaded) {
              for (final h in hState.households) {
                householdMap[h.id] = h;
              }
            }

            return Column(
              children: [
                _buildFilterBar(context, effectiveState),
                Expanded(
                  child: expenses.isEmpty
                      ? LayoutBuilder(
                          builder: (context, constraints) {
                            final bottomInset = MediaQuery.paddingOf(context).bottom + 84.0;
                            return SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(32, 0, 32, bottomInset),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: (constraints.maxHeight - bottomInset).clamp(0.0, double.infinity),
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(20),
                                        decoration: BoxDecoration(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.filter_alt_off_rounded,
                                          size: 48,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        'No matching expenses',
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'No expenses match your selected filters.',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 16),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          final bloc = context.read<ExpenseListBloc>();
                                          bloc.add(const FilterByCategory(null));
                                          bloc.add(const FilterByDateRange(null, null));
                                        },
                                        icon: const Icon(Icons.refresh_rounded, size: 18),
                                        label: const Text('Reset Filters'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      : RefreshIndicator(
                          onRefresh: () async {
                            await OfflineExpenseSyncService.syncNow();
                            _reloadList();
                          },
                          child: ListView.separated(
                cacheExtent: 500.0,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 188),
                itemCount: expenses.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final expense = expenses[index];
                  final isSelected = _selectedExpenseIds.contains(expense.id);

                  bool canEdit = false;
                  if (expense.householdId == 'demo') {
                    canEdit = true;
                  } else if (currentUserId != null) {
                    final household = householdMap[expense.householdId];
                    if (household != null) {
                      final isAdmin = household.createdBy == currentUserId ||
                          (household.roles[currentUserId] == 'admin');
                      final isPayer = expense.paidBy.containsKey(currentUserId);
                      canEdit = isAdmin || isPayer;
                    }
                  }
                  return Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: isSelected
                              ? Border.all(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 2,
                                )
                              : null,
                        ),
                        child: ExpenseCard(
                          expense: expense,
                          onLongPress: canEdit ? () => _toggleSelection(expense.id) : () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only the creator or space admin can manage this expense.'))),
                          onDelete: canEdit ? () {
                            context.read<ExpenseListBloc>().add(
                              DeleteExpenseEvent(
                                expense.householdId,
                                expense.id,
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Expense deleted successfully'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          } : () { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only the creator or space admin can delete this expense.'))); },
                          onTap: () {
                            if (isSelectionMode) {
                              if (!canEdit) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Only the creator or space admin can manage this expense.'),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                return;
                              }
                              _toggleSelection(expense.id);
                            } else {
                              final currentUserId = _getCurrentUserId(context);
                              final hState = context.read<HouseholdBloc>().state;
                              bool canEdit = false;
                              if (expense.householdId == 'demo') {
                                canEdit = true;
                              } else if (currentUserId != null && hState is HouseholdsLoaded) {
                                final household = hState.households.where((h) => h.id == expense.householdId).firstOrNull;
                                if (household != null) {
                                  final isAdmin = household.createdBy == currentUserId || (household.roles[currentUserId] == 'admin');
                                  final isPayer = expense.paidBy.containsKey(currentUserId);
                                  canEdit = isAdmin || isPayer;
                                }
                              }
                              context.push(
                                '/expenses/edit/${expense.id}',
                                extra: {
                                  'expense': expense,
                                  'isReadOnly': !canEdit,
                                },
                              );
                            }
                          },
                        ),
                      );
                },
              ),
            ),
        ),
      ],
    );
  } else if (state is ExpenseListError) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Error: ${state.message}'),
          ElevatedButton(onPressed: () {}, child: const Text('Retry')),
        ],
      ),
    );
  }
  return const SizedBox.shrink();
},
      ),
      floatingActionButtonLocation: const FloatingPillFabLocation(),
      floatingActionButton: BlocBuilder<ExpenseListBloc, ExpenseListState>(
        builder: (context, state) {
          final effectiveState = (state is ExpenseListInitial)
              ? const ExpenseListLoaded(expenses: [], filteredExpenses: [])
              : state;
          final bool isEmptyExpenses = effectiveState is ExpenseListLoaded &&
              effectiveState.expenses.isEmpty;

          if (isSelectionMode || isEmptyExpenses) {
            return const SizedBox.shrink();
          }

          final isDark = Theme.of(context).brightness == Brightness.dark;

          return Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: isDark
                    ? const [
                        Color(0xFF064E3B),
                        Color(0xFF047857),
                        Color(0xFF065F46),
                      ]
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
                  color: const Color(0xFF047857).withValues(
                    alpha: isDark ? 0.40 : 0.25,
                  ),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: FloatingActionButton(
              key: TourRegistry.expensesFabKey,
              heroTag: 'fab_expenses',
              backgroundColor: Colors.transparent,
              elevation: 0,
              highlightElevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () {
                HapticFeedback.lightImpact().catchError((_) {});
                GuestGuard.executeAddExpense(context, () async {
                  final result = await context.push('/expenses/add');
                  if (result != null && context.mounted) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (context.mounted) _reloadList();
                    });
                  }
                });
              },
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
            ),
          );
        },
      ),
    );
  }
}