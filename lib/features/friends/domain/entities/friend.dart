import 'package:equatable/equatable.dart';

class Friend extends Equatable {
  final String uid;
  final String email;
  final String displayName;
  final String photoUrl;
  final String status;
  final String? username;

  const Friend({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.photoUrl,
    required this.status,
    this.username,
  });

  @override
  List<Object?> get props => [uid, email, displayName, photoUrl, status, username];
}
