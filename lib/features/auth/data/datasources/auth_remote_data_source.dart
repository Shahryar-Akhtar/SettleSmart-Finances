import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:async';
import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:injectable/injectable.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import 'package:supabase_flutter/supabase_flutter.dart' as sb show AuthException;
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/chore_reminder_service.dart';
import 'package:homehq/core/services/plan_selection_gate_service.dart';
import 'package:homehq/features/chat/services/space_chat_service.dart';
import '../../../../core/error/exceptions.dart';
import '../models/user_model.dart';

abstract class AuthRemoteDataSource {
  Stream<UserModel?> get authStateChanges;
  Future<UserModel> signInWithEmail(String email, String password);
  Future<UserModel> signInWithGoogle();
  Future<UserModel> signInWithApple();
  Future<UserModel> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  });
  Future<void> signOut();
  Future<void> resetPassword(String email);
  Future<void> deleteAccount();
  Future<UserModel?> getCurrentUser();
  Stream<UserModel> watchCurrentUser(String uid);
  Future<UserModel> updateProfile({String? displayName, String? username, dynamic photoFile});
}

@LazySingleton(as: AuthRemoteDataSource)
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final SupabaseClient _supabase;
  final GoogleSignIn _googleSignIn;

  AuthRemoteDataSourceImpl(
    this._supabase,
    this._googleSignIn,
  );

  Future<void> _cacheUserProfile(UserModel model) async {
    try {
      final box = Hive.box('settings_box');
      await box.put('cached_user_profile', jsonEncode(model.toJson()));
    } catch (_) {}
  }

  UserModel? _getCachedUserProfile() {
    try {
      final box = Hive.box('settings_box');
      final raw = box.get('cached_user_profile');
      if (raw != null) {
        if (raw is String) {
          return UserModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        } else if (raw is Map) {
          return UserModel.fromJson(Map<String, dynamic>.from(raw));
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _clearCachedUserProfile() async {
    try {
      final box = Hive.box('settings_box');
      await box.delete('cached_user_profile');
    } catch (_) {}
  }

  Future<Map<String, dynamic>> _selfHealProfile(String uid) async {
    final sUser = _supabase.auth.currentUser;
    final email = sUser?.email ?? '';
    final meta = sUser?.userMetadata ?? {};
    final displayName = (meta['display_name'] ??
            meta['full_name'] ??
            meta['name'] ??
            (email.isNotEmpty ? email.split('@').first : 'User'))
        .toString();
    final photoUrl = (meta['avatar_url'] ?? meta['picture']) as String?;
    final username = _generateUsername(displayName);

    // 1. Recreate missing profile row
    await _supabase.from('profiles').upsert({
      'id': uid,
      'email': email,
      'display_name': displayName,
      'photo_url': photoUrl,
      'username': username,
      'updated_at': DateTime.now().toIso8601String(),
    });

    // 2. Ensure user has a default Personal household
    final memberships = await _supabase.from('household_members').select('household_id').eq('user_id', uid);
    String? householdId;
    if ((memberships as List).isNotEmpty) {
      householdId = memberships.first['household_id'] as String?;
    } else {
      try {
        final inviteCode = DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase().padLeft(6, '0').substring(0, 6);
        final household = await _supabase.from('households').insert({
          'name': 'Personal',
          'invite_code': inviteCode,
          'created_by': uid,
          'currency': 'USD',
        }).select().single();

        householdId = household['id'] as String;
        await _supabase.from('household_members').insert({
          'household_id': householdId,
          'user_id': uid,
          'role': 'admin',
        });
      } catch (e) {
        debugPrint('Self-healing household creation skipped: $e');
      }
    }

    if (householdId != null) {
      await _supabase.from('profiles').update({
        'active_household_id': householdId,
      }).eq('id', uid);
    }

    final fresh = await _supabase.from('profiles').select().eq('id', uid).single();
    return Map<String, dynamic>.from(fresh);
  }

  Future<UserModel> _fetchFullProfile(String uid) async {
    final rawProfile = await _supabase.from('profiles').select().eq('id', uid).maybeSingle();
    Map<String, dynamic> profileData;

    if (rawProfile == null) {
      profileData = await _selfHealProfile(uid);
    } else {
      profileData = Map<String, dynamic>.from(rawProfile);
    }
    
    // Auto-generate username if missing
    if (profileData['username'] == null) {
      final name = profileData['display_name'] as String? ?? '';
      final newUsername = _generateUsername(name);
      await _supabase.from('profiles').update({'username': newUsername}).eq('id', uid);
      profileData = await _supabase.from('profiles').select().eq('id', uid).single();
    }

    final memberships = await _supabase.from('household_members').select('household_id').eq('user_id', uid);
    final householdIds = (memberships as List).map((m) => m['household_id'] as String).toList();
    final user = UserModel.fromSupabase(profileData, householdIds: householdIds);
    await _cacheUserProfile(user);
    return user;
  }

  @override
  Stream<UserModel?> get authStateChanges {
    return _supabase.auth.onAuthStateChange.asyncMap((data) async {
      final session = data.session ?? _supabase.auth.currentSession;
      if (session == null) {
        if (data.event == AuthChangeEvent.signedOut) {
          await _clearCachedUserProfile();
        }
        return null;
      }
      final userId = session.user.id;
      await PlanSelectionGateService.syncFromSupabaseUser(
        session.user,
        supabaseClient: _supabase,
      );
      try {
        final profile = await _fetchFullProfile(userId);
        await _cacheUserProfile(profile);
        return profile;
      } catch (e) {
        // Network failed or offline: DO NOT return null!
        final cached = _getCachedUserProfile();
        if (cached != null && cached.uid == userId) {
          return cached;
        }
        final sUser = session.user;
        return UserModel(
          uid: sUser.id,
          email: sUser.email ?? '',
          displayName: (sUser.userMetadata?['display_name'] ??
                  sUser.userMetadata?['name'] ??
                  sUser.userMetadata?['full_name'] ??
                  sUser.email?.split('@').first ??
                  'User')
              .toString(),
          photoUrl: (sUser.userMetadata?['avatar_url'] ??
              sUser.userMetadata?['picture']) as String?,
          createdAt: DateTime.tryParse(sUser.createdAt) ?? DateTime.now(),
          updatedAt: DateTime.now(),
        );
      }
    });
  }

  String _cleanAuthErrorMessage(dynamic error) {
    if (error == null) return 'An unexpected error occurred. Please try again.';

    String msg = '';
    if (error is sb.AuthException) {
      msg = error.message;
    } else {
      msg = error.toString();
    }

    // Extract nested JSON message if present: e.g. {"code":"unexpected_failure","message":"Error sending confirmation email"}
    try {
      final startIndex = msg.indexOf('{');
      final endIndex = msg.lastIndexOf('}');
      if (startIndex != -1 && endIndex > startIndex) {
        final jsonStr = msg.substring(startIndex, endIndex + 1);
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map) {
          if (decoded['message'] != null) {
            msg = decoded['message'].toString();
          } else if (decoded['error_description'] != null) {
            msg = decoded['error_description'].toString();
          } else if (decoded['msg'] != null) {
            msg = decoded['msg'].toString();
          }
        }
      }
    } catch (_) {}

    final lower = msg.toLowerCase();

    if (lower.contains('error sending confirmation email') ||
        lower.contains('unexpected_failure') ||
        lower.contains('error sending confirmation')) {
      return 'Unable to send confirmation email. Please check your Supabase SMTP settings or disable email confirmation in the Supabase dashboard.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already registered') ||
        lower.contains('user already exists')) {
      return 'An account with this email already exists. Please sign in instead.';
    }
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid credentials') ||
        lower.contains('invalid email or password')) {
      return 'Invalid email or password. Please try again.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email not confirmed. Please check your inbox or verify your account.';
    }
    if (lower.contains('password should be at least') ||
        lower.contains('password must be at least')) {
      return 'Password must be at least 6 characters long.';
    }
    if (lower.contains('rate limit') ||
        lower.contains('too many requests') ||
        lower.contains('over_email_send_rate_limit')) {
      return 'Too many attempts. Please wait a few minutes before trying again.';
    }
    if (lower.contains('network_error') ||
        lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('failed host lookup')) {
      return 'No internet connection. Please check your connection and try again.';
    }

    // Strip class prefixes if any remain (e.g. AuthRetryableFetchException(message: ..., statusCode: ...))
    if (msg.contains('message:')) {
      final match = RegExp(r'message:\s*"?([^",\)]+)"?').firstMatch(msg);
      if (match != null && match.group(1) != null) {
        return match.group(1)!;
      }
    }

    return msg;
  }

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    try {
      final response = await _supabase.auth.signInWithPassword(email: email, password: password);
      if (response.user == null) {
        throw const AuthException(message: 'Login failed', code: 'login-failed');
      }
      await PlanSelectionGateService.syncFromSupabaseUser(
        response.user!,
        supabaseClient: _supabase,
      );
      return await _fetchFullProfile(response.user!.id);
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'supabase-auth-error');
    } catch (e) {
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'auth-error');
    }
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    try {
      try { await _googleSignIn.signOut().timeout(const Duration(seconds: 2)); } catch (_) {}
      
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthException(message: 'Google sign in cancelled', code: 'cancelled');
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final response = await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: googleAuth.idToken!,
        accessToken: googleAuth.accessToken,
      );
      
      if (response.user == null) {
        throw const AuthException(message: 'Authentication failed', code: 'auth-failed');
      }
      await PlanSelectionGateService.syncFromSupabaseUser(
        response.user!,
        supabaseClient: _supabase,
      );

      return await _fetchFullProfile(response.user!.id);
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'supabase-auth-error');
    } catch (e) {
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<UserModel> signInWithApple() async {
    try {
      final rawNonce = _generateNonce();
      final nonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final response = await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: appleCredential.identityToken!,
      );

      if (response.user == null) {
        throw const AuthException(message: 'Authentication failed', code: 'auth-failed');
      }
      await PlanSelectionGateService.syncFromSupabaseUser(
        response.user!,
        supabaseClient: _supabase,
      );

      return await _fetchFullProfile(response.user!.id);
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'supabase-auth-error');
    } catch (e) {
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<UserModel> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'display_name': name,
          'plan_selected': false,
        },
        emailRedirectTo: 'https://settle-smart.app/verify.html',
      );
      
      if (response.user == null) {
        throw const AuthException(message: 'Sign up failed', code: 'signup-failed');
      }

      await PlanSelectionGateService.syncFromSupabaseUser(
        response.user!,
        isExplicitSignUp: true,
        supabaseClient: _supabase,
      );

      // If user session is created immediately (Confirm Email is OFF), initialize full profile
      if (response.session != null) {
        return await _fetchFullProfile(response.user!.id);
      }

      await PlanSelectionGateService.markPendingEmail(email);

      // Return a basic model, since it's just for passing UI state
      return UserModel(
        uid: response.user!.id,
        email: email,
        displayName: name,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'supabase-auth-error');
    } catch (e) {
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'auth-error');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      try {
        await ChoreReminderService.cancelAllReminders();
      } catch (_) {}
      await _clearCachedUserProfile();
      await Future.wait([
        _supabase.auth.signOut(scope: SignOutScope.local).timeout(const Duration(seconds: 3)).catchError((_) {}),
        _googleSignIn.signOut().timeout(const Duration(seconds: 2)).catchError((_) {}),
      ]);
    } catch (e) {
      await _clearCachedUserProfile();
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _supabase.auth.resetPasswordForEmail(
        email,
        redirectTo: 'https://settle-smart.app/verify.html',
      );
    } on sb.AuthException catch (e) {
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'supabase-auth-error');
    } catch (e) {
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw AuthException(message: _cleanAuthErrorMessage(e), code: 'auth-error');
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      try {
        await ChoreReminderService.cancelAllReminders();
      } catch (_) {}
      await _clearCachedUserProfile();
      try {
        SpaceChatService.instance.clearAllChatCache();
      } catch (_) {}
      await _supabase.rpc('delete_own_account');
      await Future.wait([
        _supabase.auth.signOut().timeout(const Duration(seconds: 3)).catchError((_) {}),
        _googleSignIn.signOut().timeout(const Duration(seconds: 2)).catchError((_) {}),
      ]);
    } catch (e) {
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw ServerException(message: e.toString());
    }
  }

  @override
  Stream<UserModel> watchCurrentUser(String uid) {
    final controller = StreamController<UserModel>();
    _fetchFullProfile(uid).then((model) {
      if (!controller.isClosed) controller.add(model);
    }).catchError((error) {
      final cached = _getCachedUserProfile();
      if (cached != null && cached.uid == uid) {
        if (!controller.isClosed) controller.add(cached);
      } else {
        if (!controller.isClosed) controller.addError(error as Object);
      }
    });

    try {
      final channel = _supabase.channel('profile-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'profiles',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: uid),
          callback: (payload) {
            final rec = payload.newRecord;
            final cached = _getCachedUserProfile();
            if (cached != null && rec.isNotEmpty) {
              final newName = rec['display_name']?.toString() ?? '';
              final newPhoto = rec['photo_url']?.toString();
              final newActiveHh = rec['active_household_id']?.toString();
              final newPersonalHh = rec['personal_household_id']?.toString();
              if (newName == cached.displayName &&
                  newPhoto == cached.photoUrl &&
                  newActiveHh == cached.activeHouseholdId &&
                  newPersonalHh == cached.personalHouseholdId) {
                // Heartbeat / updated_at touch only; ignore to avoid redundant network queries and rebuild loops
                return;
              }
            }

            _fetchFullProfile(uid).then((model) {
              if (!controller.isClosed) controller.add(model);
            }).catchError((error) {
              if (!controller.isClosed) controller.addError(error as Object);
            });
          },
        ).subscribe();

      controller.onCancel = () => _supabase.removeChannel(channel);
    } catch (_) {}
    return controller.stream;
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    final cached = _getCachedUserProfile();
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return cached;
      return await _fetchFullProfile(user.id);
    } catch (e) {
      if (cached != null) return cached;
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<UserModel> updateProfile({String? displayName, String? username, dynamic photoFile}) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        throw const AuthException(message: 'User not authenticated');
      }

      String? photoUrl;
      if (photoFile != null) {
        try {
          final file = photoFile as File;
          if (!await file.exists()) {
            throw const AuthException(message: 'The selected image file does not exist on the device.');
          }
          final bytes = await file.readAsBytes();
          final base64Str = base64Encode(bytes);
          photoUrl = 'data:image/jpeg;base64,' + base64Str;
        } catch (e) {
          throw AuthException(message: 'Image processing error: ' + e.toString());
        }
      }

      final updates = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (displayName != null) updates['display_name'] = displayName;
      if (username != null) updates['username'] = username;
      if (photoUrl != null) updates['photo_url'] = photoUrl;

      await _supabase.from('profiles').update(updates).eq('id', user.id);

      return await _fetchFullProfile(user.id);
        } catch (e) {
      if (e.toString().contains('network_error') || e.toString().contains('SocketException') || e.toString().contains('ClientException') || e.toString().contains('Failed host lookup')) {
        throw const ServerException(message: 'No internet connection');
      }
      throw ServerException(message: e.toString());
    }
  }

  String _generateUsername(String name) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return String.fromCharCodes(Iterable.generate(
      6, (_) => chars.codeUnitAt(random.nextInt(chars.length))));
  }

  String _generateNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }
}



