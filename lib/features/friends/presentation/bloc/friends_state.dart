import 'package:equatable/equatable.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';

abstract class FriendsState extends Equatable {
  const FriendsState();
  
  @override
  List<Object> get props => [];
}

class FriendsInitial extends FriendsState {}

class FriendsLoading extends FriendsState {}

class FriendsLoaded extends FriendsState {
  final List<Friend> friends;

  const FriendsLoaded(this.friends);

  @override
  List<Object> get props => [friends];
  
  List<Friend> get pendingReceived => friends.where((f) => f.status == 'pending_received').toList();
  List<Friend> get pendingSent => friends.where((f) => f.status == 'pending_sent').toList();
  List<Friend> get accepted => friends.where((f) => f.status == 'accepted').toList();
}

class FriendsError extends FriendsState {
  final String message;

  const FriendsError(this.message);

  @override
  List<Object> get props => [message];
}

class FriendActionLoading extends FriendsState {}

class FriendActionSuccess extends FriendsState {
  final String message;

  const FriendActionSuccess(this.message);

  @override
  List<Object> get props => [message];
}

class FriendActionFailure extends FriendsState {
  final String message;

  const FriendActionFailure(this.message);

  @override
  List<Object> get props => [message];
}
