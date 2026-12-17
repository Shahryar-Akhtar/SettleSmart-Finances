import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/friends/domain/repositories/friends_repository.dart';

@injectable
class SendFriendRequestByUid implements UseCase<void, SendFriendRequestByUidParams> {
  final FriendsRepository repository;

  SendFriendRequestByUid(this.repository);

  @override
  Future<Either<Failure, void>> call(SendFriendRequestByUidParams params) async {
    return await repository.sendFriendRequestByUid(
      params.currentUserId,
      params.targetUid,
    );
  }
}

class SendFriendRequestByUidParams extends Equatable {
  final String currentUserId;
  final String targetUid;

  const SendFriendRequestByUidParams({
    required this.currentUserId,
    required this.targetUid,
  });

  @override
  List<Object> get props => [currentUserId, targetUid];
}
