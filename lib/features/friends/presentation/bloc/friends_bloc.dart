import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/friends/data/models/friend_model.dart';
import 'package:homehq/features/friends/domain/usecases/accept_friend_request.dart';
import 'package:homehq/features/friends/domain/usecases/remove_friend.dart';
import 'package:homehq/features/friends/domain/usecases/send_friend_request.dart';
import 'package:homehq/features/friends/domain/usecases/watch_friends.dart';
import 'package:homehq/features/friends/domain/usecases/send_friend_request_by_uid.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_event.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart';

@injectable
class FriendsBloc extends Bloc<FriendsEvent, FriendsState> {
  final WatchFriends watchFriends;
  final SendFriendRequest sendFriendRequest;
  final SendFriendRequestByUid sendFriendRequestByUid;
  final AcceptFriendRequest acceptFriendRequest;
  final RemoveFriend removeFriend;

  StreamSubscription<dynamic>? _friendsSubscription;

  FriendsBloc({
    required this.watchFriends,
    required this.sendFriendRequest,
    required this.sendFriendRequestByUid,
    required this.acceptFriendRequest,
    required this.removeFriend,
  }) : super(FriendsInitial()) {
    on<WatchFriendsStarted>(_onWatchFriendsStarted);
    on<ClearFriendsEvent>((event, emit) => emit(FriendsInitial()));
    on<SendFriendRequestByUidEvent>(_onSendFriendRequestByUid);
    on<FriendsUpdated>(_onFriendsUpdated);
    on<FriendsErrorOccurred>(_onFriendsErrorOccurred);
    on<SendFriendRequestEvent>(_onSendFriendRequest);
    on<AcceptFriendRequestEvent>(_onAcceptFriendRequest);
    on<RemoveFriendEvent>(_onRemoveFriend);
  }

  void _onWatchFriendsStarted(WatchFriendsStarted event, Emitter<FriendsState> emit) {
    // 1. Immediately emit cached friends if available in Hive so there's zero loading delay
    List<Friend>? cachedFriends;
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        if (box.containsKey('cached_friends_${event.userId}')) {
          final raw = box.get('cached_friends_${event.userId}');
          if (raw is List) {
            cachedFriends = raw
                .map((item) => FriendModel.fromJson(Map<String, dynamic>.from(item as Map)))
                .toList();
          }
        }
      }
    } catch (_) {}

    if (cachedFriends != null) {
      emit(FriendsLoaded(cachedFriends));
    } else if (!NetworkInfoService.lastKnownOnline) {
      // Offline with no existing cache: immediately show empty state instead of spinning mascot forever
      emit(const FriendsLoaded([]));
    } else if (state is! FriendsLoaded) {
      emit(FriendsLoading());
    }

    _friendsSubscription?.cancel();
    _friendsSubscription = watchFriends(event.userId).listen(
      (failureOrFriends) {
        failureOrFriends.fold(
          (failure) => add(FriendsErrorOccurred(failure.message)),
          (friends) => add(FriendsUpdated(friends)),
        );
      },
    );
  }

  void _onFriendsUpdated(FriendsUpdated event, Emitter<FriendsState> emit) {
    emit(FriendsLoaded(event.friends));
  }

  void _onFriendsErrorOccurred(FriendsErrorOccurred event, Emitter<FriendsState> emit) {
    // If we already have friends loaded, don't overwrite with error screen when offline
    if (state is! FriendsLoaded) {
      if (!NetworkInfoService.lastKnownOnline || NetworkInfoService.isNetworkError(event.message)) {
        emit(const FriendsLoaded([]));
      } else {
        emit(FriendsError(event.message));
      }
    }
  }

  Future<void> _onSendFriendRequestByUid(SendFriendRequestByUidEvent event, Emitter<FriendsState> emit) async {
    final result = await sendFriendRequestByUid.call(SendFriendRequestByUidParams(
      currentUserId: event.currentUserId,
      targetUid: event.targetUid,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend request sent!')),
    );
  }

  Future<void> _onSendFriendRequest(SendFriendRequestEvent event, Emitter<FriendsState> emit) async {
    final result = await sendFriendRequest(SendFriendRequestParams(
      currentUserId: event.currentUserId,
      targetIdentifier: event.targetIdentifier,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend request sent')),
    );
  }

  Future<void> _onAcceptFriendRequest(AcceptFriendRequestEvent event, Emitter<FriendsState> emit) async {
    final result = await acceptFriendRequest(AcceptFriendRequestParams(
      currentUserId: event.currentUserId,
      friendId: event.friendId,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend request accepted')),
    );
  }

  Future<void> _onRemoveFriend(RemoveFriendEvent event, Emitter<FriendsState> emit) async {
    final result = await removeFriend(RemoveFriendParams(
      currentUserId: event.currentUserId,
      friendId: event.friendId,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend removed')),
    );
  }

  @override
  Future<void> close() {
    _friendsSubscription?.cancel();
    return super.close();
  }
}
