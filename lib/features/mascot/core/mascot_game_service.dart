import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/models/mascot_enums.dart';
import '../domain/models/mascot_outfit.dart';
import 'mascot_session_manager.dart';
import 'mascot_settings_service.dart';
import 'mascot_streak_service.dart';

/// Central state & persistence management for mascot coins and mini-game high scores.
/// Guarantees that coins, games scores, and streak rewards persist locally in Hive
/// and sync to the user's Supabase cloud profile so reinstalling the app or signing
/// out and signing back in never loses progress.
class MascotGameService {
  MascotGameService._();

  static const String _boxKey = 'settings_box';
  static const String _coinsKey = 'mascot_coins_total';
  static const String _coinCatchBestKey = 'mascot_best_coin_catch';
  static const String _padMemoryBestKey = 'mascot_best_pad_memory';
  static const String _streakCoinsGrantedKey = 'mascot_streak_coins_granted_day';
  static const String _unlockedItemsKey = 'mascot_unlocked_items';

  static const List<String> defaultUnlockedItems = [
    'none',
    // Hats
    'party',
    'cow',
    'bean',
    'night',
    'chef',
    'santa',
    'witch',
    'topHat',
    'beanie',
    'eid',
    // Face
    'round',
    'sun',
    'd3',
    'must',
    'grou',
    'cat',
    'patch',
    'shades',
    // Outfits
    'scarf',
    'hood',
    'apron',
    'life',
    'winterScarf',
    'pumpkin',
    'ramadan',
    'national',
  ];

  static final ValueNotifier<int> coinsNotifier =
      ValueNotifier<int>(_readInt(_coinsKey, 0));
  static final ValueNotifier<int> coinCatchBestNotifier =
      ValueNotifier<int>(_readInt(_coinCatchBestKey, 0));
  static final ValueNotifier<int> padMemoryBestNotifier =
      ValueNotifier<int>(_readInt(_padMemoryBestKey, 0));
  static final ValueNotifier<List<String>> unlockedItemsNotifier =
      ValueNotifier<List<String>>(_readUnlockedItems());

  static int get coins => coinsNotifier.value;
  static int get bestCoinCatch => coinCatchBestNotifier.value;
  static int get bestPadMemory => padMemoryBestNotifier.value;
  static List<String> get unlockedItems => unlockedItemsNotifier.value;

  static bool _isInitialized = false;

  /// Initializes the service, backfills streak rewards, and listens to Supabase Auth.
  static Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    // 1. Initial reload from Hive
    _loadFromHive();

    // 2. Initial cloud sync if user is signed in
    await syncWithCloud();

