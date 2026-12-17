import '../../domain/entities/household.dart';

class HouseholdModel extends Household {
  const HouseholdModel({
    required super.id,
    required super.name,
    required super.inviteCode,
    required super.memberIds,
    required super.roles,
    required super.createdBy,
    required super.createdAt,
    required super.updatedAt,
    required super.currency,
    super.joinedAt,
  });

  factory HouseholdModel.fromSupabase(
    Map<String, dynamic> json, {
    List<String>? memberIds,
    Map<String, String>? roles,
    DateTime? joinedAt,
  }) {
    return HouseholdModel(
      id: json['id'] as String,
      name: json['name'] as String,
      inviteCode: json['invite_code'] as String,
      memberIds: memberIds ?? [],
      roles: roles ?? {},
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      currency: json['currency'] as String? ?? 'USD',
      joinedAt: joinedAt,
    );
  }

  Map<String, dynamic> toSupabase() {
    return {
      'id': id,
      'name': name,
      'invite_code': inviteCode,
      'created_by': createdBy,
      'currency': currency,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory HouseholdModel.fromJson(Map<dynamic, dynamic> json) {
    return HouseholdModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      inviteCode: (json['inviteCode'] ?? json['invite_code'] ?? '') as String,
      memberIds: (json['memberIds'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          (json['member_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          [],
      roles: (json['roles'] is Map)
          ? (json['roles'] as Map).map((k, v) => MapEntry(k.toString(), v.toString()))
          : {},
      createdBy: (json['createdBy'] ?? json['created_by'] ?? '') as String,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : (json['created_at'] != null
              ? DateTime.parse(json['created_at'].toString())
              : DateTime.now()),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'].toString())
          : (json['updated_at'] != null
              ? DateTime.parse(json['updated_at'].toString())
              : DateTime.now()),
      currency: json['currency'] as String? ?? 'USD',
      joinedAt: json['joinedAt'] != null
          ? DateTime.tryParse(json['joinedAt'].toString())
          : (json['joined_at'] != null
              ? DateTime.tryParse(json['joined_at'].toString())
              : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'inviteCode': inviteCode,
      'memberIds': memberIds,
      'roles': roles,
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'currency': currency,
      'joinedAt': joinedAt?.toIso8601String(),
    };
  }
}
