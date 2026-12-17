import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Persists whether a newly signed-up account must complete SettleSmart Pro
/// plan selection (Monthly or Yearly 7-day free trial) before accessing the app.
class PlanSelectionGateService {
  static const String _boxName = 'settings_box';
  static const String _statusKeyPrefix = 'plan_selection_status_';
  static const String _planKeyPrefix = 'plan_selection_selected_plan_';
  static const String _pendingEmailsKey = 'plan_selection_pending_emails';
  static const String _statusPending = 'pending';
  static const String _statusCompleted = 'completed';

  static final ValueNotifier<int> _changeNotifier = ValueNotifier<int>(0);

  /// Listenable triggered whenever any account's pending/completed gate changes.
  static ValueListenable<int> get listenable => _changeNotifier;

  static Box<dynamic>? get _box =>
      Hive.isBoxOpen(_boxName) ? Hive.box<dynamic>(_boxName) : null;

  static void _notify() {
    _changeNotifier.value = _changeNotifier.value + 1;
  }

  /// Synchronous check used by [AppRouter] redirects on startup and navigation.
  static bool isPendingForUser(String uid) {
    if (uid.isEmpty || uid == 'guest_user') return false;
    final box = _box;
    if (box == null) return false;
    return box.get('$_statusKeyPrefix$uid') == _statusPending;
  }

  /// Whether [uid] has explicitly finished selecting a plan (or restored Pro).
  static bool isCompletedForUser(String uid) {
    if (uid.isEmpty || uid == 'guest_user') return false;
    final box = _box;
    if (box == null) return false;
    return box.get('$_statusKeyPrefix$uid') == _statusCompleted;
  }

  /// Returns the last recorded plan identifier (`yearly`, `monthly`, etc.) if any.
  static String? selectedPlanForUser(String uid) {
    if (uid.isEmpty) return null;
    final raw = _box?.get('$_planKeyPrefix$uid');
    return raw?.toString();
  }

  /// Records a pending email signup before a Supabase session is active
  /// (for example when email confirmation is required before first sign-in).
  static Future<void> markPendingEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return;
    final box = _box;
    if (box == null) return;

