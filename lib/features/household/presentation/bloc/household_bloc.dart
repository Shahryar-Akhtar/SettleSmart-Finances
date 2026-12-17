import 'dart:async';
import 'dart:convert';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:injectable/injectable.dart';

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_list_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/features/chat/services/space_chat_service.dart';
import '../../data/models/household_model.dart';
import '../../data/models/household_member_model.dart';
import '../../domain/entities/household.dart';
import '../../domain/entities/household_member.dart';
import '../../domain/usecases/add_friend_to_household.dart';
import '../../domain/usecases/create_household.dart';
import '../../domain/usecases/get_household_members.dart';
import '../../domain/usecases/get_user_households.dart';
import '../../domain/usecases/join_household.dart';
import '../../domain/usecases/leave_household.dart';
import '../../domain/usecases/set_active_household.dart';
import '../../domain/usecases/watch_household.dart';

sealed class HouseholdEvent extends Equatable {
  const HouseholdEvent();

  @override
  List<Object> get props => [];
}

class ClearHouseholdEvent extends HouseholdEvent {
  const ClearHouseholdEvent();
}

class CreateHouseholdEvent extends HouseholdEvent {
  final String name;
  final String currency;
  const CreateHouseholdEvent({required this.name, required this.currency});
  @override
  List<Object> get props => [name, currency];
}

class AddFriendToHouseholdEvent extends HouseholdEvent {
  final String friendId;
  final String householdId;

  const AddFriendToHouseholdEvent({
    required this.friendId,
    required this.householdId,
  });

  @override
  List<Object> get props => [friendId, householdId];
}

class JoinHouseholdEvent extends HouseholdEvent {
  final String inviteCode;
  const JoinHouseholdEvent(this.inviteCode);
  @override
  List<Object> get props => [inviteCode];
}

class LeaveHouseholdEvent extends HouseholdEvent {
  final String householdId;
  final bool keepExpenses;
  final String? newAdminId;
  const LeaveHouseholdEvent(this.householdId, {this.keepExpenses = false, this.newAdminId});
  @override
  List<Object> get props => [householdId, keepExpenses, if (newAdminId != null) newAdminId!];
}

class LoadHouseholdsEvent extends HouseholdEvent {}

class InitializeHouseholdEvent extends HouseholdEvent {
  final String activeHouseholdId;
  const InitializeHouseholdEvent(this.activeHouseholdId);
  @override
  List<Object> get props => [activeHouseholdId];
}

class LoadMembersEvent extends HouseholdEvent {
  final String householdId;
  const LoadMembersEvent(this.householdId);
  @override
  List<Object> get props => [householdId];
}

class SetActiveHouseholdEvent extends HouseholdEvent {
  final String householdId;
  const SetActiveHouseholdEvent(this.householdId);
  @override
  List<Object> get props => [householdId];
}

class RefreshHouseholdEvent extends HouseholdEvent {}

sealed class HouseholdState extends Equatable {
  const HouseholdState();

  @override
  List<Object?> get props => [];
}

class HouseholdInitial extends HouseholdState {}

class HouseholdLoading extends HouseholdState {}

class HouseholdsLoaded extends HouseholdState {
  final List<Household> households;
  final List<HouseholdMember> members;
  final String? activeHouseholdId;

  const HouseholdsLoaded({
    required this.households,
    required this.members,
    this.activeHouseholdId,
  });

  @override
  List<Object?> get props => [households, members, activeHouseholdId];
}

class HouseholdActionSuccess extends HouseholdState {
  final String message;
  const HouseholdActionSuccess(this.message);
  @override
  List<Object> get props => [message];
}

class HouseholdError extends HouseholdState {
  final String message;
  const HouseholdError(this.message);
  @override
  List<Object> get props => [message];
}

@injectable
class HouseholdBloc extends Bloc<HouseholdEvent, HouseholdState> {
  final CreateHousehold createHousehold;
  final JoinHousehold joinHousehold;
  final LeaveHousehold leaveHousehold;

  final GetHouseholdMembers getHouseholdMembers;
  final SetActiveHousehold setActiveHousehold;
  final WatchHousehold watchHousehold;
  final GetUserHouseholds getUserHouseholds;
  final AddFriendToHousehold addFriendToHousehold;

