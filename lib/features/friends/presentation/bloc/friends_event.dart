import 'package:equatable/equatable.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';

abstract class FriendsEvent extends Equatable {
  const FriendsEvent();

  @override
  List<Object> get props => [];
}

class ClearFriendsEvent extends FriendsEvent {
  const ClearFriendsEvent();
}

class WatchFriendsStarted extends FriendsEvent {
  final String userId;

  const WatchFriendsStarted(this.userId);

  @override
  List<Object> get props => [userId];
}

class FriendsUpdated extends FriendsEvent {
  final List<Friend> friends;

  const FriendsUpdated(this.friends);

  @override
  List<Object> get props => [friends];
}

class FriendsErrorOccurred extends FriendsEvent {
  final String message;

  const FriendsErrorOccurred(this.message);

  @override
  List<Object> get props => [message];
}

class SendFriendRequestByUidEvent extends FriendsEvent {
  final String currentUserId;
  final String targetUid;

  const SendFriendRequestByUidEvent({
    required this.currentUserId,
    required this.targetUid,
  });

  @override
  List<Object> get props => [currentUserId, targetUid];
}

class SendFriendRequestEvent extends FriendsEvent {
  final String currentUserId;
  final String targetIdentifier;

  const SendFriendRequestEvent({required this.currentUserId, required this.targetIdentifier});

  @override
  List<Object> get props => [currentUserId, targetIdentifier];
}

class AcceptFriendRequestEvent extends FriendsEvent {
  final String currentUserId;
  final String friendId;

  const AcceptFriendRequestEvent({required this.currentUserId, required this.friendId});

  @override
  List<Object> get props => [currentUserId, friendId];
}

class RemoveFriendEvent extends FriendsEvent {
  final String currentUserId;
  final String friendId;

  const RemoveFriendEvent({required this.currentUserId, required this.friendId});

  @override
  List<Object> get props => [currentUserId, friendId];
}


