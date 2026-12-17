## File: lib\core\di\firebase_module.dart
```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:injectable/injectable.dart';

@module
abstract class FirebaseModule {
  @lazySingleton
  FirebaseAuth get firebaseAuth => FirebaseAuth.instance;

  @lazySingleton
  FirebaseFirestore get firestore => FirebaseFirestore.instance;

  @lazySingleton
  FirebaseStorage get firebaseStorage => FirebaseStorage.instance;
}


```


## File: lib\core\services\firebase_messaging_service.dart
```dart
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirebaseMessagingService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    // 1. Request Permission
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // 2. Initialize Local Notifications (for foreground)
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings();
      const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);
      await _localNotifications.initialize(settings: initSettings);

      // 3. Get FCM Token & Save
      final token = await _messaging.getToken();
      if (token != null) {
        saveTokenToFirestore(token); // Do not await, let it run in background
      }

      // Listen to token refreshes
      _messaging.onTokenRefresh.listen(saveTokenToFirestore);

      // 4. Handle Foreground Messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        _showLocalNotification(message);
      });
    }
  }

  static Future<void> saveTokenToFirestore(String token) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final docRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
      
      // Add token to array using arrayUnion to avoid duplicates
      await docRef.set({
        'fcmTokens': FieldValue.arrayUnion([token])
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Failed to save FCM token: $e');
    }
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    const androidDetails = AndroidNotificationDetails(
      'homehq_channel_id',
      'HomeHQ Notifications',
      importance: Importance.max,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);

    await _localNotifications.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: details,
    );
  }
}






```


