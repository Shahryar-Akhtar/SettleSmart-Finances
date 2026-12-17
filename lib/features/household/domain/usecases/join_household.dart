import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:injectable/injectable.dart';
import '../entities/household.dart';
import '../repositories/household_repository.dart';

@injectable
class JoinHousehold implements UseCase<Household, String> {
  final HouseholdRepository repository;

  JoinHousehold(this.repository);

  @override
  Future<Either<Failure, Household>> call(String params) async {
    if (params.trim().isEmpty) {
      return Left(ValidationFailure(message: 'Invite code cannot be empty'));
    }
    return await repository.joinHousehold(params.trim());
  }
}
