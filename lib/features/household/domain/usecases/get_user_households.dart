import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:injectable/injectable.dart';
import '../entities/household.dart';
import '../repositories/household_repository.dart';

@injectable
class GetUserHouseholds implements UseCase<List<Household>, NoParams> {
  final HouseholdRepository repository;

  GetUserHouseholds(this.repository);

  @override
  Future<Either<Failure, List<Household>>> call(NoParams params) async {
    return await repository.getUserHouseholds();
  }
}