## File: lib\features\auth\data\datasources\auth_remote_data_source.dart
```dart
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:injectable/injectable.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../../../core/error/exceptions.dart';
import '../models/user_model.dart';
import 'dart:math';
import 'dart:io';
import 'dart:convert';
import 'dart:io';
import 'dart:convert';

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
  final FirebaseAuth _firebaseAuth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  AuthRemoteDataSourceImpl(
    this._firebaseAuth,
    this._firestore,
    this._googleSignIn,
  );

  @override
  Stream<UserModel?> get authStateChanges {
    return _firebaseAuth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;

      final isEmailPasswordUser =
          user.providerData.any((p) => p.providerId == 'password');
      if (isEmailPasswordUser && !user.emailVerified) {
        return null;
      }

      try {
        final doc = await _firestore.collection('users').doc(user.uid).get();
        if (doc.exists) {
          final existingModel = UserModel.fromFirestore(doc);
          if (existingModel.username == null) {
            final generated = _generateUsername(existingModel.displayName.isNotEmpty ? existingModel.displayName : 'user');
            await doc.reference.update({'username': generated});
            return existingModel.copyWith(username: generated);
          }
          return existingModel;
        }
        return UserModel.fromFirebaseUser(user);
      } catch (e) {
        return UserModel.fromFirebaseUser(user);
      }
    });
  }

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    try {
      final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = userCredential.user!;

      // Reload user to get fresh emailVerified status from Firebase server
      await user.reload();
      final freshUser = _firebaseAuth.currentUser!;

      if (!freshUser.emailVerified) {
        await _firebaseAuth.signOut();
        throw const AuthException(
          message:
              'Please verify your email before signing in. Check your inbox and spam folder.',
          code: 'email-not-verified',
        );
      }

      final doc = await _firestore.collection('users').doc(freshUser.uid).get();
      if (!doc.exists) {
        throw const ServerException(message: 'User profile not found');
      }
      final existingModel = UserModel.fromFirestore(doc);
      if (existingModel.username == null) {
        final generated = _generateUsername(existingModel.displayName.isNotEmpty ? existingModel.displayName : 'user');
        await _firestore.collection('users').doc(freshUser.uid).update({'username': generated});
        return existingModel.copyWith(username: generated);
      }
      return existingModel;
    } on AuthException {
      rethrow;
    } on ServerException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(
          message: e.message ?? 'Authentication failed', code: e.code);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  Future<UserModel> _handleSocialSignIn(User user,
      {String? displayName}) async {
    final userDoc = _firestore.collection('users').doc(user.uid);
    final docSnapshot = await userDoc.get();

    if (docSnapshot.exists) {
      final existingModel = UserModel.fromFirestore(docSnapshot);
      if (existingModel.username == null) {
        final generated = _generateUsername(existingModel.displayName.isNotEmpty ? existingModel.displayName : 'user');
        await userDoc.update({'username': generated});
        return existingModel.copyWith(username: generated);
      }
      return existingModel;
    } else {
      // Create new user profile and personal household
      final batch = _firestore.batch();

      final householdRef = _firestore.collection('households').doc();
      batch.set(householdRef, {
        'name': 'Personal',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'members': [user.uid],
        'roles': {user.uid: 'admin'},
      });

      final finalName = displayName ?? user.displayName ?? '';

      final userModel = UserModel(
        uid: user.uid,
        email: user.email ?? '',
        displayName: finalName,
        username: _generateUsername(finalName),
        photoUrl: user.photoURL,
        householdIds: [householdRef.id],
        activeHouseholdId: householdRef.id,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      batch.set(userDoc, userModel.toFirestore());
      await batch.commit();

      return userModel;
    }
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    try {
      // Force sign out first to clear any stuck auth state that causes infinite loading
      try { await _googleSignIn.signOut().timeout(const Duration(seconds: 2)); } catch (_) {}
      
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthException(
            message: 'Google sign in cancelled', code: 'cancelled');
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential =
          await _firebaseAuth.signInWithCredential(credential);
      return await _handleSocialSignIn(userCredential.user!);
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(
          message: e.message ?? 'Google authentication failed', code: e.code);
    } catch (e) {
      final errorString = e.toString();
      if (errorString.contains('ApiException: 10')) {
        throw const AuthException(
          message: 'Google Sign-In is misconfigured in Firebase. Please ensure your SHA-1 key and Support Email are correctly added in the Firebase Console.',
          code: 'google-misconfigured'
        );
      }
      throw ServerException(message: errorString);
    }
  }

    String _generateUsername(String name) {
    if (name.isEmpty) name = 'user';
    final baseName = name.split(' ').first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final safeName = baseName.isEmpty ? 'user' : baseName;
    final randomTag = Random().nextInt(9000) + 1000; // 1000 to 9999
    return "$safeName#$randomTag";
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)])
        .join();
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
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

      final OAuthCredential credential =
          OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );

      final userCredential =
          await _firebaseAuth.signInWithCredential(credential);
      final displayName = appleCredential.givenName != null ||
              appleCredential.familyName != null
          ? '${appleCredential.givenName ?? ''} ${appleCredential.familyName ?? ''}'
              .trim()
          : null;
      return await _handleSocialSignIn(userCredential.user!,
          displayName: displayName);
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(
          message: e.message ?? 'Apple authentication failed', code: e.code);
    } catch (e) {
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
      final userCredential =
          await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = userCredential.user!;

      await user.updateDisplayName(name);
      // Send verification email
      await user.sendEmailVerification();

      final batch = _firestore.batch();

      final householdRef = _firestore.collection('households').doc();
      batch.set(householdRef, {
        'name': 'Personal',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'members': [user.uid],
        'roles': {user.uid: 'admin'},
      });

      final userModel = UserModel(
        uid: user.uid,
        email: email,
        displayName: name,
        username: _generateUsername(name),
        householdIds: [householdRef.id],
        activeHouseholdId: householdRef.id,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      batch.set(
          _firestore.collection('users').doc(user.uid), userModel.toFirestore());
      await batch.commit();

      // Sign out so user must verify email before accessing the app
      await _firebaseAuth.signOut();

      // Return the model — the bloc will handle showing the verification message
      return userModel;
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(
          message: e.message ?? 'Sign up failed', code: e.code);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await Future.wait([
        _firebaseAuth.signOut(),
        _googleSignIn.signOut(),
      ]);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw AuthException(
          message: e.message ?? 'Failed to send reset email', code: e.code);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user != null) {
        final uid = user.uid;
        
        // Try deleting from Auth FIRST because it has strict recent-login requirements.
        await user.delete();
        
        // If Auth deletion succeeded, try to clean up Firestore.
        try {
          await _firestore.collection('users').doc(uid).delete();
        } catch (_) {
          // Ignore Firestore errors here because the user account is already gone.
        }
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        await _firebaseAuth.signOut();
        throw const AuthException(
          message: 'Security requirement: You must sign in again before deleting your account. Please log in and try again.',
          code: 'requires-recent-login'
        );
      }
      throw AuthException(message: e.message ?? 'Failed to delete account', code: e.code);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Stream<UserModel> watchCurrentUser(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().asyncMap((doc) async {
      if (doc.exists) {
            final existingModel = UserModel.fromFirestore(doc);
            if (existingModel.username == null) {
              final generated = _generateUsername(existingModel.displayName.isNotEmpty ? existingModel.displayName : 'user');
              await doc.reference.update({'username': generated});
              return existingModel.copyWith(username: generated);
            }
            return existingModel;
      }
      throw ServerException(message: 'User document not found');
    });
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user != null) {
        final doc = await _firestore.collection('users').doc(user.uid).get();
        if (doc.exists) {
            final existingModel = UserModel.fromFirestore(doc);
            if (existingModel.username == null) {
              final generated = _generateUsername(existingModel.displayName.isNotEmpty ? existingModel.displayName : 'user');
              await doc.reference.update({'username': generated});
              return existingModel.copyWith(username: generated);
            }
            return existingModel;
        }
        return UserModel.fromFirebaseUser(user);
      }
      return null;
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<UserModel> updateProfile({String? displayName, String? username, dynamic photoFile}) async {
    try {
      final user = _firebaseAuth.currentUser;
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

      final userRef = _firestore.collection('users').doc(user.uid);
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (displayName != null) updates['displayName'] = displayName;
      if (username != null) updates['username'] = username;
      if (photoUrl != null) updates['photoUrl'] = photoUrl;

      await userRef.update(updates);

      final updatedDoc = await userRef.get();
      return UserModel.fromFirestore(updatedDoc);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}









```


## File: lib\features\auth\data\repositories\auth_repository_impl.dart
```dart
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  AuthRepositoryImpl(this.remoteDataSource);

  @override
  Stream<AppUser?> get authStateChanges {
    return remoteDataSource.authStateChanges;
  }

  @override
  Future<Either<Failure, AppUser>> signInWithEmail(String email, String password) async {
    try {
      final user = await remoteDataSource.signInWithEmail(email, password);
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, AppUser>> signInWithGoogle() async {
    try {
      final user = await remoteDataSource.signInWithGoogle();
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, AppUser>> signInWithApple() async {
    try {
      final user = await remoteDataSource.signInWithApple();
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, AppUser>> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final user = await remoteDataSource.signUpWithEmail(
        name: name,
        email: email,
        password: password,
      );
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> signOut() async {
    try {
      await remoteDataSource.signOut();
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> resetPassword(String email) async {
    try {
      await remoteDataSource.resetPassword(email);
      return const Right(null);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteAccount() async {
    try {
      await remoteDataSource.deleteAccount();
      return const Right(null);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  @override
  Stream<AppUser> watchCurrentUser(String uid) {
    return remoteDataSource.watchCurrentUser(uid);
  }

  @override
  Future<Either<Failure, AppUser>> getCurrentUser() async {
    try {
      final user = await remoteDataSource.getCurrentUser();
      if (user != null) {
        return Right(user);
      } else {
        return const Left(AuthFailure(message: 'No user signed in'));
      }
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, AppUser>> updateProfile({String? displayName, String? username, dynamic photoFile}) async {
    try {
      final userModel = await remoteDataSource.updateProfile(
        displayName: displayName,
        username: username,
        photoFile: photoFile,
      );
      return Right(userModel);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }
}







```


