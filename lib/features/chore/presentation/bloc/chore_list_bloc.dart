import 'package:homehq/core/services/chore_reminder_service.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/services/offline_sync_service.dart';
import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import '../../domain/entities/chore.dart';
import '../../domain/usecases/get_chores.dart';
import '../../domain/usecases/watch_chores.dart';
import '../../domain/usecases/delete_chore.dart';
import '../../domain/usecases/toggle_chore.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import '../../data/models/chore_model.dart';

// --- Events ---
sealed class ChoreListEvent extends Equatable {
  const ChoreListEvent();

  @override
  List<Object?> get props => [];
}

class ClearChoresEvent extends ChoreListEvent {
  const ClearChoresEvent();
}

class LoadChores extends ChoreListEvent {
  final String householdId;
  const LoadChores(this.householdId);
  @override
  List<Object?> get props => [householdId];
}

class WatchChoresEvent extends ChoreListEvent {
  final String householdId;
  const WatchChoresEvent(this.householdId);
  @override
  List<Object?> get props => [householdId];
}

class FilterChoresByDateEvent extends ChoreListEvent {
  final DateTime? date;
  const FilterChoresByDateEvent(this.date);
  @override
  List<Object?> get props => [date];
}

class FilterChoresEvent extends ChoreListEvent {
  final bool showCompleted;
  const FilterChoresEvent(this.showCompleted);
  @override
  List<Object?> get props => [showCompleted];
}

class DeleteChoreEvent extends ChoreListEvent {
  final String householdId;
  final String choreId;
  const DeleteChoreEvent(this.householdId, this.choreId);
  @override
  List<Object?> get props => [householdId, choreId];
}

class ToggleChoreEvent extends ChoreListEvent {
  final String householdId;
  final String choreId;
  final bool completed;
  const ToggleChoreEvent(this.householdId, this.choreId, this.completed);
  @override
  List<Object?> get props => [householdId, choreId, completed];
}

class ChoresErrorEvent extends ChoreListEvent {
  final String message;
  const ChoresErrorEvent(this.message);
  @override
  List<Object?> get props => [message];
}

class ChoresUpdated extends ChoreListEvent {
  final List<Chore> chores;
  const ChoresUpdated(this.chores);
  @override
  List<Object?> get props => [chores];
}

class InternalChoreSpaceMovedEvent extends ChoreListEvent {
  final String oldHouseholdId;
  final String newHouseholdId;
  final String choreId;
  const InternalChoreSpaceMovedEvent({
    required this.oldHouseholdId,
    required this.newHouseholdId,
    required this.choreId,
  });
  @override
  List<Object?> get props => [oldHouseholdId, newHouseholdId, choreId];
}

// --- States ---
sealed class ChoreListState extends Equatable {
  const ChoreListState();

  @override
  List<Object?> get props => [];
}

class ChoreListInitial extends ChoreListState {}

class ChoreListLoading extends ChoreListState {}

class ChoreListLoaded extends ChoreListState {
  final List<Chore> chores;
  final List<Chore> filteredChores;
  final bool showCompleted;
  final DateTime? selectedDate;

  const ChoreListLoaded({
    required this.chores,
    required this.filteredChores,
    this.showCompleted = false,
    this.selectedDate,
  });

  ChoreListLoaded copyWith({
    List<Chore>? chores,
    List<Chore>? filteredChores,
    bool? showCompleted,
    DateTime? selectedDate,
    bool clearDate = false,
  }) {
    return ChoreListLoaded(
      chores: chores ?? this.chores,
      filteredChores: filteredChores ?? this.filteredChores,
      showCompleted: showCompleted ?? this.showCompleted,
      selectedDate: clearDate ? null : (selectedDate ?? this.selectedDate),
    );
  }

  @override
  List<Object?> get props => [chores, filteredChores, showCompleted, selectedDate];
}

class ChoreListError extends ChoreListState {
  final String message;
  const ChoreListError(this.message);
  @override
  List<Object?> get props => [message];
}

