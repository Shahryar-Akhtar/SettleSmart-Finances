import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import '../entities/chore.dart';

abstract class ChoreRepository {
  Future<Either<Failure, void>> createChore(Chore chore);
  Future<Either<Failure, void>> updateChore(Chore chore);
  Future<Either<Failure, void>> deleteChore(String householdId, String choreId);
  Future<Either<Failure, List<Chore>>> getChores(String householdId);
  Stream<Either<Failure, List<Chore>>> watchChores(String householdId);
  Future<Either<Failure, void>> toggleChore(String householdId, String choreId, bool completed);
}
