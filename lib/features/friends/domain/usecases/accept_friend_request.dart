import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/friends/domain/repositories/friends_repository.dart';

class AcceptFriendRequestParams {
  final String currentUserId;
  final String friendId;

  AcceptFriendRequestParams({required this.currentUserId, required this.friendId});
}

@injectable
class AcceptFriendRequest implements UseCase<void, AcceptFriendRequestParams> {
  final FriendsRepository repository;

  AcceptFriendRequest(this.repository);

  @override
  Future<Either<Failure, void>> call(AcceptFriendRequestParams params) {
    return repository.acceptFriendRequest(params.currentUserId, params.friendId);
  }
}
