import 'dart:async';
import 'package:flutter/material.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/widgets/offline_notice_bottom_sheet.dart';

class OfflineGuard {
  /// Checks whether the device has an active internet connection.
  /// If offline, displays [OfflineNoticeBottomSheet] and returns false.
  /// If online, returns true.
  static Future<bool> check(
    BuildContext context, {
    String? featureName,
  }) async {
    final online = !NetworkInfoService.lastKnownOnline
        ? false
        : await NetworkInfoService.isOnline();
    if (!online) {
      if (context.mounted) {
        await OfflineNoticeBottomSheet.show(context, featureName: featureName);
      }
      return false;
    }
    return true;
  }

  /// Runs [action] only if the device is connected to the internet.
  /// If offline, shows the [OfflineNoticeBottomSheet] informing the user.
  static Future<void> run(
    BuildContext context, {
    required FutureOr<void> Function() action,
    String? featureName,
  }) async {
    final canProceed = await check(context, featureName: featureName);
    if (canProceed) {
      await action();
    }
  }

  /// Fast check of last known status without waiting for network ping.
  static bool get isOnlineFast => NetworkInfoService.lastKnownOnline;
}
