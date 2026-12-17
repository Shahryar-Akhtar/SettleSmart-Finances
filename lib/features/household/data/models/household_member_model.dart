import '../../domain/entities/household_member.dart';

class HouseholdMemberModel extends HouseholdMember {
  const HouseholdMemberModel({
    required super.uid,
    required super.displayName,
    required super.email,
    super.photoUrl,
    required super.role,
    super.joinedAt,
  });

  factory HouseholdMemberModel.fromSupabase(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>? ?? json;
    final joinedAtRaw = json['joined_at'] ?? profile['joined_at'];
    return HouseholdMemberModel(
      uid: json['user_id'] as String? ?? profile['id'] as String,
      displayName: profile['display_name'] as String? ?? 'Unknown User',
      email: profile['email'] as String? ?? '',
      photoUrl: profile['photo_url'] as String?,
      role: json['role'] as String? ?? 'member',
      joinedAt: joinedAtRaw != null ? DateTime.tryParse(joinedAtRaw.toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'role': role,
      'joined_at': joinedAt?.toIso8601String(),
    };
  }

  factory HouseholdMemberModel.fromJson(Map<String, dynamic> json) {
    final joinedAtRaw = json['joined_at'] ?? json['joinedAt'];
    return HouseholdMemberModel(
      uid: json['uid'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'Unknown User',
      email: json['email'] as String? ?? '',
      photoUrl: json['photoUrl'] as String?,
      role: json['role'] as String? ?? 'member',
      joinedAt: joinedAtRaw != null ? DateTime.tryParse(joinedAtRaw.toString()) : null,
    );
  }
}
