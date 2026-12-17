import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/friends/domain/repositories/friends_repository.dart';

@injectable
class WatchFriends {
  final FriendsRepository repository;

  WatchFriends(this.repository);

  Stream<Either<Failure, List<Friend>>> call(String userId) {
    return repository.watchFriends(userId);
  }
}
