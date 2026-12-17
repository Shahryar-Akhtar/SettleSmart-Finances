import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/friends/domain/repositories/friends_repository.dart';

class RemoveFriendParams {
  final String currentUserId;
  final String friendId;

  RemoveFriendParams({required this.currentUserId, required this.friendId});
}

@injectable
class RemoveFriend implements UseCase<void, RemoveFriendParams> {
  final FriendsRepository repository;

  RemoveFriend(this.repository);

  @override
  Future<Either<Failure, void>> call(RemoveFriendParams params) {
    return repository.removeFriend(params.currentUserId, params.friendId);
  }
}