## File: lib\features\chore\data\datasources\chore_remote_data_source.dart
```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:injectable/injectable.dart';
import '../models/chore_model.dart';
import 'package:homehq/core/error/exceptions.dart';

abstract class ChoreRemoteDataSource {
  Future<void> createChore(ChoreModel chore);
  Future<void> updateChore(ChoreModel chore);
  Future<void> deleteChore(String householdId, String choreId);
  Future<List<ChoreModel>> getChores(String householdId);
  Stream<List<ChoreModel>> watchChores(String householdId);
  Future<void> toggleChore(String householdId, String choreId, bool completed);
}

@LazySingleton(as: ChoreRemoteDataSource)
class ChoreRemoteDataSourceImpl implements ChoreRemoteDataSource {
  final FirebaseFirestore _firestore;

  ChoreRemoteDataSourceImpl(this._firestore);

  @override
  Future<void> createChore(ChoreModel chore) async {
    try {
      await _firestore
          .collection('households')
          .doc(chore.householdId)
          .collection('chores')
          .doc(chore.id)
          .set(chore.toFirestore()).catchError((_) {})
          .timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (e) {
      throw ServerException(message: 'Failed to create chore');
    }
  }

  @override
  Future<void> updateChore(ChoreModel chore) async {
    try {
      await _firestore
          .collection('households')
          .doc(chore.householdId)
          .collection('chores')
          .doc(chore.id)
          .update(chore.toFirestore()).catchError((_) {})
          .timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (e) {
      throw ServerException(message: 'Failed to update chore');
    }
  }

  @override
  Future<void> deleteChore(String householdId, String choreId) async {
    try {
      await _firestore
          .collection('households')
          .doc(householdId)
          .collection('chores')
          .doc(choreId)
          .delete().catchError((_) {}).timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (e) {
      throw ServerException(message: 'Failed to delete chore');
    }
  }

  @override
  Future<List<ChoreModel>> getChores(String householdId) async {
    try {
      final snapshot = await _firestore
          .collection('households')
          .doc(householdId)
          .collection('chores')
          .orderBy('dueDate', descending: false)
          .get();

      return snapshot.docs.map((doc) => ChoreModel.fromFirestore(doc)).toList();
    } catch (e) {
      throw ServerException(message: 'Failed to get chores');
    }
  }

  @override
  Stream<List<ChoreModel>> watchChores(String householdId) {
    try {
      return _firestore
          .collection('households')
          .doc(householdId)
          .collection('chores')
          .orderBy('dueDate', descending: false)
          .snapshots(includeMetadataChanges: true)
          
          .map((snapshot) => snapshot.docs
              .map((doc) => ChoreModel.fromFirestore(doc))
              .toList());
    } catch (e) {
      throw ServerException(message: 'Failed to watch chores');
    }
  }

  @override
  Future<void> toggleChore(
      String householdId, String choreId, bool completed) async {
    try {
      final data = {
        'isCompleted': completed,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (completed) {
        data['lastCompletedAt'] = FieldValue.serverTimestamp();
      }
      await _firestore
          .collection('households')
          .doc(householdId)
          .collection('chores')
          .doc(choreId)
          .update(data).catchError((_) {}).timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (e) {
      throw ServerException(message: 'Failed to toggle chore');
    }
  }
}



```


## File: lib\features\chore\data\repositories\chore_repository_impl.dart
```dart
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import '../../domain/entities/chore.dart';
import '../../domain/repositories/chore_repository.dart';
import '../datasources/chore_remote_data_source.dart';
import '../models/chore_model.dart';

@LazySingleton(as: ChoreRepository)
class ChoreRepositoryImpl implements ChoreRepository {
  final ChoreRemoteDataSource remoteDataSource;

  ChoreRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, void>> createChore(Chore chore) async {
    try {
      final model = ChoreModel.fromEntity(chore);
      await remoteDataSource.createChore(model);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> updateChore(Chore chore) async {
    try {
      final model = ChoreModel.fromEntity(chore);
      await remoteDataSource.updateChore(model);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteChore(
      String householdId, String choreId) async {
    try {
      await remoteDataSource.deleteChore(householdId, choreId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, List<Chore>>> getChores(String householdId) async {
    try {
      final chores = await remoteDataSource.getChores(householdId);
      return Right(chores);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Stream<Either<Failure, List<Chore>>> watchChores(String householdId) {
    return remoteDataSource.watchChores(householdId).map((chores) {
      return Right<Failure, List<Chore>>(chores);
    }).handleError((error) {
      if (error is ServerException) {
        return Left<Failure, List<Chore>>(ServerFailure(message: error.message));
      }
      return const Left<Failure, List<Chore>>(
          ServerFailure(message: 'An unexpected error occurred'));
    });
  }

  @override
  Future<Either<Failure, void>> toggleChore(
      String householdId, String choreId, bool completed) async {
    try {
      await remoteDataSource.toggleChore(householdId, choreId, completed);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }
}
```


