import 'package:homehq/features/friends/domain/entities/friend.dart';

class FriendModel extends Friend {
  const FriendModel({
    required super.uid,
    required super.email,
    required super.displayName,
    required super.photoUrl,
    required super.status,
    super.username,
  });

  factory FriendModel.fromJson(Map<String, dynamic> json) {
    return FriendModel(
      uid: json['uid'] as String? ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      photoUrl: json['photoUrl'] as String? ?? '',
      status: json['status'] as String? ?? 'pending_received',
      username: json['username'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'status': status,
      'username': username,
    };
  }
}
