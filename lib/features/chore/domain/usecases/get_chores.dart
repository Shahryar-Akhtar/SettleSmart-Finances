import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import '../entities/chore.dart';
import '../repositories/chore_repository.dart';

@injectable
class GetChores implements UseCase<List<Chore>, String> {
  final ChoreRepository repository;

  GetChores(this.repository);

  @override
  Future<Either<Failure, List<Chore>>> call(String householdId) async {
    return await repository.getChores(householdId);
  }
}