// --- Bloc ---
@injectable
class ChoreListBloc extends Bloc<ChoreListEvent, ChoreListState> {
  static final Map<String, List<Chore>> _householdChoresCache = {};
  String _currentWatchId = "";
  StreamSubscription<Either<Failure, List<Chore>>>? _choresSubscription;
  StreamSubscription<ConnectivityRestoredEvent>? _connectivitySub;
  StreamSubscription<ChoreSpaceMovedEvent>? _choreSpaceMovedSub;
  final GetChores _getChores;
  final WatchChores _watchChores;
  final DeleteChore _deleteChore;
  final ToggleChore _toggleChore;

  static List<Chore> _applyFilters(List<Chore> allChores, bool showCompleted, DateTime? date) {
    var filtered = showCompleted
        ? allChores.where((c) => c.isCompleted).toList()
        : allChores.where((c) => !c.isCompleted).toList();
    if (date != null) {
      filtered = filtered.where((c) =>
          c.dueDate.year == date.year &&
          c.dueDate.month == date.month &&
          c.dueDate.day == date.day).toList();
    }
    return filtered;
  }

  static void handleChoreSpaceMoved(String oldHouseholdId, String newHouseholdId, Chore chore) {
    final choreModel = chore is ChoreModel ? chore : ChoreModel.fromEntity(chore);

    if (oldHouseholdId.isNotEmpty && _householdChoresCache.containsKey(oldHouseholdId)) {
      _householdChoresCache[oldHouseholdId] = <Chore>[
        ..._householdChoresCache[oldHouseholdId]!.where((c) => c.id != chore.id)
      ];
    }
    try {
      final box = Hive.box('settings_box');
      final rawOld = box.get('cached_chores_$oldHouseholdId');
      if (rawOld is List) {
        final updatedOld = rawOld.where((item) {
          if (item is Map) {
            return item['id'] != chore.id;
          }
          return true;
        }).toList();
        box.put('cached_chores_$oldHouseholdId', updatedOld);
      }
    } catch (_) {}

    if (newHouseholdId.isNotEmpty) {
      final existing = _householdChoresCache[newHouseholdId] ?? const <Chore>[];
      final updated = <Chore>[
        choreModel,
        ...existing.where((c) => c.id != chore.id),
      ];
      _householdChoresCache[newHouseholdId] = updated;
      try {
        final box = Hive.box('settings_box');
        final rawNew = box.get('cached_chores_$newHouseholdId');
        final listNew = (rawNew is List) ? List.from(rawNew) : [];
        listNew.removeWhere((item) => item is Map && item['id'] == chore.id);
        listNew.insert(0, choreModel.toJson());
        box.put('cached_chores_$newHouseholdId', listNew);
      } catch (_) {}
    }

    AppEventBus.emit(ChoreSpaceMovedEvent(
      oldHouseholdId: oldHouseholdId,
      newHouseholdId: newHouseholdId,
      choreId: chore.id,
    ));
  }

