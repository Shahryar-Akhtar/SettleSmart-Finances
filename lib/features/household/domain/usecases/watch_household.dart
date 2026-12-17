import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:injectable/injectable.dart';
import '../entities/household.dart';
import '../repositories/household_repository.dart';

@injectable
class WatchHousehold {
  final HouseholdRepository repository;

  WatchHousehold(this.repository);

  Stream<Either<Failure, Household>> call(String params) {
    return repository.watchHousehold(params);
  }
}