## File: lib\features\dashboard\data\datasources\dashboard_remote_data_source.dart
```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

abstract class DashboardRemoteDataSource {
  Future<DashboardSummary> getDashboardSummary(String householdId);
  Stream<DashboardSummary> watchDashboardSummary(String householdId);
}

@LazySingleton(as: DashboardRemoteDataSource)
class DashboardRemoteDataSourceImpl implements DashboardRemoteDataSource {
  final FirebaseFirestore firestore;

  DashboardRemoteDataSourceImpl(this.firestore);

  @override
  Future<DashboardSummary> getDashboardSummary(String householdId) async {
    try {
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

      final querySnapshot = await firestore
          .collection('households')
          .doc(householdId)
          .collection('expenses')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
          .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
          .orderBy('date', descending: true)
          .get();

      return _computeSummary(querySnapshot.docs);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Stream<DashboardSummary> watchDashboardSummary(String householdId) {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

    return firestore
        .collection('households')
        .doc(householdId)
        .collection('expenses')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
        .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => _computeSummary(snapshot.docs))
        .handleError((error) {
          if (error.toString().contains('RESOURCE_EXHAUSTED') || error.toString().contains('Quota exceeded')) {
            firestore.disableNetwork();
          }
          throw error;
        });
  }

  DashboardSummary _computeSummary(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final expenses = docs.map((doc) => ExpenseModel.fromJson({'id': doc.id, ...doc.data()})).toList();
    
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    
    final int weekDay = now.weekday;
    final startOfWeek = startOfToday.subtract(Duration(days: weekDay - 1));

    double totalThisMonth = 0;
    double totalToday = 0;
    double totalThisWeek = 0;
    final Map<String, double> spendingByCategory = {};
    final Map<String, double> spendingByDate = {};

    for (var expense in expenses) {
      final amount = expense.amount;

      if (expense.date.year == now.year && expense.date.month == now.month) {
        totalThisMonth += amount;
      }

      if (expense.date.isAfter(startOfToday) || expense.date.isAtSameMomentAs(startOfToday)) {
        totalToday += amount;
      }

      if (expense.date.isAfter(startOfWeek) || expense.date.isAtSameMomentAs(startOfWeek)) {
        totalThisWeek += amount;
      }

      spendingByCategory[expense.category] = (spendingByCategory[expense.category] ?? 0) + amount;

      final dateKey = '${expense.date.year}-${expense.date.month.toString().padLeft(2, '0')}-${expense.date.day.toString().padLeft(2, '0')}';
      spendingByDate[dateKey] = (spendingByDate[dateKey] ?? 0) + amount;
    }

    final List<DailySpending> dailySpending = [];
    final thirtyDaysAgo = now.subtract(const Duration(days: 29));
    for (int i = 0; i < 30; i++) {
      final date = thirtyDaysAgo.add(Duration(days: i));
      final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      dailySpending.add(DailySpending(date: date, amount: spendingByDate[dateKey] ?? 0));
    }

    final recentExpenses = expenses.take(5).toList();
    final totalExpensesThisMonthCount = expenses.where((e) => e.date.year == now.year && e.date.month == now.month).length;
    final averageDailySpending = now.day > 0 ? totalThisMonth / now.day : 0.0;

    return DashboardSummary(
      totalSpentThisMonth: totalThisMonth,
      totalSpentToday: totalToday,
      totalSpentThisWeek: totalThisWeek,
      spendingByCategory: spendingByCategory,
      dailySpending: dailySpending,
      recentExpenses: recentExpenses,
      totalExpensesThisMonth: totalExpensesThisMonthCount,
      averageDailySpending: averageDailySpending,
    );
  }
}
```


## File: lib\features\dashboard\data\repositories\dashboard_repository_impl.dart
```dart
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/repositories/dashboard_repository.dart';

@LazySingleton(as: DashboardRepository)
class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardRemoteDataSource remoteDataSource;

  DashboardRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, DashboardSummary>> getDashboardSummary(String householdId) async {
    try {
      final summary = await remoteDataSource.getDashboardSummary(householdId);
      return Right(summary);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<Either<Failure, DashboardSummary>> watchDashboardSummary(String householdId) {
    return remoteDataSource.watchDashboardSummary(householdId).map(
      (summary) => Right<Failure, DashboardSummary>(summary),
    ).handleError((Object e) {
      return Left<Failure, DashboardSummary>(ServerFailure(message: e.toString()));
    });
  }
}
```


