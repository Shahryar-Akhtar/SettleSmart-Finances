import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/plan_selection_gate_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('plan_gate_tests');
    Hive.init(tempDir.path);
    if (!Hive.isBoxOpen('settings_box')) {
      await Hive.openBox<dynamic>('settings_box');
    }
  });

  setUp(() async {
    await Hive.box<dynamic>('settings_box').clear();
  });

  group('PlanSelectionGateService', () {
    test('marks email signup user pending and preserves state across restarts until completed', () async {
      const uid = 'email-user-001';
      const email = 'NewUser@Example.com';

      await PlanSelectionGateService.markPending(uid, email: email);

      expect(PlanSelectionGateService.isPendingForUser(uid), isTrue);
      expect(PlanSelectionGateService.isCompletedForUser(uid), isFalse);
      expect(PlanSelectionGateService.hasPendingEmail('newuser@example.com'), isTrue);

      // Simulate subsequent session lookup before plan selection is completed.
      expect(
        PlanSelectionGateService.shouldRequirePlanSelection(
          uid: uid,
          email: email,
          createdAt: DateTime.utc(2026, 11, 12, 10, 0),
          lastSignInAt: DateTime.utc(2026, 11, 13, 12, 0),
        ),
        isTrue,
      );

      // Selecting Monthly trial completes the gate and removes pending email.
      await PlanSelectionGateService.markCompleted(
        uid,
        email: email,
        planId: 'monthly',
      );

      expect(PlanSelectionGateService.isPendingForUser(uid), isFalse);
      expect(PlanSelectionGateService.isCompletedForUser(uid), isTrue);
      expect(PlanSelectionGateService.selectedPlanForUser(uid), 'monthly');
      expect(PlanSelectionGateService.hasPendingEmail(email), isFalse);
    });

    test('detects brand-new Google / Apple OAuth signups and persists across reopen', () async {
      final createdAt = DateTime.utc(2026, 11, 12, 12, 0, 0);
      final supabaseUser = User(
        id: 'oauth-new-user',
        appMetadata: const {'provider': 'google'},
        userMetadata: const {'full_name': 'New OAuth User'},
        aud: 'authenticated',
        email: 'oauth@example.com',
        createdAt: createdAt.toIso8601String(),
        lastSignInAt: createdAt.add(const Duration(seconds: 2)).toIso8601String(),
      );

      await PlanSelectionGateService.syncFromSupabaseUser(supabaseUser);
      expect(PlanSelectionGateService.isPendingForUser('oauth-new-user'), isTrue);

      // Re-opening app later when lastSignInAt is hours later still keeps gate pending.
      final laterSessionUser = User(
        id: 'oauth-new-user',
        appMetadata: const {'provider': 'google'},
        userMetadata: const {'full_name': 'New OAuth User'},
        aud: 'authenticated',
        email: 'oauth@example.com',
        createdAt: createdAt.toIso8601String(),
        lastSignInAt: createdAt.add(const Duration(hours: 6)).toIso8601String(),
      );

      await PlanSelectionGateService.syncFromSupabaseUser(laterSessionUser);
      expect(PlanSelectionGateService.isPendingForUser('oauth-new-user'), isTrue);

      await PlanSelectionGateService.markCompleted(
        'oauth-new-user',
        email: 'oauth@example.com',
        planId: 'yearly',
      );
      expect(PlanSelectionGateService.isPendingForUser('oauth-new-user'), isFalse);
    });

    test('does not lock pre-existing OAuth users created in the past', () async {
      final oldCreated = DateTime.utc(2026, 9, 1, 10, 0, 0);
      final recentSignIn = DateTime.utc(2026, 11, 12, 12, 0, 0);
      final existingUser = User(
        id: 'existing-user-999',
        appMetadata: const {'provider': 'apple'},
        userMetadata: const {'full_name': 'Returning User'},
        aud: 'authenticated',
        email: 'returning@example.com',
        createdAt: oldCreated.toIso8601String(),
        lastSignInAt: recentSignIn.toIso8601String(),
      );

      await PlanSelectionGateService.syncFromSupabaseUser(existingUser);
      expect(PlanSelectionGateService.isPendingForUser('existing-user-999'), isFalse);
    });

    test('enforces remote server flag plan_selected=false across fresh local storage and respects plan_selected=true', () async {
      final oldCreated = DateTime.utc(2026, 10, 1, 10, 0, 0);
      final laterSignIn = DateTime.utc(2026, 11, 12, 12, 0, 0);

      final unfinishedAccount = User(
        id: 'unfinished-cloud-user',
        appMetadata: const {'provider': 'email'},
        userMetadata: const {'plan_selected': false},
        aud: 'authenticated',
        email: 'pending@example.com',
        createdAt: oldCreated.toIso8601String(),
        lastSignInAt: laterSignIn.toIso8601String(),
      );

      await PlanSelectionGateService.syncFromSupabaseUser(unfinishedAccount);
      expect(PlanSelectionGateService.isPendingForUser('unfinished-cloud-user'), isTrue);

      final finishedAccount = User(
        id: 'finished-cloud-user',
        appMetadata: const {'provider': 'email'},
        userMetadata: const {'plan_selected': true, 'selected_plan': 'yearly'},
        aud: 'authenticated',
        email: 'finished@example.com',
        createdAt: laterSignIn.toIso8601String(),
        lastSignInAt: laterSignIn.toIso8601String(),
      );

      await PlanSelectionGateService.syncFromSupabaseUser(finishedAccount);
      expect(PlanSelectionGateService.isPendingForUser('finished-cloud-user'), isFalse);
      expect(PlanSelectionGateService.isCompletedForUser('finished-cloud-user'), isTrue);
    });
  });
}
