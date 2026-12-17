import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_ce/hive.dart';
import 'package:homehq/features/chat/services/space_chat_service.dart';
import 'package:homehq/core/services/notification_preferences_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    debugPrint('[FCM] Background message received: ${message.messageId}');
    // If the message has no system notification payload (data-only message), display a local heads-up notification
    if (message.notification == null && (message.data.containsKey('title') || message.data.containsKey('body'))) {
      final localNotifications = FlutterLocalNotificationsPlugin();
      const androidInit = AndroidInitializationSettings('@drawable/ic_notification');
      const iosInit = DarwinInitializationSettings();
      const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);
      await localNotifications.initialize(settings: initSettings);

      const androidDetails = AndroidNotificationDetails(
        'homehq_channel_id',
        'SettleSmart Notifications',
        channelDescription: 'Important notifications, settlements, space invites, chat messages, and updates',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@drawable/ic_notification_large'),
      );
      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(android: androidDetails, iOS: iosDetails);

      await localNotifications.show(
        id: (message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString()).hashCode,
        title: message.data['title']?.toString() ?? 'SettleSmart',
        body: message.data['body']?.toString() ?? '',
        notificationDetails: details,
      );
    }
  } catch (e) {
    debugPrint('[FCM Background Handler Error]: $e');
  }
}

