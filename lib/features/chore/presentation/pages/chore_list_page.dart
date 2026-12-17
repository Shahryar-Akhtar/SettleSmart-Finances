import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/widgets/space_switcher_button.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/router/route_names.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';
import 'package:homehq/core/widgets/floating_pill_fab_location.dart';
import 'package:homehq/features/mascot/presentation/widgets/empty_chores_mascot.dart';

import '../../domain/entities/chore.dart';
import '../bloc/chore_list_bloc.dart';

import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:homehq/features/household/data/models/household_model.dart';

import '../widgets/chore_card.dart';

class ChoreListPage extends StatelessWidget {
  final String activeHouseholdId;

  const ChoreListPage({super.key, required this.activeHouseholdId});

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is Authenticated) {
              final hid =
                  state.user.activeHouseholdId ??
                  state.user.personalHouseholdId ??
                  '';
              if (hid.isNotEmpty) {
                context.read<ChoreListBloc>().add(WatchChoresEvent(hid));
              }
            } else if (state is Unauthenticated) {
              context.read<ChoreListBloc>().add(const WatchChoresEvent('demo'));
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
              final hid = state.activeHouseholdId;
              if (hid != null && hid.isNotEmpty) {
                context.read<ChoreListBloc>().add(WatchChoresEvent(hid));
              }
            }
          },
        ),
      ],
      child: const _ChoreListView(),
    );
  }
}

class _ChoreListView extends StatefulWidget {
  const _ChoreListView();

  @override
  State<_ChoreListView> createState() => _ChoreListViewState();
}

class _ChoreListViewState extends State<_ChoreListView> {
  CalendarFormat _calendarFormat = CalendarFormat.twoWeeks;
  DateTime _focusedDay = DateTime.now();
  late final DateTime _firstDay;
  late final DateTime _lastDay;

