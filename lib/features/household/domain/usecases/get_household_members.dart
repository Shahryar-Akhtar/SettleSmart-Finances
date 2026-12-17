import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:injectable/injectable.dart';
import '../entities/household_member.dart';
import '../repositories/household_repository.dart';

@injectable
class GetHouseholdMembers implements UseCase<List<HouseholdMember>, String> {
  final HouseholdRepository repository;

  GetHouseholdMembers(this.repository);

  @override
  Future<Either<Failure, List<HouseholdMember>>> call(String params) async {
    return await repository.getHouseholdMembers(params);
  }
}