class FirebaseMessagingService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  
  static final Set<String> _recentNotifKeys = {};
  static final Map<String, String> _profileNameCache = {};
  static final Map<String, String> _spaceNameCache = {};

  static StreamSubscription<AuthState>? _authSubscription;
  static RealtimeChannel? _settlementsChannel;
  static RealtimeChannel? _invitesChannel;
  static RealtimeChannel? _messagesChannel;
  static RealtimeChannel? _spaceMessagesChannel;

  static const AndroidNotificationDetails _defaultAndroidDetails = AndroidNotificationDetails(
    'homehq_channel_id',
    'SettleSmart Notifications',
    channelDescription: 'Important notifications, settlements, space invites, chat messages, and updates',
    importance: Importance.max,
    priority: Priority.high,
    playSound: true,
    enableVibration: true,
    icon: '@drawable/ic_notification',
    largeIcon: DrawableResourceAndroidBitmap('@drawable/ic_notification_large'),
  );

  static bool _shouldThrottle(String key) {
    if (_recentNotifKeys.contains(key)) return true;
    _recentNotifKeys.add(key);
    Future.delayed(const Duration(seconds: 4), () {
      _recentNotifKeys.remove(key);
    });
    return false;
  }

  static Future<String> _resolveProfileDisplayName(String userId) async {
    if (userId.isEmpty) return 'Friend';
    if (_profileNameCache.containsKey(userId)) {
      return _profileNameCache[userId]!;
    }
    try {
      final client = Supabase.instance.client;
      final res = await client
          .from('profiles')
          .select('display_name')
          .eq('id', userId)
          .maybeSingle();
      final name = res?['display_name']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        _profileNameCache[userId] = name;
        return name;
      }
    } catch (_) {}
    return 'Friend';
  }

  static Future<String> _resolveSpaceName(String householdId) async {
    if (householdId.isEmpty) return 'Space';
    if (_spaceNameCache.containsKey(householdId)) {
      return _spaceNameCache[householdId]!;
    }
    try {
      final client = Supabase.instance.client;
      final res = await client
          .from('households')
          .select('name')
          .eq('id', householdId)
          .maybeSingle();
      final name = res?['name']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        _spaceNameCache[householdId] = name;
        return name;
      }
    } catch (_) {}
    return 'Space';
  }

  static Future<bool> _isUserMemberOfSpace(String householdId, String userId) async {
    if (householdId.isEmpty || userId.isEmpty) return false;
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_households_$userId') ?? box.get('cached_households');
        if (raw is List) {
          final isCachedMember = raw.any((item) {
            if (item is Map) {
              final id = item['id']?.toString() ?? item['household_id']?.toString();
              return id == householdId;
            }
            return false;
          });
          if (isCachedMember) return true;
        }
      }
    } catch (_) {}

    try {
      final res = await Supabase.instance.client
          .from('household_members')
          .select('role, user_id')
          .eq('household_id', householdId)
          .eq('user_id', userId)
          .maybeSingle();
      return res != null;
    } catch (_) {
      return false;
    }
  }

  static Future<void> init() async {
    try {
      // 1. Register top-level background handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // 2. Request Notification Permission
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      // 3. Set Foreground Presentation Options
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 4. Initialize Local Notifications
      const androidInit = AndroidInitializationSettings('@drawable/ic_notification');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);
      await _localNotifications.initialize(settings: initSettings);

      // 5. Explicitly create High-Importance Notification Channel for Android
      final androidImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        const channel = AndroidNotificationChannel(
          'homehq_channel_id',
          'SettleSmart Notifications',
          description: 'Important notifications, settlements, space invites, chat messages, and updates',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        );
        await androidImplementation.createNotificationChannel(channel);
        try {
          await androidImplementation.requestNotificationsPermission();
        } catch (_) {}
      }

      // 6. Get FCM Token & Save
      final token = await _messaging.getToken();
      if (token != null) {
        saveTokenToFirestore(token);
      }

      // Listen to token refreshes
      _messaging.onTokenRefresh.listen(saveTokenToFirestore);

      // 7. Handle Foreground FCM Messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        _showLocalNotification(message);
      });

      // 8. Auth State Listener to bind Supabase Realtime listeners dynamically
      _authSubscription?.cancel();
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        final userId = data.session?.user.id;
        if (userId != null) {
          _listenToSupabaseRealtime(userId);
          _messaging.getToken().then((tok) {
            if (tok != null) saveTokenToFirestore(tok);
          });
        } else {
          _unsubscribeSupabaseRealtime();
        }
      });

      final currentUserId = Supabase.instance.client.auth.currentUser?.id;
      if (currentUserId != null) {
        _listenToSupabaseRealtime(currentUserId);
      }
    } catch (e) {
      debugPrint('[FirebaseMessagingService] Initialization error: $e');
    }
  }

  static void _unsubscribeSupabaseRealtime() {
    final client = Supabase.instance.client;
    if (_settlementsChannel != null) {
      client.removeChannel(_settlementsChannel!);
      _settlementsChannel = null;
    }
    if (_invitesChannel != null) {
      client.removeChannel(_invitesChannel!);
      _invitesChannel = null;
    }
    if (_messagesChannel != null) {
      client.removeChannel(_messagesChannel!);
      _messagesChannel = null;
    }
    if (_spaceMessagesChannel != null) {
      client.removeChannel(_spaceMessagesChannel!);
      _spaceMessagesChannel = null;
    }
  }

  static void _listenToSupabaseRealtime(String userId) {
    _unsubscribeSupabaseRealtime();

    final client = Supabase.instance.client;

    // A. Settlement requests listener
    _settlementsChannel = client
        .channel('public:settlement_requests:realtime:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'settlement_requests',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'receiver_id', value: userId),
          callback: (payload) {
            if (!NotificationPreferencesService.canShowPaymentRequest) return;
            final record = payload.newRecord;
            final recordId = record['id']?.toString() ?? '';
            final amount = record['amount']?.toString() ?? '0';
            _showLocalCustomNotification(
              title: 'Settlement Request 🤝',
              body: 'You received a settlement request for PKR $amount',
              dedupeKey: 'settle_$recordId',
            );
          },
        )
        .subscribe();

    // B. Space invites listener
    _invitesChannel = client
        .channel('public:household_invites:realtime:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'household_invites',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'invited_user', value: userId),
          callback: (payload) {
            if (!NotificationPreferencesService.canShowSpaceInvite) return;
            final record = payload.newRecord;
            if (record['status'] == 'pending') {
              final recordId = record['id']?.toString() ?? '';
              _showLocalCustomNotification(
                title: 'New Space Invitation ✉️',
                body: 'You were invited to join a space!',
                dedupeKey: 'invite_$recordId',
              );
            }
          },
        )
        .subscribe();

    // C. Direct friend messages listener
    // Shows the friend's actual name in the title
    _messagesChannel = client
        .channel('public:messages:realtime:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'receiver_id', value: userId),
          callback: (payload) async {
            if (!NotificationPreferencesService.canShowSpaceMessage) return;
            final record = payload.newRecord;
            final recordId = record['id']?.toString() ?? '';
            final senderId = record['sender_id']?.toString() ?? '';
            final content = record['content']?.toString() ?? 'You received a new message';

            final senderName = await _resolveProfileDisplayName(senderId);

            await _showLocalCustomNotification(
              title: senderName,
              body: content,
              dedupeKey: 'msg_$recordId',
            );
          },
        )
        .subscribe();

    // D. Space messages listener
    // Shows space name in title, and prefixes friend's name in body: "<Friend Name>: <Message>"
    _spaceMessagesChannel = client
        .channel('public:space_messages:realtime:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'space_messages',
          callback: (payload) async {
            if (!NotificationPreferencesService.canShowSpaceMessage) return;
            final record = payload.newRecord;
            final senderId = record['sender_id']?.toString() ?? '';
            if (senderId == userId) return; // Do not notify yourself

            final recordId = record['id']?.toString() ?? '';
            final householdId = record['household_id']?.toString() ?? '';
            final content = record['content']?.toString() ?? 'New space message';

            final isMember = await _isUserMemberOfSpace(householdId, userId);
            if (!isMember) return;

            final senderName = await _resolveProfileDisplayName(senderId);
            final spaceName = await _resolveSpaceName(householdId);

            try {
              SpaceChatService.instance.handleIncomingRemoteMessage({
                ...record,
                'sender_name': senderName,
              });
            } catch (_) {}

            await _showLocalCustomNotification(
              title: spaceName,
              body: '$senderName: $content',
              dedupeKey: 'space_msg_$recordId',
            );
          },
        )
        .subscribe();
  }

  static Future<void> _showLocalCustomNotification({
    required String title,
    required String body,
    String? dedupeKey,
  }) async {
    if (!NotificationPreferencesService.masterEnabled) return;
    final key = dedupeKey ?? '$title:$body';
    if (_shouldThrottle(key)) return;

    const iosDetails = DarwinNotificationDetails(
      presentSound: true,
      presentAlert: true,
      presentBadge: true,
    );
    const details = NotificationDetails(android: _defaultAndroidDetails, iOS: iosDetails);

    await _localNotifications.show(
      id: key.hashCode,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  static Future<void> saveTokenToFirestore(String token) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;

      final profile = await client.from('profiles').select('fcm_tokens').eq('id', userId).maybeSingle();
      if (profile == null) return;
      final tokens = List<String>.from((profile['fcm_tokens'] as Iterable?) ?? []);
      
      if (!tokens.contains(token)) {
        tokens.add(token);
        await client.from('profiles').update({'fcm_tokens': tokens}).eq('id', userId);
      }
    } catch (e) {
      debugPrint('[FCM] Failed to save FCM token: $e');
    }
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    if (!NotificationPreferencesService.masterEnabled) return;
    final notification = message.notification;
    String title = notification?.title ?? message.data['title']?.toString() ?? 'SettleSmart';
    String body = notification?.body ?? message.data['body']?.toString() ?? '';
    final type = message.data['type']?.toString();

    // Ensure direct chat notification displays friend's name
    if (type == 'direct_chat' && (title == 'New Message' || title == 'New Message 💬' || title.isEmpty)) {
      final senderId = message.data['sender_id']?.toString() ?? '';
      if (senderId.isNotEmpty) {
        title = await _resolveProfileDisplayName(senderId);
      }
    } else if (type == 'space_chat') {
      final householdId = message.data['household_id']?.toString() ?? '';
      final senderId = message.data['sender_id']?.toString() ?? '';
      if (title.contains('•') || title.isEmpty || title == 'Space Message' || title == 'Space Message 💬') {
        final spaceName = await _resolveSpaceName(householdId);
        title = spaceName;
      }
      if (senderId.isNotEmpty && !body.contains(':')) {
        final senderName = await _resolveProfileDisplayName(senderId);
        body = '$senderName: $body';
      }
    }

    final dedupeKey = '${message.messageId ?? ""}_${title}_$body';
    if (_shouldThrottle(dedupeKey)) return;

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(android: _defaultAndroidDetails, iOS: iosDetails);

    await _localNotifications.show(
      id: dedupeKey.hashCode,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }
  
  static Future<void> showTestNotification() async {
    const androidDetails = AndroidNotificationDetails(
      'homehq_test_id',
      'Test Notifications',
      channelDescription: 'Test notifications for verification',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@drawable/ic_notification',
      largeIcon: DrawableResourceAndroidBitmap('@drawable/ic_notification_large'),
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);

    await _localNotifications.show(
      id: 0,
      title: 'Test Successful! 🔔',
      body: 'Your sound and pop-up notifications are perfectly set up for SettleSmart.',
      notificationDetails: details,
    );
  }
}
