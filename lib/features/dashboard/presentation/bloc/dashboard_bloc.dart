import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/usecases/get_dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/usecases/watch_dashboard_summary.dart';

sealed class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object> get props => [];
}

class ClearDashboard extends DashboardEvent {
  const ClearDashboard();
}

class LoadDashboard extends DashboardEvent {
  final String householdId;
  const LoadDashboard(this.householdId);

  @override
  List<Object> get props => [householdId];
}

class WatchDashboard extends DashboardEvent {
  final String householdId;
  const WatchDashboard(this.householdId);

  @override
  List<Object> get props => [householdId];
}

class DashboardUpdated extends DashboardEvent {
  final DashboardSummary summary;
  const DashboardUpdated(this.summary);

  @override
  List<Object> get props => [summary];
}

class RefreshDashboard extends DashboardEvent {
  final String householdId;
  const RefreshDashboard(this.householdId);

  @override
  List<Object> get props => [householdId];
}

class DashboardErrorEvent extends DashboardEvent {
  final String message;
  const DashboardErrorEvent(this.message);

  @override
  List<Object> get props => [message];
}

sealed class DashboardState extends Equatable {
  const DashboardState();

  @override
  List<Object> get props => [];
}

class DashboardInitial extends DashboardState {}

class DashboardLoading extends DashboardState {}

class DashboardLoaded extends DashboardState {
  final DashboardSummary summary;
  const DashboardLoaded(this.summary);

  @override
  List<Object> get props => [summary];
}

class DashboardError extends DashboardState {
  final String message;
  const DashboardError(this.message);

  @override
  List<Object> get props => [message];
}

@injectable
class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final GetDashboardSummary _getDashboardSummary;
  final WatchDashboardSummary _watchDashboardSummary;
  StreamSubscription<Either<Failure, DashboardSummary>>? _dashboardSubscription;

  DashboardBloc(this._getDashboardSummary, this._watchDashboardSummary) : super(DashboardInitial()) {
    on<LoadDashboard>(_onLoadDashboard);
    on<WatchDashboard>(_onWatchDashboard);
    on<ClearDashboard>((event, emit) => emit(DashboardInitial()));
    on<DashboardUpdated>(_onDashboardUpdated);
    on<RefreshDashboard>(_onRefreshDashboard);
    on<DashboardErrorEvent>(_onDashboardErrorEvent);
  }

  Future<void> _onLoadDashboard(LoadDashboard event, Emitter<DashboardState> emit) async {
    emit(DashboardLoading());
    final result = await _getDashboardSummary(event.householdId);
    result.fold(
      (failure) => emit(DashboardError(failure.message)),
      (summary) => emit(DashboardLoaded(summary)),
    );
  }

  void _onWatchDashboard(WatchDashboard event, Emitter<DashboardState> emit) {
    emit(DashboardLoading());
    _dashboardSubscription?.cancel();
    _dashboardSubscription = _watchDashboardSummary(event.householdId).listen((result) {
      result.fold(
        (failure) => add(DashboardErrorEvent(failure.message)),
        (summary) => add(DashboardUpdated(summary)),
      );
    });
  }

  void _onDashboardUpdated(DashboardUpdated event, Emitter<DashboardState> emit) {
    emit(DashboardLoaded(event.summary));
  }

  Future<void> _onRefreshDashboard(RefreshDashboard event, Emitter<DashboardState> emit) async {
    final result = await _getDashboardSummary(event.householdId);
    result.fold(
      (failure) => emit(DashboardError(failure.message)),
      (summary) => emit(DashboardLoaded(summary)),
    );
  }

  void _onDashboardErrorEvent(DashboardErrorEvent event, Emitter<DashboardState> emit) {
    emit(DashboardError(event.message));
  }

  @override
  Future<void> close() {
    _dashboardSubscription?.cancel();
    return super.close();
  }
}
