import 'package:equatable/equatable.dart';

/// WhatsApp-style delivery & read status of a message.
enum SpaceMessageStatus {
  /// Unsent / queued locally because device is offline or sync is pending (Clock icon).
  pending,

  /// Successfully sent to Supabase server, but not all space members are online/connected (Single grey tick).
  sent,

  /// Reached the server and all other space members are connected to internet (Double grey tick).
  delivered,

  /// Read / seen by all members of the space (Double blue tick).
  seen,
}

/// Represents a message sent within a specific Space / Household group chat.
class SpaceMessageModel extends Equatable {
  final String id;
  final String householdId;
  final String senderId;
  final String content;
  final DateTime createdAt;
  final String senderName;
  final String? senderPhotoUrl;
  final List<String> readBy;

  const SpaceMessageModel({
    required this.id,
    required this.householdId,
    required this.senderId,
    required this.content,
    required this.createdAt,
    this.senderName = 'Member',
    this.senderPhotoUrl,
    this.readBy = const [],
  });

  /// True if the message is only stored locally and hasn't yet reached Supabase (offline mode).
  bool get isPending => id.startsWith('local_');

  /// Determines the WhatsApp-style tick / delivery status for this message.
  SpaceMessageStatus getStatus({
    required String currentUserId,
    required List<String> spaceMemberIds,
    required Set<String> onlineUserIds,
    DateTime? otherMembersLatestReadAt,
  }) {
    // 1. Clock icon: Offline or not yet confirmed by the server
    if (isPending) {
      return SpaceMessageStatus.pending;
    }

    final otherMemberIds = spaceMemberIds
        .where((uid) => uid.isNotEmpty && uid != currentUserId && uid != 'me')
        .toSet();

    // In a Personal space or single-member space (1 member total), once saved, it's considered seen
    if (spaceMemberIds.length <= 1 || otherMemberIds.isEmpty) {
      return SpaceMessageStatus.seen;
    }

    // 2. Double Blue Tick: Seen by all other members
    final readByOtherMembers =
        otherMemberIds.every((uid) => readBy.contains(uid));
    final readByTimestamp = otherMembersLatestReadAt != null &&
        !createdAt.isAfter(otherMembersLatestReadAt);
    if (readByOtherMembers || readByTimestamp) {
      return SpaceMessageStatus.seen;
    }

    // 3. Double Grey Tick: All other space members are currently connected to internet
    final allOthersOnline =
        otherMemberIds.every((uid) => onlineUserIds.contains(uid));
    if (allOthersOnline) {
      return SpaceMessageStatus.delivered;
    }

    // 4. Single Grey Tick: Message received by server, but at least 1 member is offline
    return SpaceMessageStatus.sent;
  }

  factory SpaceMessageModel.fromJson(Map<String, dynamic> json) {
    final effectiveJson = (json['payload'] is Map)
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : json;

    String senderName = 'Member';
    String? photoUrl;

    final profileData = effectiveJson['sender'] ?? effectiveJson['profiles'];
    if (profileData is Map) {
      final displayName = profileData['display_name']?.toString();
      if (displayName != null && displayName.trim().isNotEmpty) {
        senderName = displayName.trim();
      }
      photoUrl = profileData['photo_url']?.toString();
    } else if (effectiveJson['sender_name'] != null) {
      senderName = effectiveJson['sender_name']?.toString() ?? 'Member';
      photoUrl = effectiveJson['sender_photo_url']?.toString();
    }

    final rawReadBy = effectiveJson['read_by'];
    final List<String> readByList = (rawReadBy is List)
        ? rawReadBy.map((e) => e.toString()).toList()
        : const [];

    return SpaceMessageModel(
      id: effectiveJson['id']?.toString() ?? '',
      householdId: effectiveJson['household_id']?.toString() ?? '',
      senderId: effectiveJson['sender_id']?.toString() ?? '',
      content: effectiveJson['content'] as String? ?? '',
      createdAt: effectiveJson['created_at'] != null
          ? DateTime.tryParse(effectiveJson['created_at'] as String)?.toLocal() ??
              DateTime.now()
          : DateTime.now(),
      senderName: senderName,
      senderPhotoUrl: photoUrl,
      readBy: readByList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'household_id': householdId,
      'sender_id': senderId,
      'content': content,
    };
  }

  Map<String, dynamic> toCacheJson() {
    return {
      'id': id,
      'household_id': householdId,
      'sender_id': senderId,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      'sender_name': senderName,
      'sender_photo_url': senderPhotoUrl,
      'read_by': readBy,
    };
  }

  SpaceMessageModel copyWith({
    String? id,
    String? householdId,
    String? senderId,
    String? content,
    DateTime? createdAt,
    String? senderName,
    String? senderPhotoUrl,
    List<String>? readBy,
  }) {
    return SpaceMessageModel(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      senderId: senderId ?? this.senderId,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      senderName: senderName ?? this.senderName,
      senderPhotoUrl: senderPhotoUrl ?? this.senderPhotoUrl,
      readBy: readBy ?? this.readBy,
    );
  }

  @override
  List<Object?> get props => [
        id,
        householdId,
        senderId,
        content,
        createdAt,
        senderName,
        senderPhotoUrl,
        readBy,
      ];
}
