import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import '../entities/household.dart';
import '../entities/household_member.dart';

abstract class HouseholdRepository {
  Future<Either<Failure, Household>> createHousehold(String name, String currency);
  Future<Either<Failure, Household>> joinHousehold(String inviteCode);
  Future<Either<Failure, void>> addFriendToHousehold(String friendId, String householdId);
  Future<Either<Failure, void>> leaveHousehold(String householdId, {bool keepExpenses = false, String? newAdminId});
  Future<Either<Failure, void>> deleteHousehold(String householdId);
  Future<Either<Failure, List<HouseholdMember>>> getHouseholdMembers(String householdId);
  Future<Either<Failure, void>> setActiveHousehold(String householdId);
  Stream<Either<Failure, Household>> watchHousehold(String householdId);
  Future<Either<Failure, List<Household>>> getUserHouseholds();
}


