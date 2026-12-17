import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import '../entities/chore.dart';
import '../repositories/chore_repository.dart';

@injectable
class UpdateChore implements UseCase<void, Chore> {
  final ChoreRepository repository;

  UpdateChore(this.repository);

  @override
  Future<Either<Failure, void>> call(Chore params) async {
    if (params.title.trim().isEmpty) {
      return Left(ValidationFailure(message: 'Title cannot be empty'));
    }
    return await repository.updateChore(params);
  }
}
