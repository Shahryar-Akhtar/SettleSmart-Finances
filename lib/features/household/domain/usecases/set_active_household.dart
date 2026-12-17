import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:injectable/injectable.dart';
import '../repositories/household_repository.dart';

@injectable
class SetActiveHousehold implements UseCase<void, String> {
  final HouseholdRepository repository;

  SetActiveHousehold(this.repository);

  @override
  Future<Either<Failure, void>> call(String params) async {
    return await repository.setActiveHousehold(params);
  }
}
