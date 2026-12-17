import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homehq/core/router/route_names.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import '../../data/models/space_message_model.dart';
import '../../services/space_chat_service.dart';
import '../pages/space_chat_page.dart';

/// WhatsApp-style conversation card for a Space Group Chat in the Friends tab.
class SpaceGroupCard extends StatelessWidget {
  final Household household;
  final bool isActive;
  final List<HouseholdMember>? members;
  final String? currentUserId;
  final Stream<SpaceMessageModel?>? lastMessageStream;
  final VoidCallback? onTapOverride;

  const SpaceGroupCard({
    super.key,
    required this.household,
    required this.isActive,
    this.members,
    this.currentUserId,
    this.lastMessageStream,
    this.onTapOverride,
  });

  String _formatSnippetTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDate = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final diff = today.difference(msgDate).inDays;

    if (diff == 0) {
      return DateFormat('h:mm a').format(dateTime);
    } else if (diff == 1) {
      return 'Yesterday';
    } else if (diff < 7) {
      return DateFormat('EEE').format(dateTime);
    } else {
      return DateFormat('MMM d').format(dateTime);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPersonal = household.isPersonal;

    String? resolvedUserId = currentUserId;
    if (resolvedUserId == null) {
      try {
        resolvedUserId = Supabase.instance.client.auth.currentUser?.id;
      } catch (_) {
        resolvedUserId = null;
      }
    }

    Stream<SpaceMessageModel?> messageStream = lastMessageStream ?? const Stream.empty();
    if (lastMessageStream == null) {
      try {
        messageStream = SpaceChatService.instance.watchLastSpaceMessage(household.id);
      } catch (_) {
        messageStream = const Stream.empty();
      }
    }

    final memberCount = members?.length ?? household.memberIds.length;

    SpaceMessageModel? initialMsg;
    try {
      initialMsg = SpaceChatService.instance.getCachedLastSpaceMessage(household.id);
    } catch (_) {
      initialMsg = null;
    }

    return StreamBuilder<SpaceMessageModel?>(
      stream: messageStream,
      initialData: initialMsg,
      builder: (context, snapshot) {
        final lastMsg = snapshot.data;
        final hasLastMsg = lastMsg != null;
        final isMe = hasLastMsg && lastMsg.senderId == resolvedUserId;

        final lastRead = resolvedUserId != null
            ? SpaceChatService.instance.getLastReadTimestamp(household.id, resolvedUserId)
            : null;
        final bool isUnread = hasLastMsg &&
            !isMe &&
            !isPersonal &&
            (lastRead == null || lastMsg.createdAt.isAfter(lastRead));

        String previewText;
        if (hasLastMsg) {
          if (isPersonal) {
            previewText = lastMsg.content;
          } else {
            final senderPrefix = isMe ? 'You' : lastMsg.senderName;
            previewText = '$senderPrefix: ${lastMsg.content}';
          }
        } else {
          previewText = isPersonal ? 'Private notes, links & reminders' : 'No messages yet • Say hello!';
        }

        final cardBgColor = isPersonal
            ? (isDark ? const Color(0xFF161F28) : const Color(0xFFF0FDF4))
            : (isDark ? const Color(0xFF161F28) : Colors.white);

        final cardBorderColor = isPersonal
            ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.45 : 0.3)
            : (isUnread
                ? const Color(0xFF10B981)
                : (isActive
                    ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.45 : 0.45)
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05))));

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: cardBorderColor,
              width: (isPersonal || isActive || isUnread) ? 1.4 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: isUnread
                    ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.22 : 0.16)
                    : (isPersonal
                        ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.10)
                        : (isActive
                            ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.12 : 0.08)
                            : Colors.black.withValues(alpha: isDark ? 0.2 : 0.03))),
                blurRadius: (isUnread || isPersonal) ? 14 : 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                if (onTapOverride != null) {
                  onTapOverride!();
                  return;
                }
                if (!GuestGuard.isAuthenticated(context)) {
                  SignUpBottomSheet.show(context);
                  return;
                }
                try {
                  context.pushNamed(
                    RouteNames.spaceChat,
                    extra: {
                      'household': household,
                      'members': members,
                      'householdId': household.id,
                    },
                    queryParameters: {
                      'householdId': household.id,
                    },
                  );
                } catch (_) {
                  Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(
                      builder: (context) => SpaceChatPage(
                        household: household,
                        members: members,
                      ),
                    ),
                  );
                }
              },
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    // Space Group Avatar
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isPersonal
                                  ? (isDark
                                      ? const [Color(0xFF064E3B), Color(0xFF047857)]
                                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)])
                                  : [const Color(0xFF0F766E), const Color(0xFF0D9488)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: (isPersonal
                                        ? const Color(0xFF047857)
                                        : const Color(0xFF0F766E))
                                    .withValues(alpha: isDark ? 0.35 : 0.22),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            isPersonal ? Icons.person_rounded : Icons.groups_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        if (isPersonal)
                          Positioned(
                            right: -3,
                            top: -3,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD4AF37),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: cardBgColor,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.lock_rounded,
                                size: 8,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        if (isActive && !isPersonal)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDark ? const Color(0xFF161F28) : Colors.white,
                                  width: 2.2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    // Space Name & Snippet
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        household.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15.5,
                                          color: isPersonal
                                              ? (isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46))
                                              : (isDark ? Colors.white : Colors.black87),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isPersonal) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: isDark ? 0.2 : 0.1),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: isDark ? 0.35 : 0.2),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Text(
                                          'Private',
                                          style: TextStyle(
                                            color: isDark ? const Color(0xFF34D399) : const Color(0xFF1B4332),
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (isActive && !isPersonal) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Active',
                                    style: TextStyle(
                                      color: Color(0xFF10B981),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                              if (hasLastMsg) ...[
                                const SizedBox(width: 8),
                                Text(
                                  _formatSnippetTime(lastMsg.createdAt),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isUnread
                                        ? const Color(0xFF10B981)
                                        : (isDark ? Colors.white38 : Colors.black38),
                                    fontWeight: isUnread ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  previewText,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isUnread
                                        ? (isDark ? Colors.white : Colors.black87)
                                        : (hasLastMsg
                                            ? (isDark ? Colors.white70 : Colors.black87)
                                            : (isPersonal
                                                ? (isDark ? const Color(0xFFA7F3D0).withValues(alpha: 0.75) : const Color(0xFF047857))
                                                : (isDark ? Colors.white38 : Colors.black38))),
                                    fontWeight: isUnread
                                        ? FontWeight.w700
                                        : ((hasLastMsg || isPersonal) ? FontWeight.w500 : FontWeight.normal),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isUnread) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981),
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF10B981).withValues(alpha: 0.35),
                                        blurRadius: 6,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: const Text(
                                    'NEW',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isPersonal
                                      ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.22 : 0.14)
                                      : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04)),
                                  borderRadius: BorderRadius.circular(10),
                                  border: isPersonal
                                      ? Border.all(
                                          color: const Color(0xFF10B981).withValues(alpha: 0.35),
                                          width: 0.8,
                                        )
                                      : null,
                                ),
                                child: Text(
                                  isPersonal ? 'Only You' : '$memberCount',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: isPersonal
                                        ? const Color(0xFF10B981)
                                        : (isDark ? Colors.white54 : Colors.black54),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
