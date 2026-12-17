import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/friends/domain/repositories/friends_repository.dart';

class SendFriendRequestParams {
  final String currentUserId;
  final String targetIdentifier;

  SendFriendRequestParams({required this.currentUserId, required this.targetIdentifier});
}

@injectable
class SendFriendRequest implements UseCase<void, SendFriendRequestParams> {
  final FriendsRepository repository;

  SendFriendRequest(this.repository);

  @override
  Future<Either<Failure, void>> call(SendFriendRequestParams params) {
    return repository.sendFriendRequest(params.currentUserId, params.targetIdentifier);
  }
}

