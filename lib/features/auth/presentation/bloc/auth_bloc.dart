import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;
import '../../../../core/usecases/usecase.dart';
import '../../data/models/user_model.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/sign_in_with_email.dart';
import '../../domain/usecases/sign_in_with_google.dart';
import '../../domain/usecases/sign_in_with_apple.dart';
import '../../domain/usecases/sign_up_with_email.dart';
import '../../domain/usecases/sign_out.dart';
import '../../domain/usecases/reset_password.dart';
import '../../domain/usecases/delete_account.dart';
import '../../domain/usecases/update_profile.dart';
import '../../../../core/services/firebase_messaging_service.dart';
import '../../../../core/services/subscription_service.dart';
import '../../../../core/services/chore_reminder_service.dart';
import '../../../../core/services/plan_selection_gate_service.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../expense/domain/utils/expense_cache_manager.dart';
import '../../../budget/services/budget_service.dart';
import '../../../mascot/core/mascot_session_manager.dart';

part 'auth_event.dart';
part 'auth_state.dart';

@injectable
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;
  final SignInWithEmail _signInWithEmail;
  final SignInWithGoogle _signInWithGoogle;
  final SignInWithApple _signInWithApple;
  final SignUpWithEmail _signUpWithEmail;
  final SignOut _signOut;
  final ResetPassword _resetPassword;

  final DeleteAccount _deleteAccount;
  final UpdateProfile _updateProfile;

  StreamSubscription<AppUser?>? _authStateSubscription;
  StreamSubscription<AppUser>? _firestoreSubscription;

  static AuthState _getInitialState() {
    try {
      final box = Hive.box('settings_box');
      final raw = box.get('cached_user_profile');
      if (raw != null) {
        UserModel? user;
        if (raw is String) {
          user = UserModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        } else if (raw is Map) {
          user = UserModel.fromJson(Map<String, dynamic>.from(raw));
        }
        if (user != null && user.uid.isNotEmpty) {
          return Authenticated(user);
        }
      }
    } catch (_) {}
    return const AuthInitial();
  }

  AuthBloc(
    this._authRepository,
    this._signInWithEmail,
    this._signInWithGoogle,
    this._signInWithApple,
    this._signUpWithEmail,
    this._signOut,
    this._resetPassword,
    this._deleteAccount,
    this._updateProfile,
  ) : super(_getInitialState()) {
    on<AuthCheckRequested>(_onAuthCheckRequested);
    on<AuthStateChanged>(_onAuthStateChanged);
    on<SignInWithEmailRequested>(_onSignInWithEmailRequested);
    on<SignInWithGoogleRequested>(_onSignInWithGoogleRequested);
    on<SignInWithAppleRequested>(_onSignInWithAppleRequested);
    on<SignUpRequested>(_onSignUpRequested);
    on<SignOutRequested>(_onSignOutRequested);
    on<ResetPasswordRequested>(_onResetPasswordRequested);
    on<DeleteAccountRequested>(_onDeleteAccountRequested);
    on<UpdateProfileRequested>(_onUpdateProfileRequested);

    final initial = state;
    if (initial is Authenticated) {
      MascotSessionManager.activateUserSync(initial.user.uid);
      _setupUserListeners(initial.user);
    } else {
      MascotSessionManager.activateGuestSync();
    }

    _authStateSubscription = _authRepository.authStateChanges.listen((user) {
      add(AuthStateChanged(user));
    });
  }

  @override
  Future<void> close() {
    _authStateSubscription?.cancel();
    _firestoreSubscription?.cancel();
    return super.close();
  }

  void _setupUserListeners(AppUser user) {
    SubscriptionService.login(user.uid);
    FirebaseMessagingService.init();
    if (user.photoUrl != null && user.photoUrl!.startsWith('http')) {
      unawaited(ImageUtils.cacheAvatarUrl(user.photoUrl!));
    }
    unawaited(MascotSessionManager.activateUser(user.uid));
    
    _firestoreSubscription?.cancel();
    _firestoreSubscription = _authRepository.watchCurrentUser(user.uid).listen((updatedUser) {
      if (!isClosed) {
        add(AuthStateChanged(updatedUser));
      }
    });
  }

  void _onAuthCheckRequested(AuthCheckRequested event, Emitter<AuthState> emit) {
    emit(const AuthLoading());
  }

  Future<void> _onAuthStateChanged(AuthStateChanged event, Emitter<AuthState> emit) async {
    // Ignore premature stream updates if an explicit auth operation is currently running.
    // The explicit operation (e.g. Google Sign In) will emit the final, fully-formed user state when done.
    if (state is AuthLoading) return;

    if (event.user != null) {
      final isAlreadyAuthenticated = state is Authenticated && (state as Authenticated).user.uid == event.user!.uid;
      if (!isAlreadyAuthenticated) {
        await MascotSessionManager.activateUser(event.user!.uid);
        _setupUserListeners(event.user!);
      }
      emit(Authenticated(event.user!));
    } else {
      // Check if session still exists in Supabase or if a cached profile exists locally
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        // Active session exists; do NOT log out while offline or during transient network drops
        return;
      }
      final box = Hive.box('settings_box');
      if (box.containsKey('cached_user_profile')) {
        // Cached profile still exists; do NOT wipe on transient stream nulls
        return;
      }
      _firestoreSubscription?.cancel();
      // Preserve the VerificationEmailSent state so the UI can show the success message
      // and navigate cleanly, instead of being instantly overwritten by Unauthenticated.
      if (state is! VerificationEmailSent) {
        SubscriptionService.logout();
        await BudgetService.clearUserData();
        await _clearUserExpensesPreservingDemo();
        await MascotSessionManager.activateGuest();
        emit(const Unauthenticated());
      }
    }
  }

  Future<void> _onSignInWithEmailRequested(SignInWithEmailRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signInWithEmail(SignInWithEmailParams(email: event.email, password: event.password));
    await result.fold<Future<void>>(
      (failure) async => emit(AuthError(failure.message)),
      (user) async {
        await MascotSessionManager.activateUser(user.uid);
        _setupUserListeners(user);
        emit(Authenticated(user));
      },
    );
  }

  Future<void> _onSignInWithGoogleRequested(SignInWithGoogleRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signInWithGoogle(const NoParams());
    await result.fold<Future<void>>(
      (failure) async {
        if (failure.message != 'Google sign in cancelled') {
          emit(AuthError(failure.message));
        } else {
          await MascotSessionManager.activateGuest();
          emit(const Unauthenticated());
        }
      },
      (user) async {
        await MascotSessionManager.activateUser(user.uid);
        _setupUserListeners(user);
        emit(Authenticated(user));
      },
    );
  }

  Future<void> _onSignInWithAppleRequested(SignInWithAppleRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signInWithApple(const NoParams());
    await result.fold<Future<void>>(
      (failure) async => emit(AuthError(failure.message)),
      (user) async {
        await MascotSessionManager.activateUser(user.uid);
        _setupUserListeners(user);
        emit(Authenticated(user));
      },
    );
  }

  Future<void> _onSignUpRequested(SignUpRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signUpWithEmail(SignUpWithEmailParams(
      name: event.name,
      email: event.email,
      password: event.password,
    ));
    await result.fold<Future<void>>(
      (failure) async => emit(AuthError(failure.message)),
      (user) async {
        await PlanSelectionGateService.markPending(
          user.uid,
          email: event.email.isNotEmpty ? event.email : user.email,
        );
        final session = Supabase.instance.client.auth.currentSession;
        if (session != null) {
          await MascotSessionManager.activateUser(user.uid);
          _setupUserListeners(user);
          emit(Authenticated(user));
        } else {
          emit(const VerificationEmailSent(
            'Account created! A verification email has been sent. Please check your inbox and spam folder, then sign in.',
          ));
        }
      },
    );
  }

  Future<void> _onSignOutRequested(SignOutRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    _firestoreSubscription?.cancel();
    try {
      await ChoreReminderService.cancelAllReminders();
    } catch (_) {}
    unawaited(SubscriptionService.logout());
    await BudgetService.clearUserData();
    await _clearUserExpensesPreservingDemo();
    try {
      if (Hive.isBoxOpen('settings_box')) {
        final box = Hive.box<dynamic>('settings_box');
        await box.delete('cached_user_profile');
        await box.delete('cached_households');
        await box.delete('last_active_household_id');
      }
    } catch (_) {}
    ExpenseCacheManager.clear();
    try {
      await _signOut(const NoParams());
    } catch (e) {
      debugPrint('Error signing out remotely: $e');
    }
    await MascotSessionManager.activateGuest();
    emit(const Unauthenticated());
  }

  Future<void> _onResetPasswordRequested(ResetPasswordRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _resetPassword(event.email);
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) => emit(const PasswordResetSent()),
    );
  }

  Future<void> _onDeleteAccountRequested(DeleteAccountRequested event, Emitter<AuthState> emit) async {
    final deletedUser = state is Authenticated ? (state as Authenticated).user : null;
    emit(const AuthLoading());
    try {
      await ChoreReminderService.cancelAllReminders();
    } catch (_) {}
    unawaited(SubscriptionService.logout());
    await BudgetService.clearUserData();
    await _clearUserExpensesPreservingDemo();
    final result = await _deleteAccount(const NoParams());
    await result.fold<Future<void>>(
      (failure) async => emit(AuthError(failure.message)),
      (_) async {
        if (deletedUser != null) {
          await PlanSelectionGateService.clearForUser(
            deletedUser.uid,
            email: deletedUser.email,
          );
        }
        await MascotSessionManager.activateGuest();
        emit(const Unauthenticated());
      },
    );
  }

  static Future<void> _clearUserExpensesPreservingDemo() async {
    try {
      dynamic demoExpenses;
      if (Hive.isBoxOpen('expenses_box')) {
        demoExpenses = Hive.box<dynamic>('expenses_box').get('cached_expenses_demo');
      }
      if (demoExpenses == null && Hive.isBoxOpen('settings_box')) {
        demoExpenses = Hive.box<dynamic>('settings_box').get('cached_expenses_demo');
      }
      if (Hive.isBoxOpen('expenses_box')) {
        final box = Hive.box<dynamic>('expenses_box');
        await box.clear();
        if (demoExpenses != null) {
          await box.put('cached_expenses_demo', demoExpenses);
        }
      }
    } catch (_) {}
  }

  Future<void> _onUpdateProfileRequested(
    UpdateProfileRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is Authenticated) {
      emit(AuthLoading((state as Authenticated).user));
    } else {
      emit(const AuthLoading());
    }
    final result = await _updateProfile(UpdateProfileParams(
      displayName: event.displayName,
      username: event.username,
      photoFile: event.photoFile,
    ));
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) {
        emit(Authenticated(user));
      },
    );
  }
}






