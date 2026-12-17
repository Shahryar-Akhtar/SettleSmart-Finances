import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/friends/data/datasources/friends_remote_data_source.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/friends/domain/repositories/friends_repository.dart';
import 'package:homehq/core/error/exceptions.dart';

@LazySingleton(as: FriendsRepository)
class FriendsRepositoryImpl implements FriendsRepository {
  final FriendsRemoteDataSource remoteDataSource;

  FriendsRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, void>> sendFriendRequestByUid(String currentUserId, String targetUid) async {
    try {
      await remoteDataSource.sendFriendRequestByUid(currentUserId, targetUid);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> sendFriendRequest(String currentUserId, String targetIdentifier) async {
    try {
      await remoteDataSource.sendFriendRequest(currentUserId, targetIdentifier);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> acceptFriendRequest(String currentUserId, String friendId) async {
    try {
      await remoteDataSource.acceptFriendRequest(currentUserId, friendId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> removeFriend(String currentUserId, String friendId) async {
    try {
      await remoteDataSource.removeFriend(currentUserId, friendId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<Either<Failure, List<Friend>>> watchFriends(String userId) {
    return remoteDataSource.watchFriends(userId).map((models) {
      return Right<Failure, List<Friend>>(models);
    }).handleError((Object e) {
      return Left<Failure, List<Friend>>(ServerFailure(message: e.toString()));
    });
  }
}








