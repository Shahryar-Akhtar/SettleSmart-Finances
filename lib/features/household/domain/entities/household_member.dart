import 'package:equatable/equatable.dart';

class HouseholdMember extends Equatable {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String role;
  final DateTime? joinedAt;

  const HouseholdMember({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.role,
    this.joinedAt,
  });

  bool get isAdmin => role == 'admin';

  @override
  List<Object?> get props => [uid, displayName, email, photoUrl, role, joinedAt];
}
