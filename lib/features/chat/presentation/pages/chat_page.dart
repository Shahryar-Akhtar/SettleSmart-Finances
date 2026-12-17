import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/services/chat_service.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/features/chat/data/models/message_model.dart';
import 'package:homehq/core/utils/image_utils.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:homehq/features/friends/presentation/pages/friend_details_page.dart';
import 'package:intl/intl.dart';

class ChatPage extends StatefulWidget {
  final String friendId;
  final String friendName;
  final String? friendPhotoUrl;
  final String currentUserId;

  const ChatPage({
    super.key,
    required this.friendId,
    required this.friendName,
    required this.friendPhotoUrl,
    required this.currentUserId,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late Stream<List<MessageModel>> _messagesStream;
  bool _isSending = false;
  Timer? _presenceCheckTimer;

  @override
  void initState() {
    super.initState();
    _messagesStream = sl<ChatService>().watchMessages(widget.friendId);
    
    // Track user presence in real-time and verify friend status
    sl<ChatService>().initPresence(widget.currentUserId);
    unawaited(sl<ChatService>().checkIsUserOnline(widget.friendId));

    // Periodic check while chat is open to keep friend's status accurate
    _presenceCheckTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) {
        sl<ChatService>().checkIsUserOnline(widget.friendId);
      }
    });

    // Mark as read when entering
    sl<ChatService>().markAsRead(widget.friendId);
  }

  @override
  void dispose() {
    _presenceCheckTimer?.cancel();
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
    if (_isSending) return; // Strict guard against accidental double send
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    await HapticFeedback.selectionClick();
    setState(() => _isSending = true);
    _controller.clear();

    try {
      await sl<ChatService>().sendMessage(
        receiverId: widget.friendId,
        content: text,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e')),
        );
      }
    } finally {
      // Keep disabled briefly to prevent accidental double-send without ugly spinner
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
      return DateFormat('EEEE').format(date); // e.g. "Sunday"
    } else {
      return DateFormat('MMMM d, yyyy').format(date); // e.g. "October 10, 2026"
    }
  }

  Widget _buildDateHeader(String label, bool isDark) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.8) : Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.07),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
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

  Widget _buildMessageBubble(MessageModel message, bool isDark) {
    final isMe = message.senderId == widget.currentUserId;
    final time = DateFormat('h:mm a').format(message.createdAt);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          left: isMe ? 60 : 16,
          right: isMe ? 16 : 60,
          top: 3,
          bottom: 3,
        ),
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
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isMe ? 20 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 20),
          ),
          boxShadow: [
            BoxShadow(
              color: isMe
                  ? const Color(0xFF059669).withValues(alpha: 0.24)
                  : Colors.black.withValues(alpha: isDark ? 0.16 : 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(
            color: isMe
                ? Colors.white.withValues(alpha: 0.20)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06)),
            width: 0.8,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          runSpacing: 4,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 1),
              child: Text(
                message.content,
                style: TextStyle(
                  color: isMe
                      ? Colors.white
                      : (isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A)),
                  fontSize: 15.5,
                  height: 1.38,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: TextStyle(
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.75)
                        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.done_all_rounded,
                    size: 15,
                    color: message.isRead
                        ? const Color(0xFF6EE7B7)
                        : Colors.white.withValues(alpha: 0.65),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openFriendDetails() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => FriendDetailsPage(
          friendId: widget.friendId,
          friendName: widget.friendName,
          currentUserId: widget.currentUserId,
          friendPhotoUrl: widget.friendPhotoUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final backgroundColor = isDark ? const Color(0xFF0B111E) : const Color(0xFFF8FAFC);
    final appbarColor = isDark ? const Color(0xFF0F172A) : Colors.white;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: appbarColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 17,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ),
          ),
        ),
        titleSpacing: 8,
        title: ValueListenableBuilder<Set<String>>(
          valueListenable: sl<ChatService>().onlineUsers,
          builder: (context, onlineUsers, _) {
            final isOnline = onlineUsers.contains(widget.friendId);

            return InkWell(
              onTap: _openFriendDetails,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                AppColors.accentMint.withValues(alpha: 0.6),
                                const Color(0xFF3B82F6).withValues(alpha: 0.4),
                              ],
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 19,
                            backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                            backgroundImage: getAvatarProvider(widget.friendPhotoUrl),
                            child: widget.friendPhotoUrl == null || widget.friendPhotoUrl!.isEmpty
                                ? Text(
                                    widget.friendName.isNotEmpty ? widget.friendName[0].toUpperCase() : '?',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        if (isOnline)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: appbarColor,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.6),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.friendName,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                              letterSpacing: -0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            isOnline ? 'Online' : 'Offline',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isOnline ? FontWeight.w600 : FontWeight.w400,
                              color: isOnline
                                  ? AppColors.accentMint
                                  : (isDark ? Colors.white38 : Colors.black38),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        actions: const [], // Completely removed the top right button
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<MessageModel>>(
              stream: _messagesStream,
              initialData: sl<ChatService>().getCachedMessages(widget.friendId),
              builder: (context, snapshot) {
                final messages = snapshot.data ?? [];
                if (messages.isNotEmpty) {
                  final lastMsg = messages.last;
                  if (lastMsg.senderId == widget.friendId) {
                    final diff = DateTime.now().difference(lastMsg.createdAt).inMinutes;
                    if (diff < 3) {
                      sl<ChatService>().markUserOnlineLocally(widget.friendId);
                    }
                  }
                }
                
                if (messages.isEmpty) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: SettleSmartMascotLoader(
                        size: 100,
                        background: isDark ? SettleSmartLoaderBackground.dark : SettleSmartLoaderBackground.light,
                      ),
                    );
                  }
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 36),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: AppColors.accentMint.withValues(alpha: isDark ? 0.12 : 0.08),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.chat_bubble_outline_rounded, size: 44, color: AppColors.accentMint),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Say hello to ${widget.friendName}!',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Send a direct message to start catching up and splitting finances.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final showDateHeader = index == 0 ||
                        !_isSameDay(message.createdAt, messages[index - 1].createdAt);

                    if (showDateHeader) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildDateHeader(_formatDateHeader(message.createdAt), isDark),
                          _buildMessageBubble(message, isDark),
                        ],
                      );
                    }

                    return _buildMessageBubble(message, isDark);
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                        border: Border.all(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.10 : 0.07),
                          width: 1,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: TextField(
                          controller: _controller,
                          style: TextStyle(
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Type a message...',
                            hintStyle: TextStyle(
                              color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            fillColor: Colors.transparent,
                            contentPadding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          textCapitalization: TextCapitalization.sentences,
                          minLines: 1,
                          maxLines: 5,
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    margin: const EdgeInsets.only(bottom: 2),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF10B981),
                          Color(0xFF059669),
                        ],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF059669).withValues(alpha: 0.38),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.arrow_upward_rounded,
                        color: Colors.white.withValues(alpha: _isSending ? 0.65 : 1.0),
                        size: 22,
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
    );
  }
}
