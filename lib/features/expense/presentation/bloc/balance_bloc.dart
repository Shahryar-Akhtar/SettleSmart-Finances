import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import '../../domain/entities/balance.dart';
import '../../domain/usecases/get_balances.dart';
import 'package:equatable/equatable.dart';

sealed class BalanceEvent extends Equatable {
  const BalanceEvent();
  @override
  List<Object> get props => [];
}

class ClearBalancesEvent extends BalanceEvent {
  const ClearBalancesEvent();
}

class LoadBalancesEvent extends BalanceEvent {
  final String householdId;
  const LoadBalancesEvent(this.householdId);
  @override
  List<Object> get props => [householdId];
}

sealed class BalanceState extends Equatable {
  const BalanceState();
  @override
  List<Object?> get props => [];
}

class BalanceInitial extends BalanceState {}
class BalanceLoading extends BalanceState {}
class BalanceLoaded extends BalanceState {
  final List<Balance> balances;
  final String? householdId;
  const BalanceLoaded(this.balances, [this.householdId]);
  @override
  List<Object?> get props => [balances, householdId];
}
class BalanceError extends BalanceState {
  final String message;
  const BalanceError(this.message);
  @override
  List<Object> get props => [message];
}

@injectable
class BalanceBloc extends Bloc<BalanceEvent, BalanceState> {
  final GetBalances _getBalances;

  BalanceBloc(this._getBalances) : super(BalanceInitial()) {
    on<ClearBalancesEvent>((event, emit) {
      emit(BalanceInitial());
    });

    on<LoadBalancesEvent>((event, emit) async {
      // 1. Immediately emit cached balances if available (instant 0ms UI update)
      try {
        final cached = await _getBalances.getCachedBalances(event.householdId);
        if (cached != null) {
          emit(BalanceLoaded(cached, event.householdId));
        } else {
          emit(BalanceLoaded(const [], event.householdId));
        }
      } catch (_) {
        emit(BalanceLoaded(const [], event.householdId));
      }

      // 2. Fetch fresh balances from network/usecase
      final result = await _getBalances(event.householdId);
      result.fold(
        (failure) {
          if (state is! BalanceLoaded) {
            emit(BalanceError(failure.message));
          }
        },
        (balances) => emit(BalanceLoaded(balances, event.householdId)),
      );
    });
  }
}