    final existing = _readPendingEmails(box);
    if (!existing.contains(normalized)) {
      await box.put(_pendingEmailsKey, [...existing, normalized]);
    }
  }

  /// Whether [email] was signed up via email and has not yet completed plan selection.
  static bool hasPendingEmail(String email) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    final box = _box;
    if (box == null) return false;
    return _readPendingEmails(box).contains(normalized);
  }

  static List<String> _readPendingEmails(Box<dynamic> box) {
    final raw = box.get(_pendingEmailsKey);
    if (raw is! List) return const [];
    return raw.map((e) => e.toString().trim().toLowerCase()).toList();
  }

  static Future<void> _removePendingEmail(String? email) async {
    if (email == null || email.trim().isEmpty) return;
    final normalized = email.trim().toLowerCase();
    final box = _box;
    if (box == null) return;
    final existing = _readPendingEmails(box);
    if (!existing.contains(normalized)) return;
    await box.put(
      _pendingEmailsKey,
      existing.where((e) => e != normalized).toList(),
    );
  }

  /// Evaluates whether an authenticated Supabase user still owes mandatory
  /// post-signup plan selection, combining Hive local state, server metadata,
  /// pending email tracking, and brand-new OAuth account timestamps.
  static bool shouldRequirePlanSelection({
    required String uid,
    String? email,
    Map<String, dynamic>? userMetadata,
    DateTime? createdAt,
    DateTime? lastSignInAt,
    DateTime? now,
    bool isExplicitSignUp = false,
    Duration newOAuthWindow = const Duration(seconds: 30),
  }) {
    if (uid.isEmpty || uid == 'guest_user') return false;
    if (isCompletedForUser(uid)) return false;

    final serverFlag = userMetadata?['plan_selected'];
    if (serverFlag == true) return false;

    if (isPendingForUser(uid)) return true;
    if (serverFlag == false) return true;
    if (isExplicitSignUp) return true;
    if (email != null && hasPendingEmail(email)) return true;

    // Brand-new OAuth (Google / Apple) signups have createdAt and lastSignInAt
    // created within seconds of each other by Supabase Auth.
    if (createdAt != null && lastSignInAt != null) {
      return lastSignInAt.toUtc().difference(createdAt.toUtc()).abs() <=
          newOAuthWindow;
    }
    if (createdAt != null) {
      final referenceNow = (now ?? DateTime.now()).toUtc();
      return referenceNow.difference(createdAt.toUtc()).abs() <=
          const Duration(minutes: 2);
    }

    return false;
  }

  /// Marks [uid] as requiring mandatory plan selection locally (and best-effort
  /// in Supabase Auth user metadata).
  static Future<void> markPending(
    String uid, {
    String? email,
    SupabaseClient? supabaseClient,
    bool syncRemoteMetadata = true,
  }) async {
    if (uid.isEmpty || uid == 'guest_user') return;
    final box = _box;
    final wasPending = isPendingForUser(uid);
    if (box != null && !isCompletedForUser(uid)) {
      await box.put('$_statusKeyPrefix$uid', _statusPending);
    }
    if (email != null && email.trim().isNotEmpty) {
      await markPendingEmail(email);
    }
    if (!wasPending) {
      _notify();
    }

    if (syncRemoteMetadata && supabaseClient != null) {
      final current = supabaseClient.auth.currentUser;
      if (current != null &&
          current.id == uid &&
          current.userMetadata?['plan_selected'] != false &&
          current.userMetadata?['plan_selected'] != true) {
        unawaited(_updateRemotePlanSelected(supabaseClient, false));
      }
    }
  }

  /// Marks [uid] as having completed mandatory plan selection locally and in
  /// Supabase Auth user metadata so subsequent launches proceed straight into
  /// the app.
  static Future<void> markCompleted(
    String uid, {
    String? email,
    String? planId,
    SupabaseClient? supabaseClient,
  }) async {
    if (uid.isEmpty || uid == 'guest_user') return;
    final box = _box;
    if (box != null) {
      await box.put('$_statusKeyPrefix$uid', _statusCompleted);
      if (planId != null && planId.isNotEmpty) {
        await box.put('$_planKeyPrefix$uid', planId);
      }
    }
    await _removePendingEmail(email);
    _notify();

    if (supabaseClient != null) {
      final current = supabaseClient.auth.currentUser;
      if (current != null && current.id == uid) {
        unawaited(
          _updateRemotePlanSelected(
            supabaseClient,
            true,
            planId: planId,
          ),
        );
      }
    }
  }

  /// Clears stored plan-selection flags for [uid] when an account is deleted.
  static Future<void> clearForUser(String uid, {String? email}) async {
    final box = _box;
    if (box != null && uid.isNotEmpty) {
      await box.delete('$_statusKeyPrefix$uid');
      await box.delete('$_planKeyPrefix$uid');
    }
    await _removePendingEmail(email);
    _notify();
  }

  /// Synchronizes gate state directly from a freshly authenticated Supabase
  /// [user] BEFORE [AuthBloc] emits [Authenticated].
  static Future<void> syncFromSupabaseUser(
    User user, {
    bool isExplicitSignUp = false,
    SupabaseClient? supabaseClient,
  }) async {
    final uid = user.id;
    final metadata = user.userMetadata;

    if (!isCompletedForUser(uid) && metadata?['plan_selected'] == true) {
      await markCompleted(
        uid,
        email: user.email,
        planId: metadata?['selected_plan']?.toString(),
      );
      return;
    }

    final createdAt = DateTime.tryParse(user.createdAt);
    final lastSignInAt = user.lastSignInAt != null
        ? DateTime.tryParse(user.lastSignInAt!)
        : null;

    final shouldRequire = shouldRequirePlanSelection(
      uid: uid,
      email: user.email,
      userMetadata: metadata,
      createdAt: createdAt,
      lastSignInAt: lastSignInAt,
      isExplicitSignUp: isExplicitSignUp,
    );

    if (shouldRequire) {
      await markPending(
        uid,
        email: user.email,
        supabaseClient: supabaseClient,
      );
    }
  }

  static Future<void> _updateRemotePlanSelected(
    SupabaseClient client,
    bool value, {
    String? planId,
  }) async {
    try {
      await client.auth.updateUser(
        UserAttributes(
          data: {
            'plan_selected': value,
            if (planId != null && planId.isNotEmpty) 'selected_plan': planId,
          },
        ),
      );
    } catch (_) {
      // Offline or session changes will reconcile on next sync.
    }
  }
}
