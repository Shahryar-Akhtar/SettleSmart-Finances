import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failures.dart';
import '../entities/app_user.dart';

abstract class AuthRepository {
  Stream<AppUser?> get authStateChanges;
  
  Future<Either<Failure, AppUser>> signInWithEmail(String email, String password);
  
  Future<Either<Failure, AppUser>> signInWithGoogle();
  
  Future<Either<Failure, AppUser>> signInWithApple();
  
  Future<Either<Failure, AppUser>> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  });
  
  Future<Either<Failure, void>> signOut();
  
  Future<Either<Failure, void>> resetPassword(String email);
  
  Future<Either<Failure, void>> deleteAccount();
  
  Future<Either<Failure, AppUser>> getCurrentUser();
  Stream<AppUser> watchCurrentUser(String uid);
  Future<Either<Failure, AppUser>> updateProfile({String? displayName, String? username, dynamic photoFile});
}



