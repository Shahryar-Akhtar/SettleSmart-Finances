import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/services/chore_reminder_service.dart';
import '../../domain/entities/chore.dart';
import '../../domain/usecases/create_chore.dart';
import '../../domain/usecases/update_chore.dart';

// --- Events ---
sealed class ChoreFormEvent extends Equatable {
  const ChoreFormEvent();
  @override
  List<Object?> get props => [];
}

class SubmitChore extends ChoreFormEvent {
  final Chore chore;
  const SubmitChore(this.chore);
  @override
  List<Object?> get props => [chore];
}

class UpdateChoreSubmitted extends ChoreFormEvent {
  final Chore chore;
  const UpdateChoreSubmitted(this.chore);
  @override
  List<Object?> get props => [chore];
}

// --- States ---
sealed class ChoreFormState extends Equatable {
  const ChoreFormState();
  @override
  List<Object?> get props => [];
}

class ChoreFormInitial extends ChoreFormState {}

class ChoreFormSubmitting extends ChoreFormState {}

class ChoreFormSuccess extends ChoreFormState {
  final String message;
  const ChoreFormSuccess(this.message);
  @override
  List<Object?> get props => [message];
}

class ChoreFormError extends ChoreFormState {
  final String message;
  const ChoreFormError(this.message);
  @override
  List<Object?> get props => [message];
}

// --- Bloc ---
@injectable
class ChoreFormBloc extends Bloc<ChoreFormEvent, ChoreFormState> {
  final CreateChore _createChore;
  final UpdateChore _updateChore;

  ChoreFormBloc(this._createChore, this._updateChore)
      : super(ChoreFormInitial()) {
    on<SubmitChore>(_onSubmitChore);
    on<UpdateChoreSubmitted>(_onUpdateChoreSubmitted);
  }

  void _scheduleReminder(Chore chore) {
    if (chore.reminderTime != null) {
      ChoreReminderService.scheduleChoreReminder(
        choreId: chore.id,
        choreTitle: chore.title,
        dueDate: chore.dueDate,
        reminderTime: chore.reminderTime!,
        assignedTo: chore.assignedTo,
        assignedToName: chore.assignedToName,
        rotationList: chore.rotationList,
      );
    } else {
      ChoreReminderService.cancelChoreReminder(chore.id);
    }
  }

  Future<void> _onSubmitChore(
      SubmitChore event, Emitter<ChoreFormState> emit) async {
    emit(ChoreFormSubmitting());
    final result = await _createChore(event.chore);
    result.fold(
      (failure) => emit(ChoreFormError(failure.message)),
      (_) {
        _scheduleReminder(event.chore);
        emit(const ChoreFormSuccess('Chore created successfully'));
      },
    );
  }

  Future<void> _onUpdateChoreSubmitted(
      UpdateChoreSubmitted event, Emitter<ChoreFormState> emit) async {
    emit(ChoreFormSubmitting());
    final result = await _updateChore(event.chore);
    result.fold(
      (failure) => emit(ChoreFormError(failure.message)),
      (_) {
        _scheduleReminder(event.chore);
        emit(const ChoreFormSuccess('Chore updated successfully'));
      },
    );
  }
}