## File: lib\features\expense\data\datasources\expense_remote_data_source.dart
```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

abstract class ExpenseRemoteDataSource {
  Future<List<ExpenseModel>> getExpenses(String householdId, {String? category, DateTime? startDate, DateTime? endDate});
  Stream<List<ExpenseModel>> watchExpenses(String householdId);
  Future<ExpenseModel> getExpenseById(String householdId, String expenseId);
  Future<void> createExpense(ExpenseModel expense);
  Future<void> updateExpense(ExpenseModel expense);
  Future<void> deleteExpense(String householdId, String expenseId);
}

@LazySingleton(as: ExpenseRemoteDataSource)
class ExpenseRemoteDataSourceImpl implements ExpenseRemoteDataSource {
  final FirebaseFirestore firestore;

  ExpenseRemoteDataSourceImpl(this.firestore);

  CollectionReference<Map<String, dynamic>> _getCollection(String householdId) {
    return firestore.collection('households').doc(householdId).collection('expenses');
  }

  @override
  Future<List<ExpenseModel>> getExpenses(
    String householdId, {
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      Query<Map<String, dynamic>> query = _getCollection(householdId);

      if (category != null) {
        query = query.where('category', isEqualTo: category);
      }
      if (startDate != null) {
        query = query.where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate));
      }
      if (endDate != null) {
        query = query.where('date', isLessThanOrEqualTo: Timestamp.fromDate(endDate));
      }

      query = query.orderBy('date', descending: true);
      
      final snapshot = await query.get();
      return snapshot.docs.map((doc) => ExpenseModel.fromFirestore(doc)).toList();
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Stream<List<ExpenseModel>> watchExpenses(String householdId) {
    try {
      return _getCollection(householdId)
          .orderBy('date', descending: true)
          .snapshots(includeMetadataChanges: true)
          
          .map((snapshot) =>
              snapshot.docs.map((doc) => ExpenseModel.fromFirestore(doc)).toList());
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<ExpenseModel> getExpenseById(String householdId, String expenseId) async {
    try {
      final doc = await _getCollection(householdId).doc(expenseId).get();
      if (!doc.exists) {
        throw const ServerException(message: 'Expense not found');
      }
      return ExpenseModel.fromFirestore(doc);
    } catch (e) {
      if (e is ServerException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> createExpense(ExpenseModel expense) async {
    try {
      await _getCollection(expense.householdId).doc(expense.id).set(expense.toFirestore()).catchError((_) {}).timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> updateExpense(ExpenseModel expense) async {
    try {
      await _getCollection(expense.householdId).doc(expense.id).update(expense.toFirestore());
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> deleteExpense(String householdId, String expenseId) async {
    try {
      await _getCollection(householdId).doc(expenseId).delete().catchError((_) {}).timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}



```


## File: lib\features\expense\data\repositories\expense_repository_impl.dart
```dart
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/expense/data/datasources/expense_local_data_source.dart';
import 'package:homehq/features/expense/data/datasources/expense_remote_data_source.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';

@LazySingleton(as: ExpenseRepository)
class ExpenseRepositoryImpl implements ExpenseRepository {
  final ExpenseRemoteDataSource remoteDataSource;
  final ExpenseLocalDataSource localDataSource;

  ExpenseRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  @override
  Future<Either<Failure, List<Expense>>> getExpenses(
    String householdId, {
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final remoteExpenses = await remoteDataSource.getExpenses(
        householdId,
        category: category,
        startDate: startDate,
        endDate: endDate,
      );
      // Try to cache if full list (no filters)
      if (category == null && startDate == null && endDate == null) {
        await localDataSource.cacheExpenses(householdId, remoteExpenses);
      }
      return Right(remoteExpenses);
    } on ServerException catch (e) {
      try {
        final localExpenses = await localDataSource.getCachedExpenses(householdId);
        return Right(localExpenses);
      } on CacheException {
        return Left(ServerFailure(message: e.toString()));
      }
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
    Stream<Either<Failure, List<Expense>>> watchExpenses(String householdId) {
      return remoteDataSource.watchExpenses(householdId).map((models) {
        // Background cache update
        localDataSource.cacheExpenses(householdId, models);
        return Right<Failure, List<Expense>>(models);
      }).handleError((Object error) {
        // Changed 'e.toString()' to 'error.toString()'
        return Left<Failure, List<Expense>>(ServerFailure(message: error.toString()));
      });
    }

  @override
  Future<Either<Failure, Expense>> getExpenseById(String householdId, String expenseId) async {
    try {
      final expense = await remoteDataSource.getExpenseById(householdId, expenseId);
      return Right(expense);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.toString()));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> createExpense(Expense expense) async {
    try {
      await remoteDataSource.createExpense(ExpenseModel.fromEntity(expense));
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.toString()));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> updateExpense(Expense expense) async {
    try {
      await remoteDataSource.updateExpense(ExpenseModel.fromEntity(expense));
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.toString()));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteExpense(String householdId, String expenseId) async {
    try {
      await remoteDataSource.deleteExpense(householdId, expenseId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.toString()));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }
}
```