  @override
  void initState() {
    super.initState();
    _firstDay = DateTime.now().subtract(const Duration(days: 365));
    _lastDay = DateTime.now().add(const Duration(days: 365));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final authState = context.read<AuthBloc>().state;
        if (authState is! Authenticated) {
          context.read<ChoreListBloc>().add(const WatchChoresEvent('demo'));
          return;
        }
        final hState = context.read<HouseholdBloc>().state;
        if (hState is HouseholdsLoaded && hState.activeHouseholdId != null) {
          context.read<ChoreListBloc>().add(WatchChoresEvent(hState.activeHouseholdId!));
          if (hState.members.isEmpty) {
            context.read<HouseholdBloc>().add(LoadMembersEvent(hState.activeHouseholdId!));
          }
        }
      }
    });
  }

  void _showDeleteDialog(
    BuildContext context,
    String householdId,
    String choreId,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Chore'),
        content: const Text('Are you sure you want to delete this chore?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              context.read<ChoreListBloc>().add(
                DeleteChoreEvent(householdId, choreId),
              );
              Navigator.of(ctx).pop();
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hState = context.watch<HouseholdBloc>().state;
    final authState = context.watch<AuthBloc>().state;
    final isGuest = authState is! Authenticated;
    final userId = authState is Authenticated ? authState.user.uid : 'guest_user';

    Map<String, String> roles = {};
    Household? activeHousehold;
    List<HouseholdMember> activeMembers = [];

    final householdId = isGuest
        ? 'demo'
        : ((hState is HouseholdsLoaded) ? hState.activeHouseholdId : null);
    String activeHouseholdName = isGuest ? 'Demo' : '';
    if (isGuest) {
      activeHousehold = Household.demo;
      roles = const {'guest_user': 'owner'};
    } else if (hState is HouseholdsLoaded &&
        householdId != null &&
        householdId.isNotEmpty) {
      activeMembers = hState.members;
      for (final h in hState.households) {
        if (h.id == householdId) {
          activeHousehold = h;
          activeHouseholdName = h.name;
          roles = Map<String, String>.from(h.roles);
          break;
        }
      }
      if (activeHouseholdName.isEmpty && hState.households.isNotEmpty) {
        activeHousehold = hState.households.first;
        activeHouseholdName = hState.households.first.name;
        roles = Map<String, String>.from(activeHousehold.roles);
      }
      for (final m in activeMembers) {
        roles[m.uid] = m.role.toLowerCase();
      }
    }
    if (activeHousehold == null) {
      try {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_households');
        if (raw is List && raw.isNotEmpty) {
          final cachedList = raw
              .map((item) => HouseholdModel.fromJson(Map<dynamic, dynamic>.from(item as Map)))
              .toList();
          final matching = cachedList.where((h) => h.id == householdId).firstOrNull ?? cachedList.firstOrNull;
          if (matching != null) {
            activeHousehold = matching;
            if (activeHouseholdName.isEmpty) activeHouseholdName = matching.name;
            roles = Map<String, String>.from(matching.roles);
          }
        }
      } catch (_) {}
    }
    if (activeHouseholdName.isEmpty) {
      try {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_households');
        if (raw is List && raw.isNotEmpty) {
          final personal = raw.firstWhere(
            (h) => (h is Map) && (h['is_personal'] == true || h['name'] == 'Personal'),
            orElse: () => raw.first,
          );
          if (personal is Map && personal['name'] != null) {
            activeHouseholdName = personal['name'] as String;
          }
        }
      } catch (_) {}
    }

    final userRole = (roles[userId] ?? '').toLowerCase();
    final bool isSpaceAdmin = userRole == 'admin' ||
        (activeHousehold != null && activeHousehold.createdBy.isNotEmpty && activeHousehold.createdBy == userId) ||
        (activeHousehold != null && activeHousehold.isPersonal) ||
        activeMembers.any((m) => m.uid == userId && m.isAdmin);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chores'),
        centerTitle: true,
        actions: [
          BlocBuilder<ChoreListBloc, ChoreListState>(
            builder: (context, state) {
              final effectiveState = (state is ChoreListInitial)
                  ? const ChoreListLoaded(chores: [], filteredChores: [])
                  : state;
              final hasDateFilter = effectiveState is ChoreListLoaded &&
                  effectiveState.selectedDate != null;

              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasDateFilter)
                    Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _focusedDay = DateTime.now();
                          });
                          context.read<ChoreListBloc>().add(
                            const FilterChoresByDateEvent(null),
                          );
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: theme.colorScheme.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 12,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                DateFormat('MMM d').format(effectiveState.selectedDate!),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (activeHouseholdName.isNotEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 16.0),
                        child: SpaceSwitcherButton(
                          spaceName: activeHouseholdName,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<ChoreListBloc, ChoreListState>(
        builder: (context, state) {
          if (state is ChoreListLoading) {
            return const CustomLoadingIndicator();
          }
          if (state is ChoreListError) {
            return Center(child: Text(state.message));
          }
          final effectiveState = (state is ChoreListInitial)
              ? const ChoreListLoaded(chores: [], filteredChores: [])
              : state;
          if (effectiveState is ChoreListLoaded) {
            final state = effectiveState;
            // Get all chores (ignoring the date filter) to show markers on the calendar
            final allChores = state.chores;
            final displayedChores = state.filteredChores;

            return Column(
              children: [
                Container(
                  key: TourRegistry.choresCalendarKey,
                  child: TableCalendar<Chore>(
                  firstDay: _firstDay,
                  lastDay: _lastDay,
                  focusedDay: _focusedDay,
                  daysOfWeekHeight: 40.0,
                  calendarFormat: _calendarFormat,
                  availableCalendarFormats: const {
                    CalendarFormat.month: 'Month',
                    CalendarFormat.twoWeeks: '2 Weeks',
                    CalendarFormat.week: 'Week',
                  },
                  headerStyle: HeaderStyle(
                    formatButtonShowsNext: false,
                    titleCentered: false,
                    formatButtonDecoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    formatButtonTextStyle: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                    formatButtonPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  selectedDayPredicate: (day) {
                    return isSameDay(state.selectedDate, day);
                  },
                  onDaySelected: (selectedDay, focusedDay) {
                    if (!isSameDay(state.selectedDate, selectedDay)) {
                      setState(() {
                        _focusedDay = focusedDay;
                      });
                      context.read<ChoreListBloc>().add(
                        FilterChoresByDateEvent(selectedDay),
                      );
                    } else {
                      // Deselect if already selected
                      setState(() {
                        _focusedDay = DateTime.now();
                      });
                      context.read<ChoreListBloc>().add(
                        const FilterChoresByDateEvent(null),
                      );
                    }
                  },
                  onFormatChanged: (format) {
                    if (_calendarFormat != format) {
                      setState(() {
                        _calendarFormat = format;
                      });
                    }
                  },
                  onPageChanged: (focusedDay) {
                    _focusedDay = focusedDay;
                  },
                  eventLoader: (day) {
                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    final calendarDay = DateTime(day.year, day.month, day.day);

                    return allChores.where((c) {
                      if (!isSameDay(c.dueDate, day)) return false;
                      // On past days, only show alert dots for overdue/incomplete chores
                      if (calendarDay.isBefore(today)) {
                        return !c.isCompleted;
                      }
                      return true;
                    }).toList();
                  },
                  calendarStyle: CalendarStyle(
                    selectedDecoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF10B981).withValues(alpha: 0.45),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    selectedTextStyle: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    todayDecoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    todayTextStyle: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                    markerDecoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                ),
                // Segmented Filter Bar: Active vs Done (Below Calendar, Above Cards)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.3),
                      ),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildFilterSegment(
                            context: context,
                            label: 'Active',
                            count: allChores.where((c) => !c.isCompleted).length,
                            isSelected: !state.showCompleted,
                            icon: Icons.checklist_rounded,
                            activeColor: Theme.of(context).colorScheme.primary,
                            onTap: () {
                              if (state.showCompleted) {
                                HapticFeedback.lightImpact();
                                context.read<ChoreListBloc>().add(
                                  const FilterChoresEvent(false),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _buildFilterSegment(
                            context: context,
                            label: 'Done',
                            count: allChores.where((c) => c.isCompleted).length,
                            isSelected: state.showCompleted,
                            icon: Icons.check_circle_rounded,
                            activeColor: const Color(0xFF10B981),
                            onTap: () {
                              if (!state.showCompleted) {
                                HapticFeedback.lightImpact();
                                context.read<ChoreListBloc>().add(
                                  const FilterChoresEvent(true),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: displayedChores.isEmpty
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
                                  child: Builder(
                              builder: (context) {
                                if (allChores.isEmpty) {
                                  // Truly 0 chores in this household
                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const EmptyChoresMascot(size: 110),
                                      const SizedBox(height: 16),
                                      Text(
                                        'No chores found',
                                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Notey is looking around. Add the first chore for the flat.',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 28),
                                      PremiumPrimaryButton(
                                        key: TourRegistry.choresEmptyAddKey,
                                        onPressed: () => GuestGuard.executeAddChore(context, () async {
                                          final canProceed = await OfflineGuard.check(context, featureName: 'Create chores');
                                          if (!canProceed) return;
                                          if (!context.mounted) return;
                                          await context.pushNamed(RouteNames.addChore);
                                          if (context.mounted) {
                                            final hState = context.read<HouseholdBloc>().state;
                                            if (hState is HouseholdsLoaded) {
                                              final hId = hState.activeHouseholdId;
                                              if (hId != null) {
                                                context.read<ChoreListBloc>().add(WatchChoresEvent(hId));
                                              }
                                            }
                                          }
                                        }),
                                        icon: Icons.add_rounded,
                                        label: 'Add Chore',
                                      ),
                                    ],
                                  );
                                } else if (state.selectedDate != null) {
                                  // Filtered by date, no chores for that date
                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(22),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.event_available_rounded,
                                          size: 52,
                                          color: Theme.of(context).colorScheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      Text(
                                        'No chores on this date',
                                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'There are no chores scheduled for ${DateFormat.MMMd().format(state.selectedDate!)}.',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 24),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          setState(() {
                                            _focusedDay = DateTime.now();
                                          });
                                          context.read<ChoreListBloc>().add(const FilterChoresByDateEvent(null));
                                        },
                                        icon: const Icon(Icons.clear_rounded, size: 18),
                                        label: const Text('Clear Date Filter'),
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                        ),
                                      ),
                                    ],
                                  );
                                } else if (state.showCompleted) {
                                  // Viewing completed, but 0 completed yet
                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(22),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981).withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.task_alt_rounded,
                                          size: 52,
                                          color: Color(0xFF10B981),
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      Text(
                                        'No completed chores yet',
                                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'When you finish a chore, tap its checkbox to mark it done. Completed chores will appear here.',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 24),
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          context.read<ChoreListBloc>().add(const FilterChoresEvent(false));
                                        },
                                        icon: const Icon(Icons.checklist_rounded, size: 18),
                                        label: const Text('View Active Chores'),
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                        ),
                                      ),
                                    ],
                                  );
                                } else {
                                  // All active chores done!
                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(22),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withValues(alpha: 0.12),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.celebration_rounded,
                                          size: 52,
                                          color: Colors.amber,
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      Text(
                                        'All chores completed! 🎉',
                                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Great work! You have checked off all active chores in this space.',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 24),
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          context.read<ChoreListBloc>().add(const FilterChoresEvent(true));
                                        },
                                        icon: const Icon(Icons.check_circle_rounded, size: 18),
                                        label: const Text('View Completed Chores'),
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                        ),
                                      ),
                                    ],
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 188),
                          children: [
                            if (state.showCompleted) ...[
                              // Grouped view for Done tab: separate one-time (Completed) and recurring (Repeated)
                              Builder(
                                builder: (context) {
                                  final completedOnce = displayedChores
                                      .where((c) => c.frequency == ChoreFrequency.once)
                                      .toList();
                                  final completedRepeated = displayedChores
                                      .where((c) => c.frequency != ChoreFrequency.once)
                                      .toList();

                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (completedRepeated.isNotEmpty) ...[
                                        Text(
                                          'Repeated',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ).animate().fadeIn().slideX(),
                                        const SizedBox(height: 8),
                                        ...completedRepeated.map(
                                          (chore) => _buildChoreCard(
                                            context,
                                            chore,
                                            userId,
                                            isSpaceAdmin,
                                          ),
                                        ),
                                        if (completedOnce.isNotEmpty)
                                          const SizedBox(height: 16),
                                      ],
                                      if (completedOnce.isNotEmpty) ...[
                                        Text(
                                          'Completed',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ).animate().fadeIn().slideX(),
                                        const SizedBox(height: 8),
                                        ...completedOnce.map(
                                          (chore) => _buildChoreCard(
                                            context,
                                            chore,
                                            userId,
                                            isSpaceAdmin,
                                          ),
                                        ),
                                      ],
                                    ],
                                  );
                                },
                              ),
                            ] else if (state.selectedDate == null) ...[
                              // Grouped view when NO date is selected
                              Builder(
                                builder: (context) {
                                  final overdue = <Chore>[];
                                  final today = <Chore>[];
                                  final upcoming = <Chore>[];
                                  for (final c in displayedChores) {
                                    if (c.isOverdue) {
                                      overdue.add(c);
                                    } else if (c.isDueToday) {
                                      today.add(c);
                                    } else {
                                      upcoming.add(c);
                                    }
                                  }
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (overdue.isNotEmpty) ...[
                                        Text(
                                          'Overdue',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .error,
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ).animate().fadeIn().slideX(),
                                        const SizedBox(height: 8),
                                        ...overdue.map(
                                          (chore) => _buildChoreCard(
                                            context,
                                            chore,
                                            userId,
                                            isSpaceAdmin,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                      ],
                                      if (today.isNotEmpty) ...[
                                        Text(
                                          'Today',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ).animate().fadeIn().slideX(),
                                        const SizedBox(height: 8),
                                        ...today.map(
                                          (chore) => _buildChoreCard(
                                            context,
                                            chore,
                                            userId,
                                            isSpaceAdmin,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                      ],
                                      if (upcoming.isNotEmpty) ...[
                                        Text(
                                          'Upcoming',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ).animate().fadeIn().slideX(),
                                        const SizedBox(height: 8),
                                        ...upcoming.map(
                                          (chore) => _buildChoreCard(
                                            context,
                                            chore,
                                            userId,
                                            isSpaceAdmin,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                      ],
                                    ],
                                  );
                                },
                              ),
                            ] else ...[
                              // Flat view when a date is selected
                              ...displayedChores.map(
                                (chore) => _buildChoreCard(
                                  context,
                                  chore,
                                  userId,
                                  isSpaceAdmin,
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ],
            );
          }
          return const SizedBox.shrink();
        },
      ),
      floatingActionButtonLocation: const FloatingPillFabLocation(),
      floatingActionButton: BlocBuilder<ChoreListBloc, ChoreListState>(
        builder: (context, state) {
          final effectiveState = (state is ChoreListInitial)
              ? const ChoreListLoaded(chores: [], filteredChores: [])
              : state;
          final bool isChoresEmpty = effectiveState is ChoreListLoaded && effectiveState.chores.isEmpty;

          if (isChoresEmpty) {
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
              key: TourRegistry.choresFabKey,
              heroTag: 'fab_chores',
              backgroundColor: Colors.transparent,
              elevation: 0,
              highlightElevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () {
                HapticFeedback.lightImpact().catchError((_) {});
                GuestGuard.executeAddChore(context, () async {
                  final canProceed = await OfflineGuard.check(
                    context,
                    featureName: 'Create chores',
                  );
                  if (!canProceed) return;
                  if (!context.mounted) return;
                  await context.pushNamed(RouteNames.addChore);
                  if (context.mounted) {
                    final hState = context.read<HouseholdBloc>().state;
                    if (hState is HouseholdsLoaded) {
                      final hId = hState.activeHouseholdId;
                      if (hId != null) {
                        context.read<ChoreListBloc>().add(WatchChoresEvent(hId));
                      }
                    }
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

  Widget _buildFilterSegment({
    required BuildContext context,
    required String label,
    required int count,
    required bool isSelected,
    required IconData icon,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selectedAccentColor = isDark
        ? const Color(0xFF10B981)
        : (activeColor == const Color(0xFF10B981)
            ? const Color(0xFF047857)
            : theme.colorScheme.primary);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark
                    ? const Color(0xFF161F28)
                    : (activeColor == const Color(0xFF10B981)
                        ? const Color(0xFF10B981).withValues(alpha: 0.16)
                        : theme.colorScheme.surface))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isSelected
                ? Border.all(
                    color: isDark
                        ? const Color(0xFF10B981).withValues(alpha: 0.45)
                        : (activeColor == const Color(0xFF10B981)
                            ? const Color(0xFF10B981).withValues(alpha: 0.45)
                            : theme.colorScheme.primary.withValues(alpha: 0.35)),
                    width: 1,
                  )
                : null,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.25)
                          : theme.colorScheme.shadow.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: isSelected
                    ? selectedAccentColor
                    : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    count > 0 ? '$label ($count)' : label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: isSelected
                          ? selectedAccentColor
                          : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChoreCard(
    BuildContext context,
    Chore chore,
    String userId,
    bool isSpaceAdmin,
  ) {
    final isCreator = chore.createdBy.isNotEmpty && chore.createdBy == userId;
    final canEdit = isSpaceAdmin || isCreator;
    final canDelete = isSpaceAdmin || isCreator;

    // Check toggle permission
    final assigned = chore.assignedTo.trim().toLowerCase();
    final isAssigned = (userId.isNotEmpty && assigned == userId.toLowerCase()) ||
        (userId.isNotEmpty && chore.rotationList.map((e) => e.toLowerCase()).contains(userId.toLowerCase()));
    final isEveryone = assigned.isEmpty ||
        assigned == 'everyone' ||
        assigned == 'anyone' ||
        (chore.assignedToName?.trim().toLowerCase() == 'anyone') ||
        (chore.assignedToName?.trim().toLowerCase() == 'all members');
    final canToggle = isSpaceAdmin || isCreator || isAssigned || isEveryone;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: ChoreCard(
        chore: chore,
        canDelete: canDelete,
        onToggle: () {
          if (!GuestGuard.isAuthenticated(context) && chore.householdId == 'demo') {
            context.read<ChoreListBloc>().add(
              ToggleChoreEvent(chore.householdId, chore.id, !chore.isCompleted),
            );
            return;
          }
          GuestGuard.execute(context, () {
            if (canToggle) {
              context.read<ChoreListBloc>().add(
                ToggleChoreEvent(chore.householdId, chore.id, !chore.isCompleted),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Only the admin, creator, or assigned person can complete this chore.',
                  ),
                ),
              );
            }
          });
        },
        onTap: () {
          if (!GuestGuard.isAuthenticated(context) && chore.householdId == 'demo') {
            context.pushNamed(
              RouteNames.editChore,
              pathParameters: {'id': chore.id},
              extra: {
                'chore': chore,
                'isReadOnly': false,
              },
            );
            return;
          }
          GuestGuard.execute(context, () async {
            final canProceed = await OfflineGuard.check(context, featureName: 'View chores');
            if (!canProceed) return;
            if (!context.mounted) return;
            await context.pushNamed(
              RouteNames.editChore,
              pathParameters: {'id': chore.id},
              extra: {
                'chore': chore,
                'isReadOnly': !canEdit,
              },
            );
            if (context.mounted) {
              final hState = context.read<HouseholdBloc>().state;
              if (hState is HouseholdsLoaded && hState.activeHouseholdId != null) {
                context.read<ChoreListBloc>().add(WatchChoresEvent(hState.activeHouseholdId!));
              }
            }
          });
        },
        onDelete: () {
          if (!canDelete) return;
          if (!GuestGuard.isAuthenticated(context) && chore.householdId == 'demo') {
            _showDeleteDialog(context, chore.householdId, chore.id);
            return;
          }
          GuestGuard.execute(context, () async {
            final canProceed = await OfflineGuard.check(context, featureName: 'Delete chores');
            if (!canProceed) return;
            if (!context.mounted) return;
            if (canDelete) {
              _showDeleteDialog(context, chore.householdId, chore.id);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Only admins or the creator can delete this chore.',
                  ),
                ),
              );
            }
          });
        },
      ),
    ).animate().fadeIn().slideY(begin: 0.1, end: 0);
  }
}

