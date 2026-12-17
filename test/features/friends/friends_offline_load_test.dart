import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/friends/domain/usecases/accept_friend_request.dart';
import 'package:homehq/features/friends/domain/usecases/remove_friend.dart';
import 'package:homehq/features/friends/domain/usecases/send_friend_request.dart';
import 'package:homehq/features/friends/domain/usecases/send_friend_request_by_uid.dart';
import 'package:homehq/features/friends/domain/usecases/watch_friends.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_event.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart';

class MockWatchFriends extends Mock implements WatchFriends {}
class MockSendFriendRequest extends Mock implements SendFriendRequest {}
class MockSendFriendRequestByUid extends Mock implements SendFriendRequestByUid {}
class MockAcceptFriendRequest extends Mock implements AcceptFriendRequest {}
class MockRemoveFriend extends Mock implements RemoveFriend {}

void main() {
  late MockWatchFriends mockWatchFriends;
  late MockSendFriendRequest mockSendFriendRequest;
  late MockSendFriendRequestByUid mockSendFriendRequestByUid;
  late MockAcceptFriendRequest mockAcceptFriendRequest;
  late MockRemoveFriend mockRemoveFriend;
  late StreamController<Either<Failure, List<Friend>>> friendsStreamController;

  setUp(() {
    mockWatchFriends = MockWatchFriends();
    mockSendFriendRequest = MockSendFriendRequest();
    mockSendFriendRequestByUid = MockSendFriendRequestByUid();
    mockAcceptFriendRequest = MockAcceptFriendRequest();
    mockRemoveFriend = MockRemoveFriend();
    friendsStreamController = StreamController<Either<Failure, List<Friend>>>.broadcast();

    when(() => mockWatchFriends(any())).thenAnswer((_) => friendsStreamController.stream);
  });

  tearDown(() {
    friendsStreamController.close();
    NetworkInfoService.setMockStatus(true);
  });

  group('FriendsBloc Offline Loading Tests', () {
    test('immediately emits FriendsLoaded([]) when offline with 0 friends rather than FriendsLoading', () async {
      // Set offline mode
      NetworkInfoService.setMockStatus(false);

      final bloc = FriendsBloc(
        watchFriends: mockWatchFriends,
        sendFriendRequest: mockSendFriendRequest,
        sendFriendRequestByUid: mockSendFriendRequestByUid,
        acceptFriendRequest: mockAcceptFriendRequest,
        removeFriend: mockRemoveFriend,
      );

      final states = <FriendsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const WatchFriendsStarted('user-with-0-friends'));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(states, isNotEmpty);
      expect(states.first, isA<FriendsLoaded>());
      final loaded = states.first as FriendsLoaded;
      expect(loaded.friends, isEmpty);
      expect(loaded.accepted, isEmpty);
      expect(loaded.pendingReceived, isEmpty);
      expect(loaded.pendingSent, isEmpty);

      // Verify FriendsLoading was NEVER emitted
      expect(states.any((s) => s is FriendsLoading), isFalse);

      await sub.cancel();
      await bloc.close();
    });
  });
}