## File: lib\features\friends\data\datasources\friends_remote_data_source.dart
```dart
import 'package:homehq/core/error/exceptions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/features/friends/data/models/friend_model.dart';

abstract class FriendsRemoteDataSource {
  Future<void> sendFriendRequest(String currentUserId, String targetEmail);
  Future<void> sendFriendRequestByUid(String currentUserId, String targetUid);
  Future<void> acceptFriendRequest(String currentUserId, String friendId);
  Future<void> removeFriend(String currentUserId, String friendId);
  Stream<List<FriendModel>> watchFriends(String userId);
}

@LazySingleton(as: FriendsRemoteDataSource)
class FriendsRemoteDataSourceImpl implements FriendsRemoteDataSource {
  final FirebaseFirestore firestore;

  FriendsRemoteDataSourceImpl(this.firestore);

  @override
  Future<void> sendFriendRequestByUid(String currentUserId, String targetUid) async {
    if (currentUserId == targetUid) {
      throw const ServerException(message: 'Cannot send friend request to yourself');
    }

    final targetUserDoc = await firestore.collection('users').doc(targetUid).get();
    if (!targetUserDoc.exists) {
      throw const ServerException(message: 'User not found');
    }
    final targetUserData = targetUserDoc.data()!;

    final currentUserDoc = await firestore.collection('users').doc(currentUserId).get();
    if (!currentUserDoc.exists) {
      throw const ServerException(message: 'Current user not found');
    }
    final currentUserData = currentUserDoc.data()!;

    final batch = firestore.batch();

    final currentUserFriendRef = firestore
        .collection('users')
        .doc(currentUserId)
        .collection('friends')
        .doc(targetUid);
    
    batch.set(currentUserFriendRef, {
      'uid': targetUid,
      'email': targetUserData['email'] ?? '',
      'displayName': targetUserData['displayName'] ?? '',
      'photoUrl': targetUserData['photoUrl'] ?? '',
      'status': 'pending_sent',
    });

    final targetUserFriendRef = firestore
        .collection('users')
        .doc(targetUid)
        .collection('friends')
        .doc(currentUserId);

    batch.set(targetUserFriendRef, {
      'uid': currentUserId,
      'email': currentUserData['email'] ?? '',
      'displayName': currentUserData['displayName'] ?? '',
      'photoUrl': currentUserData['photoUrl'] ?? '',
      'status': 'pending_received',
    });

    await batch.commit();
  }

  @override
  Future<void> sendFriendRequest(String currentUserId, String targetEmail) async {
    // Look up user by email
    final QuerySnapshot<Map<String, dynamic>> usersSnapshot;
    if (targetEmail.contains('#')) {
      usersSnapshot = await firestore
          .collection('users')
          .where('username', isEqualTo: targetEmail.trim().toLowerCase())
          .limit(1)
          .get();
    } else {
      usersSnapshot = await firestore
          .collection('users')
          .where('email', isEqualTo: targetEmail.trim().toLowerCase())
          .limit(1)
          .get();
    }

    if (usersSnapshot.docs.isEmpty) {
      throw ServerException(message: 'No SettleSmart account found with that email or username. Make sure they have registered first!');
    }

    final targetUserDoc = usersSnapshot.docs.first;
    final targetUserId = targetUserDoc.id;
    final targetUserData = targetUserDoc.data();

    if (currentUserId == targetUserId) {
      throw ServerException(message: 'Cannot send friend request to yourself');
    }

    // Get current user data
    final currentUserDoc = await firestore.collection('users').doc(currentUserId).get();
    if (!currentUserDoc.exists) {
      throw ServerException(message: 'Current user not found');
    }
    final currentUserData = currentUserDoc.data()!;

    final batch = firestore.batch();

    // In current user's friends subcollection
    final currentUserFriendRef = firestore
        .collection('users')
        .doc(currentUserId)
        .collection('friends')
        .doc(targetUserId);
    
    batch.set(currentUserFriendRef, {
      'uid': targetUserId,
      'email': targetUserData['email'] ?? '',
      'displayName': targetUserData['displayName'] ?? '',
      'photoUrl': targetUserData['photoUrl'] ?? '',
      'status': 'pending_sent',
    });

    // In target user's friends subcollection
    final targetUserFriendRef = firestore
        .collection('users')
        .doc(targetUserId)
        .collection('friends')
        .doc(currentUserId);

    batch.set(targetUserFriendRef, {
      'uid': currentUserId,
      'email': currentUserData['email'] ?? '',
      'displayName': currentUserData['displayName'] ?? '',
      'photoUrl': currentUserData['photoUrl'] ?? '',
      'status': 'pending_received',
    });

    await batch.commit();
  }

  @override
  Future<void> acceptFriendRequest(String currentUserId, String friendId) async {
    final batch = firestore.batch();

    final currentUserFriendRef = firestore
        .collection('users')
        .doc(currentUserId)
        .collection('friends')
        .doc(friendId);
        
    batch.update(currentUserFriendRef, {'status': 'accepted'});

    final targetUserFriendRef = firestore
        .collection('users')
        .doc(friendId)
        .collection('friends')
        .doc(currentUserId);

    batch.update(targetUserFriendRef, {'status': 'accepted'});

    await batch.commit();
  }

  @override
  Future<void> removeFriend(String currentUserId, String friendId) async {
    final batch = firestore.batch();

    final currentUserFriendRef = firestore
        .collection('users')
        .doc(currentUserId)
        .collection('friends')
        .doc(friendId);
        
    batch.delete(currentUserFriendRef);

    final targetUserFriendRef = firestore
        .collection('users')
        .doc(friendId)
        .collection('friends')
        .doc(currentUserId);

    batch.delete(targetUserFriendRef);

    await batch.commit();
  }

  @override
  Stream<List<FriendModel>> watchFriends(String userId) {
    return firestore
        .collection('users')
        .doc(userId)
        .collection('friends')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => FriendModel.fromJson(doc.data())).toList();
    }).handleError((error) {
      if (error.toString().contains('RESOURCE_EXHAUSTED') || error.toString().contains('Quota exceeded')) {
        firestore.disableNetwork();
      }
      throw error;
    });
  }
}





```


