import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';

abstract class FriendsRepository {
  Future<Either<Failure, void>> sendFriendRequest(String currentUserId, String targetIdentifier);
  Future<Either<Failure, void>> sendFriendRequestByUid(String currentUserId, String targetUid);
  Future<Either<Failure, void>> acceptFriendRequest(String currentUserId, String friendId);
  Future<Either<Failure, void>> removeFriend(String currentUserId, String friendId);
  Stream<Either<Failure, List<Friend>>> watchFriends(String userId);
}


