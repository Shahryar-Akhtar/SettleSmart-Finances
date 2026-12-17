import 'package:equatable/equatable.dart';

class Household extends Equatable {
  final String id;
  final String name;
  final String inviteCode;
  final List<String> memberIds;
  final Map<String, String> roles;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String currency;
  final DateTime? joinedAt;

  const Household({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.memberIds,
    required this.roles,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.currency = 'USD',
    this.joinedAt,
  });

  bool get isPersonal => name.toLowerCase() == 'personal';

  static final Household demo = Household(
    id: 'demo',
    name: 'Demo',
    inviteCode: 'DEMO00',
    memberIds: const ['guest_user'],
    roles: const {'guest_user': 'owner'},
    createdBy: 'guest_user',
    createdAt: DateTime(2024, 1, 1),
    updatedAt: DateTime(2024, 1, 1),
    currency: 'USD',
  );

  Household copyWith({
    String? id,
    String? name,
    String? inviteCode,
    List<String>? memberIds,
    Map<String, String>? roles,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? currency,
    DateTime? joinedAt,
  }) {
    return Household(
      id: id ?? this.id,
      name: name ?? this.name,
      inviteCode: inviteCode ?? this.inviteCode,
      memberIds: memberIds ?? this.memberIds,
      roles: roles ?? this.roles,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      currency: currency ?? this.currency,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    inviteCode,
    memberIds,
    roles,
    createdBy,
    createdAt,
    updatedAt,
    currency,
    joinedAt,
  ];
}