## File: lib\features\friends\data\repositories\friends_repository_impl.dart
```dart
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/friends/data/datasources/friends_remote_data_source.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/friends/domain/repositories/friends_repository.dart';
import 'package:homehq/core/error/exceptions.dart';

@LazySingleton(as: FriendsRepository)
class FriendsRepositoryImpl implements FriendsRepository {
  final FriendsRemoteDataSource remoteDataSource;

  FriendsRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, void>> sendFriendRequestByUid(String currentUserId, String targetUid) async {
    try {
      await remoteDataSource.sendFriendRequestByUid(currentUserId, targetUid);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> sendFriendRequest(String currentUserId, String targetEmail) async {
    try {
      await remoteDataSource.sendFriendRequest(currentUserId, targetEmail);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> acceptFriendRequest(String currentUserId, String friendId) async {
    try {
      await remoteDataSource.acceptFriendRequest(currentUserId, friendId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> removeFriend(String currentUserId, String friendId) async {
    try {
      await remoteDataSource.removeFriend(currentUserId, friendId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<Either<Failure, List<Friend>>> watchFriends(String userId) {
    return remoteDataSource.watchFriends(userId).map((models) {
      return Right<Failure, List<Friend>>(models);
    }).handleError((e) {
      return Left<Failure, List<Friend>>(ServerFailure(message: e.toString()));
    });
  }
}






```


## File: lib\features\household\data\datasources\household_remote_data_source.dart
```dart
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:injectable/injectable.dart';
import '../models/household_member_model.dart';
import '../models/household_model.dart';

abstract class HouseholdRemoteDataSource {
  Future<HouseholdModel> createHousehold(String name, String currency);
  Future<HouseholdModel> joinHousehold(String inviteCode);
  Future<void> addFriendToHousehold(String friendId, String householdId);
  Future<void> leaveHousehold(String householdId);
  Future<List<HouseholdMemberModel>> getHouseholdMembers(String householdId);
  Future<void> setActiveHousehold(String householdId);
  Stream<HouseholdModel> watchHousehold(String householdId);
  Future<List<HouseholdModel>> getUserHouseholds();
}

@LazySingleton(as: HouseholdRemoteDataSource)
class HouseholdRemoteDataSourceImpl implements HouseholdRemoteDataSource {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  HouseholdRemoteDataSourceImpl(this._firestore, this._auth);

  String _generateInviteCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return String.fromCharCodes(Iterable.generate(
        6, (_) => chars.codeUnitAt(random.nextInt(chars.length))));
  }

  @override
  Future<HouseholdModel> createHousehold(String name, String currency) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(message: 'User not authenticated');

    final batch = _firestore.batch();
    final householdRef = _firestore.collection('households').doc();
    final userRef = _firestore.collection('users').doc(user.uid);

    final inviteCode = _generateInviteCode();
    final now = DateTime.now();

    final householdData = {
      'name': name,
      'inviteCode': inviteCode,
      'memberIds': [user.uid],
      'roles': {user.uid: 'admin'},
      'createdBy': user.uid,
      'createdAt': Timestamp.fromDate(now),
      'updatedAt': Timestamp.fromDate(now),
      'currency': currency,
    };

    batch.set(householdRef, householdData);
    batch.update(userRef, {
      'householdIds': FieldValue.arrayUnion([householdRef.id]),
      'activeHouseholdId': householdRef.id,
    });

    await batch.commit();

    final docSnapshot = await householdRef.get();
    return HouseholdModel.fromFirestore(docSnapshot);
  }

  @override
  Future<HouseholdModel> joinHousehold(String inviteCode) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(message: 'User not authenticated');

    final querySnapshot = await _firestore
        .collection('households')
        .where('inviteCode', isEqualTo: inviteCode)
        .limit(1)
        .get();

    if (querySnapshot.docs.isEmpty) {
      throw const ServerException(message: 'Invalid invite code');
    }

    final householdDoc = querySnapshot.docs.first;
    final householdId = householdDoc.id;

    final batch = _firestore.batch();
    final userRef = _firestore.collection('users').doc(user.uid);

    batch.update(householdDoc.reference, {
      'memberIds': FieldValue.arrayUnion([user.uid]),
      'roles.${user.uid}': 'member',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.update(userRef, {
      'householdIds': FieldValue.arrayUnion([householdId]),
    });

    await batch.commit();

    final updatedDoc = await householdDoc.reference.get();
    return HouseholdModel.fromFirestore(updatedDoc);
  }

  @override
  Future<void> addFriendToHousehold(String friendId, String householdId) async {
    final batch = _firestore.batch();
    final householdRef = _firestore.collection('households').doc(householdId);
    final userRef = _firestore.collection('users').doc(friendId);

    batch.update(householdRef, {
      'memberIds': FieldValue.arrayUnion([friendId]),
      'roles.$friendId': 'member',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.update(userRef, {
      'householdIds': FieldValue.arrayUnion([householdId]),
    });

    await batch.commit();
  }

  @override
    Future<void> leaveHousehold(String householdId) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(message: 'User not authenticated');

    final householdRef = _firestore.collection('households').doc(householdId);
    final userRef = _firestore.collection('users').doc(user.uid);

    return _firestore.runTransaction((transaction) async {
      final householdDoc = await transaction.get(householdRef);
      final userDoc = await transaction.get(userRef);
      
      if (!householdDoc.exists) throw const ServerException(message: 'Household not found');

      final List<dynamic> memberIds = householdDoc.data()?['memberIds'] as List<dynamic>? ?? [];
      
      if (memberIds.length <= 1) {
        transaction.delete(householdRef);
      } else {
        transaction.update(householdRef, {
          'memberIds': FieldValue.arrayRemove([user.uid]),
          'roles.${user.uid}': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      Map<String, dynamic> userUpdates = {
        'householdIds': FieldValue.arrayRemove([householdId]),
      };
      
      if (userDoc.exists && userDoc.data()?['activeHouseholdId'] == householdId) {
        final List<dynamic> remainingIds = (userDoc.data()?['householdIds'] as List<dynamic>? ?? [])
            .where((id) => id != householdId)
            .toList();
        userUpdates['activeHouseholdId'] = remainingIds.isNotEmpty ? remainingIds.first : null;
      }
      
      transaction.update(userRef, userUpdates);
    });
  }

  @override
  Future<List<HouseholdMemberModel>> getHouseholdMembers(String householdId) async {
    final householdDoc = await _firestore.collection('households').doc(householdId).get();
    if (!householdDoc.exists) throw const ServerException(message: 'Household not found');

    final memberIds = List<String>.from(householdDoc.data()?['memberIds'] as List<dynamic>? ?? []);
    final roles = Map<String, String>.from(householdDoc.data()?['roles'] as Map<dynamic, dynamic>? ?? {});
    
    if (memberIds.isEmpty) return [];

    final usersSnapshot = await _firestore
        .collection('users')
        .where(FieldPath.documentId, whereIn: memberIds)
        .get();

    return usersSnapshot.docs.map((doc) {
      final role = roles[doc.id] ?? 'member';
      return HouseholdMemberModel.fromFirestore(doc, role);
    }).toList();
  }

  @override
  Future<void> setActiveHousehold(String householdId) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(message: 'User not authenticated');

    await _firestore.collection('users').doc(user.uid).update({
      'activeHouseholdId': householdId,
    });
  }

  @override
  Stream<HouseholdModel> watchHousehold(String householdId) {
    return _firestore
        .collection('households')
        .doc(householdId)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) {
        throw const ServerException(message: 'Household not found');
      }
      return HouseholdModel.fromFirestore(snapshot);
    });
  }

  @override
  Future<List<HouseholdModel>> getUserHouseholds() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(message: 'User not authenticated');

    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    if (!userDoc.exists) throw const ServerException(message: 'User not found');

    final householdIds = List<String>.from(userDoc.data()?['householdIds'] as List<dynamic>? ?? []);
    if (householdIds.isEmpty) return [];

    final householdsSnapshot = await _firestore
        .collection('households')
        .where(FieldPath.documentId, whereIn: householdIds)
        .get();

    return householdsSnapshot.docs
        .map((doc) => HouseholdModel.fromFirestore(doc))
        .toList();
  }
}









```


