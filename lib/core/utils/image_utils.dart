import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:homehq/core/events/app_events.dart';

class ImageUtils {
  static final Map<String, Uint8List> _memoryCache = {};

  /// Synchronously returns an ImageProvider if available offline, or initiates caching.
  static ImageProvider? getAvatarProvider(String? photoUrl) {
    if (photoUrl == null || photoUrl.trim().isEmpty) {
      return null;
    }
    final trimmed = photoUrl.trim();

    // 1. Base64 data URI (embedded image)
    if (trimmed.startsWith('data:image')) {
      try {
        final base64String = trimmed.split(',').last;
        final bytes = base64Decode(base64String);
        return MemoryImage(bytes);
      } catch (_) {
        return null;
      }
    }

    // 2. Local memory cache (fastest, 0ms)
    if (_memoryCache.containsKey(trimmed)) {
      return MemoryImage(_memoryCache[trimmed]!);
    }

    // 3. Persistent disk cache in Hive settings_box
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final key = 'avatar_cache_${trimmed.hashCode}';
        final cached = box.get(key);
        if (cached is List<int>) {
          final uint8 = Uint8List.fromList(cached);
          _memoryCache[trimmed] = uint8;
          return MemoryImage(uint8);
        } else if (cached is String && cached.isNotEmpty) {
          final uint8 = base64Decode(cached);
          _memoryCache[trimmed] = uint8;
          return MemoryImage(uint8);
        }
      }
    } catch (_) {}

    // 4. Remote web URL: initiate background caching and return NetworkImage
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      cacheAvatarUrl(trimmed);
      return NetworkImage(trimmed);
    }

    return null;
  }

  /// Downloads and caches the avatar image bytes in background into Hive settings_box
  static Future<void> cacheAvatarUrl(String url) async {
    if (!url.startsWith('http')) return;
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        final key = 'avatar_cache_${url.hashCode}';
        if (box.containsKey(key)) return;

        final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          final base64 = base64Encode(response.bodyBytes);
          await box.put(key, base64);
          _memoryCache[url] = response.bodyBytes;
          AppEventBus.emit(const AvatarUpdatedEvent());
        }
      }
    } catch (_) {}
  }
}

/// Global convenience function used across existing screens
ImageProvider? getAvatarProvider(String? photoUrl) => ImageUtils.getAvatarProvider(photoUrl);
