import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import '../repositories/chore_repository.dart';

class ToggleChoreParams extends Equatable {
  final String householdId;
  final String choreId;
  final bool completed;

  const ToggleChoreParams({
    required this.householdId,
    required this.choreId,
    required this.completed,
  });

  @override
  List<Object?> get props => [householdId, choreId, completed];
}

@injectable
class ToggleChore implements UseCase<void, ToggleChoreParams> {
  final ChoreRepository repository;

  ToggleChore(this.repository);

  @override
  Future<Either<Failure, void>> call(ToggleChoreParams params) async {
    return await repository.toggleChore(
      params.householdId,
      params.choreId,
      params.completed,
    );
  }
}