## File: lib\features\household\data\repositories\household_repository_impl.dart
```dart
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:injectable/injectable.dart';
import '../../domain/entities/household.dart';
import '../../domain/entities/household_member.dart';
import '../../domain/repositories/household_repository.dart';
import '../datasources/household_remote_data_source.dart';

@LazySingleton(as: HouseholdRepository)
class HouseholdRepositoryImpl implements HouseholdRepository {
  final HouseholdRemoteDataSource remoteDataSource;

  HouseholdRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, Household>> createHousehold(String name, String currency) async {
    try {
      final model = await remoteDataSource.createHousehold(name, currency);
      return Right(model);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Household>> joinHousehold(String inviteCode) async {
    try {
      final model = await remoteDataSource.joinHousehold(inviteCode);
      return Right(model);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addFriendToHousehold(String friendId, String householdId) async {
    try {
      await remoteDataSource.addFriendToHousehold(friendId, householdId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'Failed to add friend to household'));
    }
  }

  @override
  Future<Either<Failure, void>> leaveHousehold(String householdId) async {
    try {
      await remoteDataSource.leaveHousehold(householdId);
      return const Right(null);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<HouseholdMember>>> getHouseholdMembers(String householdId) async {
    try {
      final models = await remoteDataSource.getHouseholdMembers(householdId);
      return Right(models);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> setActiveHousehold(String householdId) async {
    try {
      await remoteDataSource.setActiveHousehold(householdId);
      return const Right(null);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<Either<Failure, Household>> watchHousehold(String householdId) {
    return remoteDataSource.watchHousehold(householdId).map<Either<Failure, Household>>(
      (model) => Right(model),
    ).handleError((error) {
      if (error is AuthException) {
        return Left(AuthFailure(message: error.message));
      }
      return Left(ServerFailure(message: error.toString()));
    });
  }

  @override
  Future<Either<Failure, List<Household>>> getUserHouseholds() async {
    try {
      final models = await remoteDataSource.getUserHouseholds();
      return Right(models);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }
}



```


## File: lib\firebase_options.dart
```dart
// File generated by FlutterFire CLI.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDrTJoIrSn25pdMOl0ckq_-Dh5OYnNitxI',
    appId: '1:918753050625:android:ce8df3b75a0bb1ae210000',
    messagingSenderId: '918753050625',
    projectId: 'homehq-app-4f691',
    storageBucket: 'homehq-app-4f691.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAP3THU_YVnicq2BB6xAorplIMQQeDbYH4',
    appId: '1:918753050625:ios:5fb2b6debaf04493210000',
    messagingSenderId: '918753050625',
    projectId: 'homehq-app-4f691',
    storageBucket: 'homehq-app-4f691.firebasestorage.app',
    iosBundleId: 'com.sherry.homehq',
  );
}
```



## File: lib\main.dart
" " "dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'core/di/injection.dart';
import 'app.dart';
import 'core/services/firebase_messaging_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Lock to portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  // Initialize Hive and open boxes
  await Hive.initFlutter();
  await Hive.openBox('expenses_box');
  await Hive.openBox('settings_box');
  
  // Initialize dependency injection
  await configureDependencies();

  // Initialize FCM
  FirebaseMessagingService.init().catchError((e) => debugPrint('FCM Init Error: $e'));
  
    FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint(details.toString());
  };
  
  PlatformDispatcher.instance.onError = (error, stack) { debugPrint(error.toString()); return true; };
  
  runApp(const SettleSmartApp());

}


" " "