    // 3. Listen to Auth state changes (sign-in, token refresh, account switch)
    try {
      Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        if (data.event == AuthChangeEvent.signedOut) {
          MascotSessionManager.activateGuestSync();
        } else if (data.event == AuthChangeEvent.signedIn ||
            data.event == AuthChangeEvent.tokenRefreshed ||
            data.event == AuthChangeEvent.userUpdated) {
          final uid = data.session?.user.id;
          if (uid != null && uid.isNotEmpty) {
            MascotSessionManager.activateUserSync(uid);
          }
          syncWithCloud();
        }
      });
    } catch (_) {}
  }

  static String _scopedKey(String key) => MascotSessionManager.scopedKey(key);

  static void reloadFromStorage() {
    _loadFromHive();
  }

  static void resetForGuest() {
    coinsNotifier.value = 0;
    coinCatchBestNotifier.value = 0;
    padMemoryBestNotifier.value = 0;
    unlockedItemsNotifier.value = List<String>.from(defaultUnlockedItems);
  }

  static void _loadFromHive() {
    if (MascotSessionManager.isGuestMode) {
      resetForGuest();
      return;
    }
    coinsNotifier.value = _readInt(_coinsKey, 0);
    coinCatchBestNotifier.value = _readInt(_coinCatchBestKey, 0);
    padMemoryBestNotifier.value = _readInt(_padMemoryBestKey, 0);
    unlockedItemsNotifier.value = _readUnlockedItems();
  }

  static List<String> _readUnlockedItems() {
    if (MascotSessionManager.isGuestMode) {
      return List<String>.from(defaultUnlockedItems);
    }
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(_scopedKey(_unlockedItemsKey));
        if (val is List) {
          final items = val.map((e) => e.toString()).toSet();
          items.addAll(defaultUnlockedItems);
          return items.toList();
        }
      }
    } catch (_) {}
    return List<String>.from(defaultUnlockedItems);
  }

  /// Unlocks an accessory item (such as 'crown') and syncs locally and to cloud.
  static Future<void> unlockItem(String id) async {
    if (id.isEmpty || MascotSessionManager.isGuestMode) return;
    final current = List<String>.from(unlockedItemsNotifier.value);
    if (!current.contains(id)) {
      current.add(id);
      unlockedItemsNotifier.value = current;
      try {
        if (Hive.isBoxOpen(_boxKey)) {
          final box = Hive.box<dynamic>(_boxKey);
          await box.put(_scopedKey(_unlockedItemsKey), current);
        }
      } catch (_) {}
      _pushToCloud();
    }
  }

  /// Checks if an accessory is currently unlocked for the user.
  static bool isItemUnlocked(String id, {int? currentStreak}) {
    if (defaultUnlockedItems.contains(id)) return true;
    final streak = currentStreak ?? 0;

    // Check head accessories
    final head = HeadAccessory.fromId(id);
    if (head != HeadAccessory.none) {
      if (head.requiredStreak == 0) return true;
      if (streak >= head.requiredStreak) return true;
    }

    // Check face accessories
    final face = FaceAccessory.fromId(id);
    if (face != FaceAccessory.none) {
      if (face.requiredStreak == 0) return true;
      if (streak >= face.requiredStreak) return true;
    }

    // Check body outfits
    final outfit = BodyOutfit.fromId(id);
    if (outfit != BodyOutfit.none) {
      if (outfit.requiredStreak == 0) return true;
      if (streak >= outfit.requiredStreak) return true;
    }

    // Legacy backwards compatibility check
    if (id == 'hat' && streak >= 3) return true;
    if (id == 'shades' && streak >= 7) return true;

    return unlockedItemsNotifier.value.contains(id);
  }

  static int _readInt(String key, int defaultValue) {
    if (MascotSessionManager.isGuestMode) return defaultValue;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        final val = box.get(_scopedKey(key));
        if (val is int) return val;
        if (val is num) return val.toInt();
      }
    } catch (_) {}
    return defaultValue;
  }

  static Future<void> _persistInt(String key, int value) async {
    if (MascotSessionManager.isGuestMode) return;
    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        await box.put(_scopedKey(key), value);
      }
    } catch (_) {}
  }

  /// Adds coins to the user balance and syncs locally and to cloud.
  static Future<void> addCoins(int count) async {
    if (count <= 0 || MascotSessionManager.isGuestMode) return;
    final newTotal = coinsNotifier.value + count;
    coinsNotifier.value = newTotal;
    await _persistInt(_coinsKey, newTotal);
    _pushToCloud();
  }

  /// Updates and persists the best score for Coin Catch.
  static Future<bool> updateCoinCatchScore(int score) async {
    if (MascotSessionManager.isGuestMode) return false;
    if (score > coinCatchBestNotifier.value) {
      coinCatchBestNotifier.value = score;
      await _persistInt(_coinCatchBestKey, score);
      _pushToCloud();
      return true;
    }
    return false;
  }

  /// Updates and persists the best level for Pad Memory.
  static Future<bool> updatePadMemoryScore(int level) async {
    if (MascotSessionManager.isGuestMode) return false;
    if (level > padMemoryBestNotifier.value) {
      padMemoryBestNotifier.value = level;
      await _persistInt(_padMemoryBestKey, level);
      _pushToCloud();
      return true;
    }
    return false;
  }

  /// Checks and awards daily streak coins based on the user's active streak.
  /// 50 coins per day of streak + milestone bonuses (Day 3: +50, Day 7: +100).
  static Future<int> checkAndAwardStreakCoins(int currentStreak) async {
    if (currentStreak <= 0 || MascotSessionManager.isGuestMode) return 0;

    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    String? lastGrantedDay;

    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        lastGrantedDay = box.get(_scopedKey(_streakCoinsGrantedKey)) as String?;
      }
    } catch (_) {}

    // If coins were already granted for today, avoid duplicate reward
    if (lastGrantedDay == todayKey) return 0;

    // Calculate reward
    int coinsToAward = 50;
    if (currentStreak == 3) coinsToAward += 50; // Day 3 milestone bonus
    if (currentStreak == 7) coinsToAward += 100; // Day 7 milestone bonus

    // If user has an existing streak of multiple days but 0 coins, backfill full streak
    if (coinsNotifier.value == 0 && currentStreak > 1) {
      coinsToAward = currentStreak * 50;
      if (currentStreak >= 3) coinsToAward += 50;
      if (currentStreak >= 7) coinsToAward += 100;
    }

    await addCoins(coinsToAward);

    try {
      if (Hive.isBoxOpen(_boxKey)) {
        final box = Hive.box<dynamic>(_boxKey);
        await box.put(_scopedKey(_streakCoinsGrantedKey), todayKey);
      }
    } catch (_) {}

    return coinsToAward;
  }

  static void pushCloudState() {
    _pushToCloud();
  }

  /// Synchronizes local state with Supabase cloud user metadata.
  static Future<void> syncWithCloud() async {
    if (MascotSessionManager.isGuestMode) return;
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return;

      final meta = user.userMetadata ?? {};

      final cloudCoins = (meta['mascot_coins'] as num?)?.toInt() ?? 0;
      final cloudCoinCatch = (meta['mascot_best_coin_catch'] as num?)?.toInt() ?? 0;
      final cloudPadMemory = (meta['mascot_best_pad_memory'] as num?)?.toInt() ?? 0;

      final localCoins = coinsNotifier.value;
      final localCoinCatch = coinCatchBestNotifier.value;
      final localPadMemory = padMemoryBestNotifier.value;

      final resolvedCoins = max(localCoins, cloudCoins);
      final resolvedCoinCatch = max(localCoinCatch, cloudCoinCatch);
      final resolvedPadMemory = max(localPadMemory, cloudPadMemory);

      bool changed = false;

      if (resolvedCoins != localCoins) {
        coinsNotifier.value = resolvedCoins;
        await _persistInt(_coinsKey, resolvedCoins);
        changed = true;
      }

      if (resolvedCoinCatch != localCoinCatch) {
        coinCatchBestNotifier.value = resolvedCoinCatch;
        await _persistInt(_coinCatchBestKey, resolvedCoinCatch);
        changed = true;
      }

      if (resolvedPadMemory != localPadMemory) {
        padMemoryBestNotifier.value = resolvedPadMemory;
        await _persistInt(_padMemoryBestKey, resolvedPadMemory);
        changed = true;
      }

      final cloudUnlocked = (meta['mascot_unlocked_items'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];
      final currentList = unlockedItemsNotifier.value;
      final mergedSet = {...currentList, ...cloudUnlocked, ...defaultUnlockedItems};
      if (mergedSet.length != currentList.length) {
        unlockedItemsNotifier.value = mergedSet.toList();
        try {
          if (Hive.isBoxOpen(_boxKey)) {
            final box = Hive.box<dynamic>(_boxKey);
            await box.put(_scopedKey(_unlockedItemsKey), mergedSet.toList());
          }
        } catch (_) {}
        changed = true;
      }

      // Restore or push outfit & name
      final rawCloudOutfit = meta['mascot_outfit'];
      MascotOutfit? cloudOutfit;
      if (rawCloudOutfit is Map) {
        try {
          cloudOutfit = MascotOutfit.fromJson(
            Map<String, dynamic>.from(rawCloudOutfit),
          );
        } catch (_) {}
      }
      if (!MascotSettingsService.hasLocalOutfitForActiveUser() &&
          cloudOutfit != null) {
        await MascotSettingsService.setOutfit(cloudOutfit, syncCloud: false);
      } else if (MascotSettingsService.hasLocalOutfitForActiveUser() &&
          (cloudOutfit == null || cloudOutfit != MascotSettingsService.outfit)) {
        changed = true;
      }

      final cloudName = meta['mascot_name'];
      if (!MascotSettingsService.hasLocalNameForActiveUser() &&
          cloudName is String &&
          cloudName.trim().isNotEmpty) {
        await MascotSettingsService.setName(cloudName, syncCloud: false);
      } else if (MascotSettingsService.hasLocalNameForActiveUser() &&
          cloudName != MascotSettingsService.name) {
        changed = true;
      }

      // Merge streak across cloud & local user namespace
      final cloudStreak = (meta['mascot_streak_days'] as num?)?.toInt() ?? 1;
      final cloudLastDay = meta['mascot_last_interacted_day'] as String?;
      final localStreak = MascotStreakService.streak;
      final resolvedStreak = max(localStreak, cloudStreak);
      if (resolvedStreak != localStreak) {
        await MascotStreakService.setStreak(
          resolvedStreak,
          lastDay: cloudLastDay,
          awardCoins: false,
        );
      } else if (resolvedStreak > cloudStreak) {
        changed = true;
      }

      // If local had newer scores, outfit, name, streak or unlocks, push to cloud
      if (localCoins > cloudCoins ||
          localCoinCatch > cloudCoinCatch ||
          localPadMemory > cloudPadMemory ||
          changed) {
        await client.auth.updateUser(
          UserAttributes(
            data: {
              'mascot_coins': resolvedCoins,
              'mascot_best_coin_catch': resolvedCoinCatch,
              'mascot_best_pad_memory': resolvedPadMemory,
              'mascot_unlocked_items': unlockedItemsNotifier.value,
              'mascot_outfit': MascotSettingsService.outfit.toJson(),
              'mascot_name': MascotSettingsService.name,
              'mascot_streak_days': MascotStreakService.streak,
              if (MascotStreakService.lastInteractedDay != null)
                'mascot_last_interacted_day': MascotStreakService.lastInteractedDay,
            },
          ),
        );
      }
    } catch (_) {}
  }

  static void _pushToCloud() {
    if (MascotSessionManager.isGuestMode) return;
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;

      client.auth.updateUser(
        UserAttributes(
          data: {
            'mascot_coins': coinsNotifier.value,
            'mascot_best_coin_catch': coinCatchBestNotifier.value,
            'mascot_best_pad_memory': padMemoryBestNotifier.value,
            'mascot_unlocked_items': unlockedItemsNotifier.value,
            'mascot_outfit': MascotSettingsService.outfit.toJson(),
            'mascot_name': MascotSettingsService.name,
            'mascot_streak_days': MascotStreakService.streak,
            if (MascotStreakService.lastInteractedDay != null)
              'mascot_last_interacted_day': MascotStreakService.lastInteractedDay,
          },
        ),
      ).ignore();
    } catch (_) {}
  }
}
