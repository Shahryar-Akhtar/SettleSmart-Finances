import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final String? username;
  final List<String> householdIds;
  final String? activeHouseholdId;
  final List<String> fcmTokens;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
    this.username,
    this.householdIds = const [],
    this.activeHouseholdId,
    this.fcmTokens = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  /// Whether the user has any shared households beyond their personal one.
  bool get hasSharedHouseholds => householdIds.length > 1;

  /// The personal household ID (always the first one created).
  String? get personalHouseholdId => householdIds.isNotEmpty ? householdIds.first : null;

  AppUser copyWith({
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
    return AppUser(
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

  @override
  List<Object?> get props => [
        uid,
        email,
        displayName,
        photoUrl,
        username,
        householdIds,
        activeHouseholdId,
        fcmTokens,
        createdAt,
        updatedAt,
      ];
}
