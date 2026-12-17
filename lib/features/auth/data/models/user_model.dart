import '../../domain/entities/app_user.dart';

class UserModel extends AppUser {
  const UserModel({
    required super.uid,
    required super.email,
    required super.displayName,
    super.photoUrl,
    super.username,
    super.householdIds,
    super.activeHouseholdId,
    super.fcmTokens,
    required super.createdAt,
    required super.updatedAt,
  });

  factory UserModel.fromSupabase(Map<String, dynamic> data, {List<String>? householdIds}) {
    return UserModel(
      uid: data['id'] as String,
      email: data['email'] as String? ?? '',
      displayName: data['display_name'] as String? ?? '',
      photoUrl: data['photo_url'] as String?,
      username: data['username'] as String?,
      householdIds: householdIds ?? [],
      activeHouseholdId: data['active_household_id'] as String?,
      fcmTokens: List<String>.from(data['fcm_tokens'] as Iterable? ?? []),
      createdAt: data['created_at'] != null ? DateTime.parse(data['created_at'].toString()) : DateTime.now(),
      updatedAt: data['updated_at'] != null ? DateTime.parse(data['updated_at'].toString()) : DateTime.now(),
    );
  }

  Map<String, dynamic> toSupabase() {
    return {
      'email': email,
      'display_name': displayName,
      'photo_url': photoUrl,
      'username': username,
      'active_household_id': activeHouseholdId,
      'fcm_tokens': fcmTokens,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': uid,
      'email': email,
      'display_name': displayName,
      'photo_url': photoUrl,
      'username': username,
      'household_ids': householdIds,
      'active_household_id': activeHouseholdId,
      'fcm_tokens': fcmTokens,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uid: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['display_name'] as String? ?? '',
      photoUrl: json['photo_url'] as String?,
      username: json['username'] as String?,
      householdIds: List<String>.from(json['household_ids'] as Iterable? ?? []),
      activeHouseholdId: json['active_household_id'] as String?,
      fcmTokens: List<String>.from(json['fcm_tokens'] as Iterable? ?? []),
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now() : DateTime.now(),
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now() : DateTime.now(),
    );
  }
  
  @override
  UserModel copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? photoUrl,
    String? username,
    List<String>? householdIds,
    String? activeHouseholdId,
    List<String>? fcmTokens,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      username: username ?? this.username,
      householdIds: householdIds ?? this.householdIds,
      activeHouseholdId: activeHouseholdId ?? this.activeHouseholdId,
      fcmTokens: fcmTokens ?? this.fcmTokens,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
