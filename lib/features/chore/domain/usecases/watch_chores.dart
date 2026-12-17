import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import '../entities/chore.dart';
import '../repositories/chore_repository.dart';

@injectable
class WatchChores implements StreamUseCase<List<Chore>, String> {
  final ChoreRepository repository;

  WatchChores(this.repository);

  @override
  Stream<Either<Failure, List<Chore>>> call(String householdId) {
    return repository.watchChores(householdId);
  }
}
