import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/household/domain/repositories/household_repository.dart';

@injectable
class AddFriendToHousehold implements UseCase<void, AddFriendToHouseholdParams> {
  final HouseholdRepository repository;

  AddFriendToHousehold(this.repository);

  @override
  Future<Either<Failure, void>> call(AddFriendToHouseholdParams params) async {
    return await repository.addFriendToHousehold(params.friendId, params.householdId);
  }
}

class AddFriendToHouseholdParams extends Equatable {
  final String friendId;
  final String householdId;

  const AddFriendToHouseholdParams({
    required this.friendId,
    required this.householdId,
  });

  @override
  List<Object> get props => [friendId, householdId];
}