  ChoreListBloc(
    this._getChores,
    this._watchChores,
    this._deleteChore,
    this._toggleChore,
  ) : super(ChoreListInitial()) {
    on<LoadChores>(_onLoadChores);
    on<WatchChoresEvent>(_onWatchChores);
    on<ClearChoresEvent>((event, emit) => emit(ChoreListInitial()));
    on<ChoresErrorEvent>(_onChoresError);
    on<ChoresUpdated>(_onChoresUpdated);
    on<InternalChoreSpaceMovedEvent>(_onInternalChoreSpaceMoved);
    on<DeleteChoreEvent>(_onDeleteChore);
    on<ToggleChoreEvent>(_onToggleChore);
    on<FilterChoresEvent>(_onFilterChores);
    on<FilterChoresByDateEvent>(_onFilterChoresByDate);

    _connectivitySub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      if (_currentWatchId.isNotEmpty) {
        add(WatchChoresEvent(_currentWatchId));
      }
    });

    _choreSpaceMovedSub = AppEventBus.on<ChoreSpaceMovedEvent>().listen((event) {
      add(InternalChoreSpaceMovedEvent(
        oldHouseholdId: event.oldHouseholdId,
        newHouseholdId: event.newHouseholdId,
        choreId: event.choreId,
      ));
    });
  }

  Future<void> _onLoadChores(
      LoadChores event, Emitter<ChoreListState> emit) async {
    emit(ChoreListLoading());

    final result = await _getChores(event.householdId);
    result.fold(
      (failure) => emit(ChoreListError(failure.message)),
      (chores) => emit(ChoreListLoaded(
        chores: chores,
        filteredChores: chores,
        showCompleted: true,
      )),
    );
  }

  void _onWatchChores(
      WatchChoresEvent event, Emitter<ChoreListState> emit) {
    _currentWatchId = event.householdId;
    final showCompleted = state is ChoreListLoaded
        ? (state as ChoreListLoaded).showCompleted
        : false;
    final selectedDate = state is ChoreListLoaded
        ? (state as ChoreListLoaded).selectedDate
        : null;

    if (event.householdId.isEmpty) {
      emit(ChoreListLoaded(chores: const [], filteredChores: const [], showCompleted: showCompleted, selectedDate: selectedDate));
      return;
    }

    if (_householdChoresCache.containsKey(event.householdId)) {
      final cached = _householdChoresCache[event.householdId]!;
      emit(ChoreListLoaded(
        chores: cached,
        filteredChores: _applyFilters(cached, showCompleted, selectedDate),
        showCompleted: showCompleted,
        selectedDate: selectedDate,
      ));
    } else {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_${event.householdId}');
        if (raw is List && raw.isNotEmpty) {
          final List<Chore> list = raw
              .map<Chore>((item) => ChoreModel.fromJson(Map<dynamic, dynamic>.from(item as Map)))
              .toList();
          _householdChoresCache[event.householdId] = list;
          emit(ChoreListLoaded(
            chores: list,
            filteredChores: _applyFilters(list, showCompleted, selectedDate),
            showCompleted: showCompleted,
            selectedDate: selectedDate,
          ));
        } else {
          if (!NetworkInfoService.lastKnownOnline) {
            emit(ChoreListLoaded(chores: const [], filteredChores: const [], showCompleted: showCompleted, selectedDate: selectedDate));
          } else {
            emit(ChoreListLoading());
          }
        }
      } catch (_) {
        if (!NetworkInfoService.lastKnownOnline) {
          emit(ChoreListLoaded(chores: const [], filteredChores: const [], showCompleted: showCompleted, selectedDate: selectedDate));
        } else {
          emit(ChoreListLoading());
        }
      }
    }
    _choresSubscription?.cancel();
    _choresSubscription = _watchChores(event.householdId).listen(
      (result) {
        result.fold(
          (failure) => add(ChoresErrorEvent(failure.message)),
          (chores) => add(ChoresUpdated(chores)),
        );
      },
      onError: (Object error) => add(ChoresErrorEvent(error.toString())),
    );
  }

  void _onChoresError(ChoresErrorEvent event, Emitter<ChoreListState> emit) {
    emit(ChoreListError(event.message));
  }

  void _onChoresUpdated(
        ChoresUpdated event, Emitter<ChoreListState> emit) {
      if (_currentWatchId.isNotEmpty) {
        _householdChoresCache[_currentWatchId] = <Chore>[...event.chores];
      }
    final chores = event.chores;
    final showCompleted = state is ChoreListLoaded 
        ? (state as ChoreListLoaded).showCompleted 
        : false;
    final selectedDate = state is ChoreListLoaded 
        ? (state as ChoreListLoaded).selectedDate 
        : null;
    
    final filtered = _applyFilters(chores, showCompleted, selectedDate);

    emit(ChoreListLoaded(
      chores: chores,
      filteredChores: filtered,
      showCompleted: showCompleted,
      selectedDate: selectedDate,
    ));
  }

  void _onInternalChoreSpaceMoved(
      InternalChoreSpaceMovedEvent event, Emitter<ChoreListState> emit) {
    if (state is ChoreListLoaded) {
      final currentState = state as ChoreListLoaded;
      if (_currentWatchId == event.oldHouseholdId) {
        final updatedChores = <Chore>[
          ...currentState.chores.where((c) => c.id != event.choreId)
        ];
        final filtered = _applyFilters(
          updatedChores,
          currentState.showCompleted,
          currentState.selectedDate,
        );
        emit(currentState.copyWith(
          chores: updatedChores,
          filteredChores: filtered,
        ));
      } else if (_currentWatchId == event.newHouseholdId) {
        final cached = _householdChoresCache[event.newHouseholdId] ?? currentState.chores;
        final filtered = _applyFilters(
          cached,
          currentState.showCompleted,
          currentState.selectedDate,
        );
        emit(currentState.copyWith(
          chores: cached,
          filteredChores: filtered,
        ));
      }
    }
  }

  Future<void> _onDeleteChore(
      DeleteChoreEvent event, Emitter<ChoreListState> emit) async {
    await _deleteChore(DeleteChoreParams(
      householdId: event.householdId,
      choreId: event.choreId,
    ));
    await ChoreReminderService.cancelChoreReminder(event.choreId);

    if (state is ChoreListLoaded) {
      final currentState = state as ChoreListLoaded;
      final updatedChores = currentState.chores.where((c) => c.id != event.choreId).toList();
      final filtered = _applyFilters(updatedChores, currentState.showCompleted, currentState.selectedDate);

      emit(currentState.copyWith(
        chores: updatedChores,
        filteredChores: filtered,
      ));
    }
  }

  Future<void> _onToggleChore(
      ToggleChoreEvent event, Emitter<ChoreListState> emit) async {
    if (state is ChoreListLoaded) {
      final currentState = state as ChoreListLoaded;
      final updatedChores = currentState.chores.map((c) => c.id == event.choreId
          ? c.copyWith(
              isCompleted: event.completed,
              lastCompletedAt: event.completed ? DateTime.now() : null,
            )
          : c).toList();
      final filtered = _applyFilters(updatedChores, currentState.showCompleted, currentState.selectedDate);
      emit(currentState.copyWith(chores: updatedChores, filteredChores: filtered));
      _householdChoresCache[event.householdId] = updatedChores;

      try {
        final box = Hive.box('settings_box');
        final jsonList = updatedChores.map((c) => ChoreModel.fromEntity(c).toJson()).toList();
        await box.put('cached_chores_${event.householdId}', jsonList);

        final rawQueue = box.get(OfflineExpenseSyncService.offlineChoreTogglesKey);
        final List<dynamic> queue = rawQueue is List ? List<dynamic>.from(rawQueue) : <dynamic>[];
        queue.removeWhere((item) => item is Map && item['chore_id'] == event.choreId);
        queue.add({
          'household_id': event.householdId,
          'chore_id': event.choreId,
          'completed': event.completed,
          'updated_at': DateTime.now().toIso8601String(),
        });
        await box.put(OfflineExpenseSyncService.offlineChoreTogglesKey, queue);
      } catch (_) {}
    }

    if (NetworkInfoService.lastKnownOnline) {
      await _toggleChore(ToggleChoreParams(
        householdId: event.householdId,
        choreId: event.choreId,
        completed: event.completed,
      ));
    }
  }

  void _onFilterChores(
      FilterChoresEvent event, Emitter<ChoreListState> emit) {
    if (state is ChoreListLoaded) {
      final currentState = state as ChoreListLoaded;
      final filtered = _applyFilters(currentState.chores, event.showCompleted, currentState.selectedDate);

      emit(currentState.copyWith(
        showCompleted: event.showCompleted,
        filteredChores: filtered,
      ));
    }
  }

  void _onFilterChoresByDate(
      FilterChoresByDateEvent event, Emitter<ChoreListState> emit) {
    if (state is ChoreListLoaded) {
      final currentState = state as ChoreListLoaded;
      final filtered = _applyFilters(currentState.chores, currentState.showCompleted, event.date);

      emit(currentState.copyWith(
        selectedDate: event.date,
        clearDate: event.date == null,
        filteredChores: filtered,
      ));
    }
  }

  @override
  Future<void> close() {
    _choresSubscription?.cancel();
    _connectivitySub?.cancel();
    _choreSpaceMovedSub?.cancel();
    return super.close();
  }
}