  List<Household> _households = [];
  List<HouseholdMember> _members = [];
  String? _activeHouseholdId;
  final Map<String, List<HouseholdMember>> _householdMembersCache = {};
  StreamSubscription<ConnectivityRestoredEvent>? _connectivitySub;
  RealtimeChannel? _membersChannel;

  void _setupRealtimeMembersSubscription(String householdId) {
    if (householdId.isEmpty) return;
    try {
      if (_membersChannel != null) {
        Supabase.instance.client.removeChannel(_membersChannel!);
        _membersChannel = null;
      }
      _membersChannel = Supabase.instance.client
          .channel('household_members_sync_$householdId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'household_members',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'household_id',
              value: householdId,
            ),
            callback: (payload) {
              add(LoadMembersEvent(householdId));
            },
          )
          .subscribe();
    } catch (_) {}
  }

  Household get _demoHousehold {
    String curr = 'USD';
    try {
      if (Hive.isBoxOpen('settings_box')) {
        curr = Hive.box<dynamic>('settings_box').get('currencyCode', defaultValue: 'USD') as String;
      }
    } catch (_) {}
    return Household.demo.copyWith(currency: curr);
  }

  HouseholdBloc({
    required this.createHousehold,
    required this.joinHousehold,
    required this.leaveHousehold,

    required this.getHouseholdMembers,
    required this.setActiveHousehold,
    required this.watchHousehold,
    required this.getUserHouseholds,
    required this.addFriendToHousehold,
  }) : super(HouseholdInitial()) {
    on<CreateHouseholdEvent>(_onCreateHousehold);
    on<JoinHouseholdEvent>(_onJoinHousehold);
    on<LeaveHouseholdEvent>(_onLeaveHousehold);

    on<LoadHouseholdsEvent>(_onLoadHouseholds);
    on<InitializeHouseholdEvent>(_onInitializeHousehold);
    on<ClearHouseholdEvent>((event, emit) {
      _households = [_demoHousehold];
      _activeHouseholdId = 'demo';
      _members = [
        const HouseholdMember(
          uid: 'guest_user',
          displayName: 'Guest User',
          email: '',
          role: 'owner',
        ),
      ];
      _emitLoaded(emit);
    });
    on<LoadMembersEvent>(_onLoadMembers);
    on<AddFriendToHouseholdEvent>(_onAddFriendToHousehold);
    on<SetActiveHouseholdEvent>(_onSetActiveHousehold);
    on<RefreshHouseholdEvent>(_onRefreshHousehold);

    _connectivitySub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      add(LoadHouseholdsEvent());
    });
  }

  void _emitLoaded(Emitter<HouseholdState> emit) {
    if (_activeHouseholdId != null && _activeHouseholdId!.isNotEmpty) {
      try {
        if (Hive.isBoxOpen('settings_box')) {
          Hive.box<dynamic>('settings_box').put('last_active_household_id', _activeHouseholdId);
        }
      } catch (_) {}
    }
    final sorted = List<Household>.from(_households)
      ..sort((a, b) {
        if (a.isPersonal && !b.isPersonal) return -1;
        if (!a.isPersonal && b.isPersonal) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    emit(
      HouseholdsLoaded(
        households: sorted,
        members: _members,
        activeHouseholdId: _activeHouseholdId,
      ),
    );
  }

  Future<void> _onCreateHousehold(
    CreateHouseholdEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    emit(HouseholdLoading());
    final result = await createHousehold(
      CreateHouseholdParams(name: event.name, currency: event.currency),
    );
    result.fold(
      (failure) {
        emit(HouseholdError(failure.message));
        _emitLoaded(emit);
      },
      (household) {
        _activeHouseholdId = household.id;
        emit(const HouseholdActionSuccess('Space created successfully'));
        add(LoadHouseholdsEvent()); // Reload households
      },
    );
  }

  Future<void> _onJoinHousehold(
    JoinHouseholdEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    emit(HouseholdLoading());
    final result = await joinHousehold(event.inviteCode);
    result.fold(
      (failure) {
        emit(HouseholdError(failure.message));
        _emitLoaded(emit);
      },
      (household) {
        _activeHouseholdId = household.id;
        ExpenseCacheManager.removeHouseholdExpenses(household.id);
        DashboardRepositoryImpl.clearCache(household.id);
        BudgetService.clearHouseholdCache(household.id);
        ExpenseListBloc.clearHouseholdCache(household.id);
        emit(const HouseholdActionSuccess('Joined space successfully'));
        add(LoadHouseholdsEvent()); // Reload households
        add(LoadMembersEvent(household.id));
      },
    );
  }

  Future<void> _onAddFriendToHousehold(
    AddFriendToHouseholdEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    emit(HouseholdLoading());
    final result = await addFriendToHousehold(
      AddFriendToHouseholdParams(
        friendId: event.friendId,
        householdId: event.householdId,
      ),
    );
    result.fold(
      (failure) {
        emit(HouseholdError(failure.message));
        _emitLoaded(emit);
      },
      (_) {
        emit(const HouseholdActionSuccess('Invite sent to friend!'));
        add(LoadMembersEvent(event.householdId));
      },
    );
  }

  Future<void> _onLeaveHousehold(
    LeaveHouseholdEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    final result = await leaveHousehold(
      LeaveHouseholdParams(
        householdId: event.householdId,
        keepExpenses: event.keepExpenses,
        newAdminId: event.newAdminId,
      ),
    );
    result.fold(
      (failure) {
        emit(HouseholdError(failure.message));
        _emitLoaded(emit);
      },
      (success) {
        // Purge left household from cache immediately
        ExpenseCacheManager.removeHouseholdExpenses(event.householdId);
        DashboardRepositoryImpl.clearCache(event.householdId);
        BudgetService.clearHouseholdCache(event.householdId);
        ExpenseListBloc.clearHouseholdCache(event.householdId);
        SpaceChatService.instance.clearHouseholdChatCache(event.householdId);
        try {
          if (Hive.isBoxOpen('expenses_box')) {
            Hive.box<dynamic>('expenses_box').delete('cached_expenses_${event.householdId}');
          }
          if (Hive.isBoxOpen('settings_box')) {
            Hive.box<dynamic>('settings_box').delete('cached_members_${event.householdId}');
          }
        } catch (_) {}
        _households.removeWhere((h) => h.id == event.householdId);

        if (_activeHouseholdId == event.householdId) {
          final personal = _households.where((h) => h.isPersonal).firstOrNull;
          _activeHouseholdId =
              personal?.id ??
              _households
                  .where((h) => h.id != event.householdId)
                  .firstOrNull
                  ?.id;
        }
        final message = event.keepExpenses
            ? 'Left space. Expenses saved to Personal space!'
            : 'Left space';
        emit(HouseholdActionSuccess(message));
        add(LoadHouseholdsEvent()); // Reload households
      },
    );
  }

  void _hydrateFromCacheOrProfile({String? activeId}) {
    final hasOnlyDemo = _households.length == 1 && _households.first.id == 'demo';
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null && hasOnlyDemo) {
      _households = [];
      _activeHouseholdId = null;
      _members = [];
    } else if (_households.isNotEmpty) {
      return;
    }
    try {
      final box = Hive.box<dynamic>('settings_box');
      final raw = box.get('cached_households');
      if (raw is List && raw.isNotEmpty) {
        _households = raw
            .map((item) => HouseholdModel.fromJson(Map<dynamic, dynamic>.from(item as Map)))
            .toList();
      }
      if (_households.isEmpty) {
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
          if (map != null) {
            final activeHid = (map['active_household_id'] ?? map['activeHouseholdId'] ?? '') as String;
            final List<String> hhIds = ((map['household_ids'] ?? map['householdIds']) as List?)
                ?.map((e) => e.toString())
                .toList() ?? <String>[];
            final String fallbackId = activeHid.isNotEmpty
                ? activeHid
                : (hhIds.isNotEmpty
                    ? hhIds.first
                    : (activeId != null && activeId.isNotEmpty
                        ? activeId
                        : 'personal'));
            final uid = (map['id'] ?? map['uid'] ?? '') as String;
            final personalH = HouseholdModel(
              id: fallbackId,
              name: 'Personal',
              inviteCode: '',
              memberIds: uid.isNotEmpty ? [uid] : [],
              roles: uid.isNotEmpty ? {uid: 'admin'} : {},
              createdBy: uid,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
              currency: 'USD',
            );
            _households = [personalH];
            _activeHouseholdId ??= fallbackId;
          }
        }
      }
      if (_activeHouseholdId == null || _activeHouseholdId!.isEmpty || (user != null && _activeHouseholdId == 'demo')) {
        final savedHid = box.get('last_active_household_id');
        if (savedHid is String && savedHid.isNotEmpty && (user == null || savedHid != 'demo')) {
          _activeHouseholdId = savedHid;
        } else {
          _activeHouseholdId = null;
        }
      }
      if (_activeHouseholdId == null || _activeHouseholdId!.isEmpty || (user != null && _activeHouseholdId == 'demo')) {
        final personal = _households.where((h) => h.isPersonal).firstOrNull;
        _activeHouseholdId = personal?.id ?? (_households.where((h) => h.id != 'demo').firstOrNull?.id);
      }
      if (_households.isNotEmpty) {
        for (final h in _households) {
          final raw = box.get('cached_members_${h.id}');
          if (raw is List && raw.isNotEmpty) {
            final mList = raw
                .map((m) => HouseholdMemberModel.fromJson(Map<String, dynamic>.from(m as Map)))
                .toList();
            _householdMembersCache[h.id] = mList;
            if (h.id == _activeHouseholdId) {
              _members = mList;
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _onLoadHouseholds(
    LoadHouseholdsEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _households = [_demoHousehold];
      _activeHouseholdId = 'demo';
      _members = [
        const HouseholdMember(
          uid: 'guest_user',
          displayName: 'Guest User',
          email: '',
          role: 'owner',
        ),
      ];
      _emitLoaded(emit);
      return;
    }

    _hydrateFromCacheOrProfile();
    if (_households.isNotEmpty) {
      _emitLoaded(emit);
    } else {
      emit(HouseholdLoading());
    }

    if (!NetworkInfoService.lastKnownOnline && _households.isNotEmpty) {
      return;
    }

    final result = await getUserHouseholds(const NoParams());
    result.fold((failure) {
      if (_households.isEmpty) {
        emit(HouseholdError(failure.message));
      } else {
        _emitLoaded(emit);
      }
    }, (households) {
      _households = households;
      if (_activeHouseholdId == null || _activeHouseholdId!.isEmpty || _activeHouseholdId == 'demo') {
        final personal = _households.where((h) => h.isPersonal).firstOrNull;
        _activeHouseholdId = personal?.id ?? (_households.where((h) => h.id != 'demo').firstOrNull?.id);
      }
      final activeIds = households.map((h) => h.id).toSet();
      ExpenseCacheManager.purgeOrphanHouseholds(activeIds);
      try {
        if (Hive.isBoxOpen('settings_box')) {
          final box = Hive.box<dynamic>('settings_box');
          for (final h in households) {
            final raw = box.get('cached_members_${h.id}');
            if (raw is List && raw.isNotEmpty) {
              _householdMembersCache[h.id] = raw
                  .map((m) => HouseholdMemberModel.fromJson(Map<String, dynamic>.from(m as Map)))
                  .toList();
            }
          }
        }
      } catch (_) {}
      _emitLoaded(emit);
      if (_activeHouseholdId != null && _activeHouseholdId!.isNotEmpty) {
        add(LoadMembersEvent(_activeHouseholdId!));
      }
    });
  }

  Future<void> _onLoadMembers(
    LoadMembersEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    if (event.householdId == 'demo') {
      _members = [
        const HouseholdMember(
          uid: 'guest_user',
          displayName: 'Guest User',
          email: '',
          role: 'owner',
        ),
      ];
      _emitLoaded(emit);
      return;
    }
    _setupRealtimeMembersSubscription(event.householdId);
    final result = await getHouseholdMembers(event.householdId);
    result.fold(
      (failure) {
        _emitLoaded(emit);
      },
      (members) {
        _members = members;
        _householdMembersCache[event.householdId] = members;
        _emitLoaded(emit);
        try {
          if (Hive.isBoxOpen('settings_box')) {
            final box = Hive.box<dynamic>('settings_box');
            box.put('cached_members_${event.householdId}', members.map((m) => {
              'uid': m.uid,
              'displayName': m.displayName,
              'photoUrl': m.photoUrl,
              'role': m.role,
              'joined_at': m.joinedAt?.toIso8601String(),
            }).toList());
          }
        } catch (_) {}
      },
    );
  }

  Future<void> _onSetActiveHousehold(
    SetActiveHouseholdEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    if (event.householdId == 'demo') {
      _activeHouseholdId = 'demo';
      _members = [
        const HouseholdMember(
          uid: 'guest_user',
          displayName: 'Guest User',
          email: '',
          role: 'owner',
        ),
      ];
      _emitLoaded(emit);
      return;
    }
    _activeHouseholdId = event.householdId;

    // 1. Instant check in memory cache (0ms, smooth, zero flicker)
    if (_householdMembersCache.containsKey(event.householdId) &&
        _householdMembersCache[event.householdId]!.isNotEmpty) {
      _members = _householdMembersCache[event.householdId]!;
    } else {
      // 2. Check local Hive disk cache (0ms)
      try {
        final box = Hive.box<dynamic>('settings_box');
        await box.put('last_active_household_id', event.householdId);
        final rawMembers = box.get('cached_members_${event.householdId}');
        if (rawMembers is List && rawMembers.isNotEmpty) {
          _members = rawMembers
              .map((m) => HouseholdMemberModel.fromJson(Map<String, dynamic>.from(m as Map)))
              .toList();
          _householdMembersCache[event.householdId] = _members;
        } else {
          // If this is Personal space, synthesize the owner member immediately
          final isPersonal = _households
              .where((h) => h.id == event.householdId)
              .firstOrNull
              ?.isPersonal ?? false;
          if (isPersonal) {
            final user = Supabase.instance.client.auth.currentUser;
            if (user != null) {
              final myMember = HouseholdMember(
                uid: user.id,
                displayName: user.userMetadata?['display_name'] as String? ?? 'You',
                email: user.email ?? '',
                photoUrl: user.userMetadata?['photo_url'] as String?,
                role: 'owner',
              );
              _members = [myMember];
              _householdMembersCache[event.householdId] = _members;
            } else {
              _members = [];
            }
          }
        }
      } catch (_) {
        _members = [];
      }
    }

    _emitLoaded(emit);
    add(LoadMembersEvent(event.householdId));
    // Now trigger the remote change so auth profile gets updated
    final result = await setActiveHousehold(event.householdId);
    result.fold((failure) {
      emit(HouseholdError(failure.message));
      _emitLoaded(emit);
    }, (success) {});
  }

  Future<void> _onInitializeHousehold(
    InitializeHouseholdEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    _activeHouseholdId = event.activeHouseholdId;
    _hydrateFromCacheOrProfile(activeId: event.activeHouseholdId);
    if (_households.isNotEmpty) {
      _emitLoaded(emit);
    } else {
      emit(HouseholdLoading());
    }

    if (!NetworkInfoService.lastKnownOnline && _households.isNotEmpty) {
      return;
    }

    final householdsResult = await getUserHouseholds(const NoParams());
    await householdsResult.fold(
      (failure) async {
        if (_households.isEmpty) {
          emit(HouseholdError(failure.message));
        } else {
          _emitLoaded(emit);
        }
      },
      (households) async {
        _households = households;
        if (_activeHouseholdId == null || _activeHouseholdId!.isEmpty || _activeHouseholdId == 'demo') {
          final personal = _households.where((h) => h.isPersonal).firstOrNull;
          _activeHouseholdId = personal?.id ?? (_households.where((h) => h.id != 'demo').firstOrNull?.id);
        }
        if (_activeHouseholdId != null && _activeHouseholdId!.isNotEmpty) {
          final membersResult = await getHouseholdMembers(_activeHouseholdId!);
          membersResult.fold(
            (failure) {
              _emitLoaded(emit);
            },
            (members) {
              _members = members;
              _emitLoaded(emit);
            },
          );
        } else {
          _emitLoaded(emit);
        }
      },
    );
  }

  Future<void> _onRefreshHousehold(
    RefreshHouseholdEvent event,
    Emitter<HouseholdState> emit,
  ) async {
    // Background refresh
    if (_activeHouseholdId != null && _activeHouseholdId!.isNotEmpty) {
      add(LoadMembersEvent(_activeHouseholdId!));
    }
    add(LoadHouseholdsEvent());
  }

  @override
  Future<void> close() {
    _connectivitySub?.cancel();
    if (_membersChannel != null) {
      try {
        Supabase.instance.client.removeChannel(_membersChannel!);
      } catch (_) {}
    }
    return super.close();
  }
}
