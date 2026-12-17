import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/chat_service.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:homehq/core/utils/image_utils.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import '../../data/models/space_message_model.dart';
import '../../services/space_chat_service.dart';

/// WhatsApp-style Group Chat for a Space / Household.
class SpaceChatPage extends StatefulWidget {
  final Household household;
  final List<HouseholdMember>? members;
  final String? currentUserId;

  const SpaceChatPage({
    super.key,
    required this.household,
    this.members,
    this.currentUserId,
  });

  @override
  State<SpaceChatPage> createState() => _SpaceChatPageState();
}

class _SpaceChatPageState extends State<SpaceChatPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late Stream<List<SpaceMessageModel>> _messagesStream;
  bool _isSending = false;
  String _currentUserId = '';
  Set<String> _onlineUserIds = {};
  List<HouseholdMember> _members = [];
  bool _isLoadingMembers = false;
  StreamSubscription<ConnectivityRestoredEvent>? _connectivitySub;
  StreamSubscription<List<SpaceMessageModel>>? _messagesSub;
  Timer? _autoRefreshTimer;

  static const List<Color> _participantColors = [
    Color(0xFF2563EB), // Blue
    Color(0xFF7C3AED), // Purple
    Color(0xFFD97706), // Amber
    Color(0xFF059669), // Emerald
    Color(0xFFDC2626), // Rose
    Color(0xFF0891B2), // Cyan
    Color(0xFFDB2777), // Pink
    Color(0xFF4F46E5), // Indigo
  ];

  static Color _getParticipantColor(String id) {
    final hash = id.hashCode.abs();
    return _participantColors[hash % _participantColors.length];
  }

  @override
  void initState() {
    super.initState();
    _currentUserId = widget.currentUserId ?? '';
    if (_currentUserId.isEmpty) {
      try {
        final authUser = Supabase.instance.client.auth.currentUser;
        _currentUserId = authUser?.id ?? '';
      } catch (_) {}
    }
    if (_currentUserId.isEmpty && Hive.isBoxOpen('settings_box')) {
      final box = Hive.box<dynamic>('settings_box');
      _currentUserId = box.get('current_user_id')?.toString() ?? '';
    }
    if (_currentUserId.isEmpty) {
      _currentUserId = 'me';
    }

    _members = widget.members != null ? List.from(widget.members!) : [];
    if (!widget.household.isPersonal) {
      _loadSpaceMembers();
    }

    _messagesStream = SpaceChatService.instance.watchSpaceMessages(widget.household.id);

    // Track online presence for double-tick delivery status
    if (sl.isRegistered<ChatService>()) {
      final chatService = sl<ChatService>();
      if (_currentUserId.isNotEmpty) {
        chatService.initPresence(_currentUserId);
      }
      _onlineUserIds = Set<String>.from(chatService.onlineUsers.value);
      chatService.onlineUsers.addListener(_onPresenceChanged);
    }

    // Automatically sync pending offline messages when entering the chat
    try {
      unawaited(SpaceChatService.instance.syncPendingSpaceMessages(widget.household.id));
      unawaited(SpaceChatService.instance.refreshSpaceMessages(widget.household.id));
    } catch (_) {}

    // Automatically sync pending offline messages when connection returns
    _connectivitySub = AppEventBus.on<ConnectivityRestoredEvent>().listen((_) {
      if (mounted) {
        try {
          SpaceChatService.instance.syncPendingSpaceMessages(widget.household.id);
          SpaceChatService.instance.refreshSpaceMessages(widget.household.id);
        } catch (_) {}
        setState(() {});
      }
    });

    _markCurrentAsRead();

    _messagesSub = _messagesStream.listen((messages) {
      if (mounted) {
        final hasUnread = messages.any(
          (m) => m.senderId != _currentUserId && !m.readBy.contains(_currentUserId),
        );
        if (hasUnread) {
          _markCurrentAsRead();
        }
      }
    });

    // Foreground sync every 3 seconds to guarantee zero missed messages across peers
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted && NetworkInfoService.lastKnownOnline) {
        unawaited(SpaceChatService.instance.refreshSpaceMessages(widget.household.id));
      }
    });
  }

  Future<void> _loadSpaceMembers() async {
    if (_isLoadingMembers) return;
    _isLoadingMembers = true;
    try {
      final client = Supabase.instance.client;
      final data = await client
          .from('household_members')
          .select('user_id, role, profiles(id, display_name, email, photo_url)')
          .eq('household_id', widget.household.id);

      final loaded = (data as List).map((m) {
        final profile = (m is Map && m['profiles'] is Map)
            ? Map<String, dynamic>.from(m['profiles'] as Map)
            : <String, dynamic>{};
        return HouseholdMember(
          uid: (m is Map ? m['user_id'] : null)?.toString() ?? '',
          displayName: profile['display_name']?.toString() ?? 'Member',
          email: profile['email']?.toString() ?? '',
          role: (m is Map ? m['role'] : null)?.toString() ?? 'member',
          photoUrl: profile['photo_url']?.toString(),
        );
      }).toList();

      if (mounted && loaded.isNotEmpty) {
        setState(() {
          _members = loaded;
        });
      }
    } catch (_) {
    } finally {
      _isLoadingMembers = false;
    }
  }

  List<String> get _effectiveMemberIds {
    if (_members.isNotEmpty) {
      return _members.map((m) => m.uid).toList();
    }
    return widget.household.memberIds;
  }

  int get _effectiveMemberCount {
    if (_members.isNotEmpty) return _members.length;
    if (widget.members != null && widget.members!.isNotEmpty) return widget.members!.length;
    if (widget.household.memberIds.isNotEmpty) return widget.household.memberIds.length;
    return 1;
  }

  bool get _isCurrentUserAdmin {
    if (widget.household.createdBy == _currentUserId) return true;
    final member = _members.firstWhere(
      (m) => m.uid == _currentUserId,
      orElse: () => const HouseholdMember(uid: '', displayName: '', email: '', role: 'member'),
    );
    return member.role.toLowerCase() == 'admin';
  }

  void _markCurrentAsRead() {
    if (_currentUserId.isNotEmpty) {
      unawaited(SpaceChatService.instance.markSpaceMessagesAsRead(
        householdId: widget.household.id,
        userId: _currentUserId,
      ));
    }
  }

  void _onPresenceChanged() {
    if (mounted && sl.isRegistered<ChatService>()) {
      setState(() {
        _onlineUserIds = Set<String>.from(sl<ChatService>().onlineUsers.value);
      });
    }
  }

  DateTime? get _latestOtherReadTimestamp {
    final otherMemberIds = _effectiveMemberIds
        .where((uid) => uid.isNotEmpty && uid != _currentUserId);
    if (otherMemberIds.isEmpty) return null;

    DateTime? maxTimestamp;
    for (final id in otherMemberIds) {
      final t = SpaceChatService.instance.getLastReadTimestamp(widget.household.id, id);
      if (t != null && (maxTimestamp == null || t.isAfter(maxTimestamp))) {
        maxTimestamp = t;
      }
    }
    return maxTimestamp;
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _messagesSub?.cancel();
    _connectivitySub?.cancel();
    if (sl.isRegistered<ChatService>()) {
      sl<ChatService>().onlineUsers.removeListener(_onPresenceChanged);
    }
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void _sendMessage() async {
    if (_isSending) return;
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    unawaited(HapticFeedback.selectionClick());
    setState(() => _isSending = true);
    _controller.clear();

    try {
      await SpaceChatService.instance.sendSpaceMessage(
        householdId: widget.household.id,
        content: text,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send message: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (mounted) setState(() => _isSending = false);
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDate = DateTime(date.year, date.month, date.day);
    final difference = today.difference(messageDate).inDays;

    if (difference == 0) {
      return 'Today';
    } else if (difference == 1) {
      return 'Yesterday';
    } else if (difference < 7) {
      return DateFormat('EEEE').format(date);
    } else {
      return DateFormat('MMMM d, yyyy').format(date);
    }
  }

  void _showSpaceMembersSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final members = _members.isNotEmpty ? _members : (widget.members ?? []);

    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: widget.household.isPersonal
                              ? [const Color(0xFF1B4332), const Color(0xFF2D6A4F)]
                              : [const Color(0xFF0F766E), const Color(0xFF0D9488)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        widget.household.isPersonal ? Icons.person_rounded : Icons.groups_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.household.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            widget.household.isPersonal
                                ? 'Personal Space • Notes to Self'
                                : '${members.isNotEmpty ? members.length : _effectiveMemberCount} members',
                            style: TextStyle(
                              color: isDark ? Colors.white60 : Colors.black54,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Group Members',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 10),
                if (members.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      widget.household.isPersonal
                          ? 'This is your private space for personal notes and reminders.'
                          : 'Members list is synced with this space.',
                      style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 13),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: members.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final member = members[index];
                        final isMe = member.uid == _currentUserId;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: _getParticipantColor(member.uid).withValues(alpha: 0.18),
                            child: Text(
                              member.displayName.isNotEmpty ? member.displayName[0].toUpperCase() : 'M',
                              style: TextStyle(
                                color: _getParticipantColor(member.uid),
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Text(
                                member.displayName + (isMe ? ' (You)' : ''),
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                              if (member.isAdmin) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Admin',
                                    style: TextStyle(
                                      color: Color(0xFF10B981),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDateHeader(String label, bool isDark) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.75) : Colors.black.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  Widget _buildMessageItem(SpaceMessageModel message, bool isDark) {
    if (message.content.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final isMe = widget.household.isPersonal ||
        message.senderId == _currentUserId ||
        (_currentUserId == 'me' && (message.senderId.isEmpty || message.senderId == 'me'));
    final timeStr = DateFormat('h:mm a').format(message.createdAt);
    final senderColor = _getParticipantColor(message.senderId);

    // Resolve friend's display name dynamically if message.senderName is 'Member'
    String effectiveSenderName = message.senderName;
    if (effectiveSenderName.isEmpty || effectiveSenderName == 'Member') {
      final found = _members.cast<HouseholdMember?>().firstWhere(
        (m) => m?.uid == message.senderId,
        orElse: () => null,
      );
      if (found != null && found.displayName.isNotEmpty && found.displayName != 'Member') {
        effectiveSenderName = found.displayName;
      }
    }

    return Padding(
      padding: EdgeInsets.only(
        left: isMe ? 48.0 : 12.0,
        right: isMe ? 12.0 : 48.0,
        top: 3.0,
        bottom: 3.0,
      ),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            GestureDetector(
              onTap: () {},
              child: CircleAvatar(
                radius: 14,
                backgroundColor: senderColor.withValues(alpha: 0.2),
                backgroundImage: getAvatarProvider(message.senderPhotoUrl),
                child: message.senderPhotoUrl == null
                    ? Text(
                        effectiveSenderName.isNotEmpty ? effectiveSenderName[0].toUpperCase() : 'M',
                        style: TextStyle(
                          color: senderColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: GestureDetector(
              onLongPress: () => _showMessageOptionsSheet(message),
              child: Container(
                decoration: BoxDecoration(
                  gradient: isMe
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF059669),
                            Color(0xFF10B981),
                          ],
                        )
                      : null,
                  color: isMe
                      ? null
                      : (isDark ? const Color(0xFF1E293B) : Colors.white),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isMe ? 18 : 4),
                    bottomRight: Radius.circular(isMe ? 4 : 18),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isMe
                          ? const Color(0xFF059669).withValues(alpha: 0.22)
                          : Colors.black.withValues(alpha: isDark ? 0.18 : 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.22)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.09)
                            : Colors.black.withValues(alpha: 0.07)),
                    width: 0.8,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(14, 8, 12, 7),
                child: Column(
                  crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Sender Name for other members (WhatsApp style)
                    if (!isMe && !widget.household.isPersonal) ...[
                      Text(
                        effectiveSenderName,
                        style: TextStyle(
                          color: senderColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                    ],
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          message.content,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: isMe
                                ? Colors.white
                                : (isDark ? Colors.white : const Color(0xFF0F172A)),
                            height: 1.3,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: isMe
                                      ? Colors.white70
                                      : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                                ),
                              ),
                              if (isMe) ...[
                                const SizedBox(width: 4),
                                _buildMessageStatusIndicator(message),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMessageOptionsSheet(SpaceMessageModel message) {
    HapticFeedback.mediumImpact().catchError((_) {});
    final isMe = widget.household.isPersonal || message.senderId == _currentUserId;
    final canDelete = isMe || _isCurrentUserAdmin;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Material(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                      ),
                    ),
                    child: Text(
                      message.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                ListTile(
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 20,
                      color: isDark ? Colors.white70 : const Color(0xFF334155),
                    ),
                  ),
                  title: const Text(
                    'Copy Text',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Clipboard.setData(ClipboardData(text: message.content));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Message copied to clipboard'),
                        duration: Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
                if (canDelete) ...[
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                    title: const Text(
                      'Delete Message',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _confirmDeleteMessage(message);
                    },
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteMessage(SpaceMessageModel message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          title: const Row(
            children: [
              Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 24),
              SizedBox(width: 10),
              Text(
                'Delete Message?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: const Text(
            'Are you sure you want to delete this message? This action cannot be undone.',
            style: TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: isDark ? Colors.white70 : const Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                unawaited(HapticFeedback.mediumImpact().catchError((_) {}));
                await SpaceChatService.instance.deleteSpaceMessage(
                  householdId: widget.household.id,
                  messageId: message.id,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Message deleted'),
                      duration: Duration(seconds: 2),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text(
                'Delete',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMessageStatusIndicator(SpaceMessageModel message) {
    final status = message.getStatus(
      currentUserId: _currentUserId,
      spaceMemberIds: _effectiveMemberIds,
      onlineUserIds: _onlineUserIds,
      otherMembersLatestReadAt: _latestOtherReadTimestamp,
    );

    switch (status) {
      case SpaceMessageStatus.pending:
        return const Tooltip(
          message: 'Sending / Offline',
          child: Icon(
            Icons.access_time_rounded,
            size: 11.5,
            color: Colors.white60,
          ),
        );
      case SpaceMessageStatus.sent:
        return const Tooltip(
          message: 'Sent to server',
          child: Icon(
            Icons.check_rounded,
            size: 13.5,
            color: Colors.white70,
          ),
        );
      case SpaceMessageStatus.delivered:
        return const Tooltip(
          message: 'Delivered',
          child: Icon(
            Icons.done_all_rounded,
            size: 14.5,
            color: Colors.white70,
          ),
        );
      case SpaceMessageStatus.seen:
        return const Tooltip(
          message: 'Seen by everyone',
          child: Icon(
            Icons.done_all_rounded,
            size: 14.5,
            color: Color(0xFF38BDF8),
          ),
        );
    }
  }

  Widget _buildEmptyState(bool isDark) {
    final isPersonal = widget.household.isPersonal;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPersonal ? Icons.bookmark_added_rounded : Icons.forum_rounded,
                size: 52,
                color: const Color(0xFF10B981),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              isPersonal ? 'Notes to Yourself' : 'Welcome to ${widget.household.name}!',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isPersonal
                  ? 'Use this private chat to send notes, quick budget reminders, links, or receipt drafts. Only you have access.'
                  : 'Coordinate shared expenses, discuss chores, or plan household purchases together in real time.',
              style: TextStyle(
                color: isDark ? Colors.white60 : Colors.black54,
                fontSize: 13.5,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPersonal = widget.household.isPersonal;
    final memberCount = _effectiveMemberCount;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        elevation: 1,
        title: InkWell(
          onTap: () => _showSpaceMembersSheet(context),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isPersonal
                          ? [const Color(0xFF1B4332), const Color(0xFF2D6A4F)]
                          : [const Color(0xFF0F766E), const Color(0xFF0D9488)],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPersonal ? Icons.person_rounded : Icons.groups_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.household.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        isPersonal
                            ? 'Message yourself • Notes'
                            : '$memberCount members • Tap for info',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0B131E) : const Color(0xFFF1F5F9),
        ),
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<SpaceMessageModel>>(
                stream: _messagesStream,
                initialData: SpaceChatService.instance.getCachedSpaceMessages(widget.household.id),
                builder: (context, snapshot) {
                  final rawList = snapshot.data ?? [];
                  final messages = SpaceChatService.deduplicateSpaceMessages(
                    rawList.where((m) => m.content.trim().isNotEmpty).toList(),
                  );

                  if (messages.isEmpty) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Center(
                        child: SettleSmartMascotLoader(
                          size: 100,
                          background: isDark ? SettleSmartLoaderBackground.dark : SettleSmartLoaderBackground.light,
                        ),
                      );
                    }
                    return _buildEmptyState(isDark);
                  }

                  WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.only(top: 10, bottom: 12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final showDateHeader = index == 0 ||
                          !_isSameDay(messages[index - 1].createdAt, message.createdAt);

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (showDateHeader)
                            _buildDateHeader(_formatDateHeader(message.createdAt), isDark),
                          _buildMessageItem(message, isDark),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            // Bottom Message Input Bar (WhatsApp style)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                        ),
                        child: TextField(
                          controller: _controller,
                          maxLines: 4,
                          minLines: 1,
                          textCapitalization: TextCapitalization.sentences,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          decoration: InputDecoration(
                            hintText: isPersonal ? 'Write a note...' : 'Message ${widget.household.name}...',
                            hintStyle: TextStyle(
                              color: isDark ? Colors.white38 : Colors.black38,
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            fillColor: Colors.transparent,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF059669), Color(0xFF10B981)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: Icon(
                          Icons.send_rounded,
                          color: Colors.white.withValues(alpha: _isSending ? 0.65 : 1.0),
                          size: 20,
                        ),
                        onPressed: _isSending ? null : _sendMessage,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
