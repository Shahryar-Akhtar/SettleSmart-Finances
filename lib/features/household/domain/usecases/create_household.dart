import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/household.dart';
import '../repositories/household_repository.dart';

class CreateHouseholdParams extends Equatable {
  final String name;
  final String currency;

  const CreateHouseholdParams({required this.name, required this.currency});

  @override
  List<Object?> get props => [name, currency];
}

@injectable
class CreateHousehold implements UseCase<Household, CreateHouseholdParams> {
  final HouseholdRepository repository;

  const CreateHousehold(this.repository);

  @override
  Future<Either<Failure, Household>> call(CreateHouseholdParams params) async {
    if (params.name.trim().isEmpty) {
      return Left(ValidationFailure(message: 'Space name cannot be empty'));
    }
    return await repository.createHousehold(params.name, params.currency);
  }
}

