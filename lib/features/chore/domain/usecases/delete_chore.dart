import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import '../repositories/chore_repository.dart';

class DeleteChoreParams extends Equatable {
  final String householdId;
  final String choreId;

  const DeleteChoreParams({required this.householdId, required this.choreId});

  @override
  List<Object?> get props => [householdId, choreId];
}

@injectable
class DeleteChore implements UseCase<void, DeleteChoreParams> {
  final ChoreRepository repository;

  DeleteChore(this.repository);

  @override
  Future<Either<Failure, void>> call(DeleteChoreParams params) async {
    return await repository.deleteChore(params.householdId, params.choreId);
  }
}
