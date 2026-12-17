import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

@injectable
class UpdateProfile implements UseCase<AppUser, UpdateProfileParams> {
  final AuthRepository repository;

  UpdateProfile(this.repository);

  @override
  Future<Either<Failure, AppUser>> call(UpdateProfileParams params) async {
    return await repository.updateProfile(
      displayName: params.displayName,
      username: params.username,
      photoFile: params.photoFile,
    );
  }
}

class UpdateProfileParams extends Equatable {
  final String? displayName;
  final String? username;
  final dynamic photoFile;

  const UpdateProfileParams({
    this.displayName,
    this.username,
    this.photoFile,
  });

  @override
  List<Object?> get props => [displayName, username, photoFile];
}
