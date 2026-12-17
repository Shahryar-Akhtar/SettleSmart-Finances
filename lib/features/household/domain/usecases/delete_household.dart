import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/household/domain/repositories/household_repository.dart';
import 'package:fpdart/fpdart.dart';

class DeleteHousehold implements UseCase<void, String> {
  final HouseholdRepository repository;

  DeleteHousehold(this.repository);

  @override
  Future<Either<Failure, void>> call(String params) async {
    return await repository.deleteHousehold(params);
  }
}
