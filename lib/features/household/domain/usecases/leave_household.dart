import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:injectable/injectable.dart';
import '../repositories/household_repository.dart';

class LeaveHouseholdParams extends Equatable {
  final String householdId;
  final bool keepExpenses;
  final String? newAdminId;

  const LeaveHouseholdParams({
    required this.householdId,
    this.keepExpenses = false,
    this.newAdminId,
  });

  @override
  List<Object?> get props => [householdId, keepExpenses, newAdminId];
}

@injectable
class LeaveHousehold implements UseCase<void, LeaveHouseholdParams> {
  final HouseholdRepository repository;

  LeaveHousehold(this.repository);

  @override
  Future<Either<Failure, void>> call(LeaveHouseholdParams params) async {
    return await repository.leaveHousehold(
      params.householdId,
      keepExpenses: params.keepExpenses,
      newAdminId: params.newAdminId,
    );
  }
}
