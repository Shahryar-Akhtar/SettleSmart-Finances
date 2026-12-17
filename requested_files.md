

=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\core\di\injection.config.dart ===
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:cloud_firestore/cloud_firestore.dart' as _i974;
import 'package:firebase_auth/firebase_auth.dart' as _i59;
import 'package:firebase_storage/firebase_storage.dart' as _i457;
import 'package:get_it/get_it.dart' as _i174;
import 'package:google_sign_in/google_sign_in.dart' as _i116;
import 'package:hive_ce/hive.dart' as _i738;
import 'package:injectable/injectable.dart' as _i526;

import '../../features/auth/data/datasources/auth_remote_data_source.dart'
    as _i107;
import '../../features/auth/data/repositories/auth_repository_impl.dart'
    as _i153;
import '../../features/auth/domain/repositories/auth_repository.dart' as _i787;
import '../../features/auth/domain/usecases/delete_account.dart' as _i444;
import '../../features/auth/domain/usecases/reset_password.dart' as _i1066;
import '../../features/auth/domain/usecases/sign_in_with_apple.dart' as _i263;
import '../../features/auth/domain/usecases/sign_in_with_email.dart' as _i485;
import '../../features/auth/domain/usecases/sign_in_with_google.dart' as _i692;
import '../../features/auth/domain/usecases/sign_out.dart' as _i568;
import '../../features/auth/domain/usecases/sign_up_with_email.dart' as _i460;
import '../../features/auth/domain/usecases/update_profile.dart' as _i340;
import '../../features/auth/presentation/bloc/auth_bloc.dart' as _i797;
import '../../features/chore/data/datasources/chore_remote_data_source.dart'
    as _i192;
import '../../features/chore/data/repositories/chore_repository_impl.dart'
    as _i408;
import '../../features/chore/domain/repositories/chore_repository.dart'
    as _i466;
import '../../features/chore/domain/usecases/create_chore.dart' as _i605;
import '../../features/chore/domain/usecases/delete_chore.dart' as _i830;
import '../../features/chore/domain/usecases/get_chores.dart' as _i358;
import '../../features/chore/domain/usecases/toggle_chore.dart' as _i196;
import '../../features/chore/domain/usecases/update_chore.dart' as _i667;
import '../../features/chore/domain/usecases/watch_chores.dart' as _i626;
import '../../features/chore/presentation/bloc/chore_form_bloc.dart' as _i18;
import '../../features/chore/presentation/bloc/chore_list_bloc.dart' as _i635;
import '../../features/dashboard/data/datasources/dashboard_remote_data_source.dart'
    as _i258;
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart'
    as _i509;
import '../../features/dashboard/domain/repositories/dashboard_repository.dart'
    as _i665;
import '../../features/dashboard/domain/usecases/get_dashboard_summary.dart'
    as _i962;
import '../../features/dashboard/domain/usecases/watch_dashboard_summary.dart'
    as _i76;
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart'
    as _i652;
import '../../features/expense/data/datasources/expense_local_data_source.dart'
    as _i1029;
import '../../features/expense/data/datasources/expense_remote_data_source.dart'
    as _i66;
import '../../features/expense/data/repositories/expense_repository_impl.dart'
    as _i587;
import '../../features/expense/domain/repositories/expense_repository.dart'
    as _i31;
import '../../features/expense/domain/usecases/create_expense.dart' as _i365;
import '../../features/expense/domain/usecases/delete_expense.dart' as _i693;
import '../../features/expense/domain/usecases/get_balances.dart' as _i939;
import '../../features/expense/domain/usecases/get_expenses.dart' as _i280;
import '../../features/expense/domain/usecases/update_expense.dart' as _i262;
import '../../features/expense/domain/usecases/watch_expenses.dart' as _i166;
import '../../features/expense/presentation/bloc/balance_bloc.dart' as _i853;
import '../../features/expense/presentation/bloc/expense_form_bloc.dart'
    as _i1065;
import '../../features/expense/presentation/bloc/expense_list_bloc.dart'
    as _i958;
import '../../features/friends/data/datasources/friends_remote_data_source.dart'
    as _i815;
import '../../features/friends/data/repositories/friends_repository_impl.dart'
    as _i120;
import '../../features/friends/domain/repositories/friends_repository.dart'
    as _i30;
import '../../features/friends/domain/usecases/accept_friend_request.dart'
    as _i187;
import '../../features/friends/domain/usecases/remove_friend.dart' as _i501;
import '../../features/friends/domain/usecases/send_friend_request.dart'
    as _i34;
import '../../features/friends/domain/usecases/send_friend_request_by_uid.dart'
    as _i946;
import '../../features/friends/domain/usecases/watch_friends.dart' as _i260;
import '../../features/friends/presentation/bloc/friends_bloc.dart' as _i1033;
import '../../features/household/data/datasources/household_remote_data_source.dart'
    as _i960;
import '../../features/household/data/repositories/household_repository_impl.dart'
    as _i244;
import '../../features/household/domain/repositories/household_repository.dart'
    as _i385;
import '../../features/household/domain/usecases/add_friend_to_household.dart'
    as _i404;
import '../../features/household/domain/usecases/create_household.dart'
    as _i359;
import '../../features/household/domain/usecases/get_household_members.dart'
    as _i200;
import '../../features/household/domain/usecases/get_user_households.dart'
    as _i486;
import '../../features/household/domain/usecases/join_household.dart' as _i7;
import '../../features/household/domain/usecases/leave_household.dart' as _i327;
import '../../features/household/domain/usecases/set_active_household.dart'
    as _i758;
import '../../features/household/domain/usecases/watch_household.dart' as _i451;
import '../../features/household/presentation/bloc/household_bloc.dart'
    as _i186;
import '../../features/settings/presentation/bloc/settings_bloc.dart' as _i585;
import 'firebase_module.dart' as _i616;
import 'register_module.dart' as _i291;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final firebaseModule = _$FirebaseModule();
    final registerModule = _$RegisterModule();
    gh.lazySingleton<_i59.FirebaseAuth>(() => firebaseModule.firebaseAuth);
    gh.lazySingleton<_i974.FirebaseFirestore>(() => firebaseModule.firestore);
    gh.lazySingleton<_i457.FirebaseStorage>(
      () => firebaseModule.firebaseStorage,
    );
    gh.lazySingleton<_i116.GoogleSignIn>(() => registerModule.googleSignIn);
    gh.lazySingleton<_i738.Box<dynamic>>(() => registerModule.expenseBox);
    gh.lazySingleton<_i1029.ExpenseLocalDataSource>(
      () => _i1029.ExpenseLocalDataSourceImpl(gh<_i738.Box<dynamic>>()),
    );
    gh.lazySingleton<_i738.Box<dynamic>>(
      () => registerModule.settingsBox,
      instanceName: 'settingsBox',
    );
    gh.factory<_i585.SettingsBloc>(
      () => _i585.SettingsBloc(
        gh<_i738.Box<dynamic>>(instanceName: 'settingsBox'),
      ),
    );
    gh.lazySingleton<_i107.AuthRemoteDataSource>(
      () => _i107.AuthRemoteDataSourceImpl(
        gh<_i59.FirebaseAuth>(),
        gh<_i974.FirebaseFirestore>(),
        gh<_i116.GoogleSignIn>(),
      ),
    );
    gh.lazySingleton<_i66.ExpenseRemoteDataSource>(
      () => _i66.ExpenseRemoteDataSourceImpl(gh<_i974.FirebaseFirestore>()),
    );
    gh.lazySingleton<_i815.FriendsRemoteDataSource>(
      () => _i815.FriendsRemoteDataSourceImpl(gh<_i974.FirebaseFirestore>()),
    );
    gh.lazySingleton<_i192.ChoreRemoteDataSource>(
      () => _i192.ChoreRemoteDataSourceImpl(gh<_i974.FirebaseFirestore>()),
    );
    gh.lazySingleton<_i30.FriendsRepository>(
      () => _i120.FriendsRepositoryImpl(gh<_i815.FriendsRemoteDataSource>()),
    );
    gh.lazySingleton<_i960.HouseholdRemoteDataSource>(
      () => _i960.HouseholdRemoteDataSourceImpl(
        gh<_i974.FirebaseFirestore>(),
        gh<_i59.FirebaseAuth>(),
      ),
    );
    gh.lazySingleton<_i787.AuthRepository>(
      () => _i153.AuthRepositoryImpl(gh<_i107.AuthRemoteDataSource>()),
    );
    gh.lazySingleton<_i258.DashboardRemoteDataSource>(
      () => _i258.DashboardRemoteDataSourceImpl(gh<_i974.FirebaseFirestore>()),
    );
    gh.lazySingleton<_i385.HouseholdRepository>(
      () =>
          _i244.HouseholdRepositoryImpl(gh<_i960.HouseholdRemoteDataSource>()),
    );
    gh.lazySingleton<_i466.ChoreRepository>(
      () => _i408.ChoreRepositoryImpl(gh<_i192.ChoreRemoteDataSource>()),
    );
    gh.factory<_i444.DeleteAccount>(
      () => _i444.DeleteAccount(gh<_i787.AuthRepository>()),
    );
    gh.factory<_i1066.ResetPassword>(
      () => _i1066.ResetPassword(gh<_i787.AuthRepository>()),
    );
    gh.factory<_i263.SignInWithApple>(
      () => _i263.SignInWithApple(gh<_i787.AuthRepository>()),
    );
    gh.factory<_i485.SignInWithEmail>(
      () => _i485.SignInWithEmail(gh<_i787.AuthRepository>()),
    );
    gh.factory<_i692.SignInWithGoogle>(
      () => _i692.SignInWithGoogle(gh<_i787.AuthRepository>()),
    );
    gh.factory<_i568.SignOut>(() => _i568.SignOut(gh<_i787.AuthRepository>()));
    gh.factory<_i460.SignUpWithEmail>(
      () => _i460.SignUpWithEmail(gh<_i787.AuthRepository>()),
    );
    gh.factory<_i340.UpdateProfile>(
      () => _i340.UpdateProfile(gh<_i787.AuthRepository>()),
    );
    gh.lazySingleton<_i31.ExpenseRepository>(
      () => _i587.ExpenseRepositoryImpl(
        remoteDataSource: gh<_i66.ExpenseRemoteDataSource>(),
        localDataSource: gh<_i1029.ExpenseLocalDataSource>(),
      ),
    );
    gh.factory<_i365.CreateExpense>(
      () => _i365.CreateExpense(gh<_i31.ExpenseRepository>()),
    );
    gh.factory<_i693.DeleteExpense>(
      () => _i693.DeleteExpense(gh<_i31.ExpenseRepository>()),
    );
    gh.factory<_i280.GetExpenses>(
      () => _i280.GetExpenses(gh<_i31.ExpenseRepository>()),
    );
    gh.factory<_i262.UpdateExpense>(
      () => _i262.UpdateExpense(gh<_i31.ExpenseRepository>()),
    );
    gh.factory<_i166.WatchExpenses>(
      () => _i166.WatchExpenses(gh<_i31.ExpenseRepository>()),
    );
    gh.factory<_i939.GetBalances>(
      () => _i939.GetBalances(
        gh<_i31.ExpenseRepository>(),
        gh<_i385.HouseholdRepository>(),
      ),
    );
    gh.factory<_i605.CreateChore>(
      () => _i605.CreateChore(gh<_i466.ChoreRepository>()),
    );
    gh.factory<_i830.DeleteChore>(
      () => _i830.DeleteChore(gh<_i466.ChoreRepository>()),
    );
    gh.factory<_i358.GetChores>(
      () => _i358.GetChores(gh<_i466.ChoreRepository>()),
    );
    gh.factory<_i196.ToggleChore>(
      () => _i196.ToggleChore(gh<_i466.ChoreRepository>()),
    );
    gh.factory<_i667.UpdateChore>(
      () => _i667.UpdateChore(gh<_i466.ChoreRepository>()),
    );
    gh.factory<_i626.WatchChores>(
      () => _i626.WatchChores(gh<_i466.ChoreRepository>()),
    );
    gh.lazySingleton<_i665.DashboardRepository>(
      () =>
          _i509.DashboardRepositoryImpl(gh<_i258.DashboardRemoteDataSource>()),
    );
    gh.factory<_i187.AcceptFriendRequest>(
      () => _i187.AcceptFriendRequest(gh<_i30.FriendsRepository>()),
    );
    gh.factory<_i501.RemoveFriend>(
      () => _i501.RemoveFriend(gh<_i30.FriendsRepository>()),
    );
    gh.factory<_i34.SendFriendRequest>(
      () => _i34.SendFriendRequest(gh<_i30.FriendsRepository>()),
    );
    gh.factory<_i946.SendFriendRequestByUid>(
      () => _i946.SendFriendRequestByUid(gh<_i30.FriendsRepository>()),
    );
    gh.factory<_i260.WatchFriends>(
      () => _i260.WatchFriends(gh<_i30.FriendsRepository>()),
    );
    gh.factory<_i404.AddFriendToHousehold>(
      () => _i404.AddFriendToHousehold(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i359.CreateHousehold>(
      () => _i359.CreateHousehold(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i200.GetHouseholdMembers>(
      () => _i200.GetHouseholdMembers(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i486.GetUserHouseholds>(
      () => _i486.GetUserHouseholds(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i7.JoinHousehold>(
      () => _i7.JoinHousehold(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i327.LeaveHousehold>(
      () => _i327.LeaveHousehold(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i758.SetActiveHousehold>(
      () => _i758.SetActiveHousehold(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i451.WatchHousehold>(
      () => _i451.WatchHousehold(gh<_i385.HouseholdRepository>()),
    );
    gh.factory<_i1065.ExpenseFormBloc>(
      () => _i1065.ExpenseFormBloc(
        gh<_i365.CreateExpense>(),
        gh<_i262.UpdateExpense>(),
      ),
    );
    gh.factory<_i18.ChoreFormBloc>(
      () =>
          _i18.ChoreFormBloc(gh<_i605.CreateChore>(), gh<_i667.UpdateChore>()),
    );
    gh.factory<_i186.HouseholdBloc>(
      () => _i186.HouseholdBloc(
        createHousehold: gh<_i359.CreateHousehold>(),
        joinHousehold: gh<_i7.JoinHousehold>(),
        leaveHousehold: gh<_i327.LeaveHousehold>(),
        getHouseholdMembers: gh<_i200.GetHouseholdMembers>(),
        setActiveHousehold: gh<_i758.SetActiveHousehold>(),
        watchHousehold: gh<_i451.WatchHousehold>(),
        getUserHouseholds: gh<_i486.GetUserHouseholds>(),
        addFriendToHousehold: gh<_i404.AddFriendToHousehold>(),
      ),
    );
    gh.factory<_i635.ChoreListBloc>(
      () => _i635.ChoreListBloc(
        gh<_i358.GetChores>(),
        gh<_i626.WatchChores>(),
        gh<_i830.DeleteChore>(),
        gh<_i196.ToggleChore>(),
      ),
    );
    gh.factory<_i797.AuthBloc>(
      () => _i797.AuthBloc(
        gh<_i787.AuthRepository>(),
        gh<_i485.SignInWithEmail>(),
        gh<_i692.SignInWithGoogle>(),
        gh<_i263.SignInWithApple>(),
        gh<_i460.SignUpWithEmail>(),
        gh<_i568.SignOut>(),
        gh<_i1066.ResetPassword>(),
        gh<_i444.DeleteAccount>(),
        gh<_i340.UpdateProfile>(),
      ),
    );
    gh.factory<_i958.ExpenseListBloc>(
      () => _i958.ExpenseListBloc(
        gh<_i280.GetExpenses>(),
        gh<_i166.WatchExpenses>(),
        gh<_i693.DeleteExpense>(),
      ),
    );
    gh.factory<_i853.BalanceBloc>(
      () => _i853.BalanceBloc(gh<_i939.GetBalances>()),
    );
    gh.factory<_i962.GetDashboardSummary>(
      () => _i962.GetDashboardSummary(gh<_i665.DashboardRepository>()),
    );
    gh.factory<_i76.WatchDashboardSummary>(
      () => _i76.WatchDashboardSummary(gh<_i665.DashboardRepository>()),
    );
    gh.factory<_i652.DashboardBloc>(
      () => _i652.DashboardBloc(
        gh<_i962.GetDashboardSummary>(),
        gh<_i76.WatchDashboardSummary>(),
      ),
    );
    gh.factory<_i1033.FriendsBloc>(
      () => _i1033.FriendsBloc(
        watchFriends: gh<_i260.WatchFriends>(),
        sendFriendRequest: gh<_i34.SendFriendRequest>(),
        sendFriendRequestByUid: gh<_i946.SendFriendRequestByUid>(),
        acceptFriendRequest: gh<_i187.AcceptFriendRequest>(),
        removeFriend: gh<_i501.RemoveFriend>(),
      ),
    );
    return this;
  }
}

class _$FirebaseModule extends _i616.FirebaseModule {}

class _$RegisterModule extends _i291.RegisterModule {}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\core\di\injection.dart ===
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'injection.config.dart';

final GetIt sl = GetIt.instance;

@InjectableInit(
  initializerName: 'init',
  preferRelativeImports: true,
  asExtension: true,
)
Future<void> configureDependencies() async => sl.init();


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\auth\data\models\user_model.dart ===
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/app_user.dart';

class UserModel extends AppUser {
  const UserModel({
    required super.uid,
    required super.email,
    required super.displayName,
    super.photoUrl,
    super.username,
    super.householdIds,
    super.activeHouseholdId,
    super.fcmTokens,
    required super.createdAt,
    required super.updatedAt,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      email: data['email'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      username: data['username'] as String?,
      householdIds: List<String>.from(data['householdIds'] as Iterable? ?? []),
      activeHouseholdId: data['activeHouseholdId'] as String?,
      fcmTokens: List<String>.from(data['fcmTokens'] as Iterable? ?? []),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'username': username,
      'householdIds': householdIds,
      'activeHouseholdId': activeHouseholdId,
      'fcmTokens': fcmTokens,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory UserModel.fromFirebaseUser(User firebaseUser, {Map<String, dynamic>? firestoreData}) {
    return UserModel(
      uid: firebaseUser.uid,
      email: firebaseUser.email ?? firestoreData?['email'] as String? ?? '',
      displayName: firebaseUser.displayName ?? firestoreData?['displayName'] as String? ?? '',
      photoUrl: firebaseUser.photoURL ?? firestoreData?['photoUrl'] as String?,
      username: firestoreData?['username'] as String?,
      householdIds: firestoreData != null && firestoreData['householdIds'] != null 
          ? List<String>.from(firestoreData['householdIds'] as Iterable)
          : [],
      activeHouseholdId: firestoreData?['activeHouseholdId'] as String?,
      fcmTokens: firestoreData != null && firestoreData['fcmTokens'] != null 
          ? List<String>.from(firestoreData['fcmTokens'] as Iterable)
          : [],
      createdAt: firestoreData != null && firestoreData['createdAt'] != null
          ? (firestoreData['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: firestoreData != null && firestoreData['updatedAt'] != null
          ? (firestoreData['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }
  
  @override
  UserModel copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? photoUrl,
    String? username,
    List<String>? householdIds,
    String? activeHouseholdId,
    List<String>? fcmTokens,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      username: username ?? this.username,
      householdIds: householdIds ?? this.householdIds,
      activeHouseholdId: activeHouseholdId ?? this.activeHouseholdId,
      fcmTokens: fcmTokens ?? this.fcmTokens,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\auth\domain\entities\app_user.dart ===
import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final String? username;
  final List<String> householdIds;
  final String? activeHouseholdId;
  final List<String> fcmTokens;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
    this.username,
    this.householdIds = const [],
    this.activeHouseholdId,
    this.fcmTokens = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  /// Whether the user has any shared households beyond their personal one.
  bool get hasSharedHouseholds => householdIds.length > 1;

  /// The personal household ID (always the first one created).
  String? get personalHouseholdId => householdIds.isNotEmpty ? householdIds.first : null;

  AppUser copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? photoUrl,
    String? username,
    List<String>? householdIds,
    String? activeHouseholdId,
    List<String>? fcmTokens,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      username: username ?? this.username,
      householdIds: householdIds ?? this.householdIds,
      activeHouseholdId: activeHouseholdId ?? this.activeHouseholdId,
      fcmTokens: fcmTokens ?? this.fcmTokens,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        uid,
        email,
        displayName,
        photoUrl,
        username,
        householdIds,
        activeHouseholdId,
        fcmTokens,
        createdAt,
        updatedAt,
      ];
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\auth\domain\repositories\auth_repository.dart ===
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





=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\auth\presentation\bloc\auth_bloc.dart ===
import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import '../../../../core/usecases/usecase.dart';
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
  ) : super(const AuthInitial()) {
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

  void _onAuthCheckRequested(AuthCheckRequested event, Emitter<AuthState> emit) {
    emit(const AuthLoading());
  }

  void _onAuthStateChanged(AuthStateChanged event, Emitter<AuthState> emit) {
    // Ignore premature stream updates if an explicit auth operation is currently running.
    // The explicit operation (e.g. Google Sign In) will emit the final, fully-formed user state when done.
    if (state is AuthLoading) return;

    if (event.user != null) {
      emit(Authenticated(event.user!));
      FirebaseMessagingService.init();
      
      _firestoreSubscription?.cancel();
      _firestoreSubscription = _authRepository.watchCurrentUser(event.user!.uid).listen((updatedUser) {
        if (!isClosed) {
          add(AuthStateChanged(updatedUser));
        }
      });
    } else {
      _firestoreSubscription?.cancel();
      // Preserve the VerificationEmailSent state so the UI can show the success message
      // and navigate cleanly, instead of being instantly overwritten by Unauthenticated.
      if (state is! VerificationEmailSent) {
        emit(const Unauthenticated());
      }
    }
  }

  Future<void> _onSignInWithEmailRequested(SignInWithEmailRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signInWithEmail(SignInWithEmailParams(email: event.email, password: event.password));
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(Authenticated(user)),
    );
  }

  Future<void> _onSignInWithGoogleRequested(SignInWithGoogleRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signInWithGoogle(const NoParams());
    result.fold(
      (failure) {
        if (failure.message != 'Google sign in cancelled') {
          emit(AuthError(failure.message));
        } else {
          emit(const Unauthenticated());
        }
      },
      (user) => emit(Authenticated(user)),
    );
  }

  Future<void> _onSignInWithAppleRequested(SignInWithAppleRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signInWithApple(const NoParams());
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(Authenticated(user)),
    );
  }

  Future<void> _onSignUpRequested(SignUpRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signUpWithEmail(SignUpWithEmailParams(
      name: event.name,
      email: event.email,
      password: event.password,
    ));
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) => emit(const VerificationEmailSent(
        'Account created! A verification email has been sent. Please check your inbox and spam folder, then sign in.',
      )),
    );
  }

  Future<void> _onSignOutRequested(SignOutRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final result = await _signOut(const NoParams());
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) => emit(const Unauthenticated()), 
    );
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
    emit(const AuthLoading());
    final result = await _deleteAccount(const NoParams());
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) => emit(const Unauthenticated()),
    );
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








=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\auth\presentation\bloc\auth_event.dart ===
part of 'auth_bloc.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

class AuthStateChanged extends AuthEvent {
  final AppUser? user;
  const AuthStateChanged(this.user);

  @override
  List<Object?> get props => [user];
}

class SignInWithEmailRequested extends AuthEvent {
  final String email;
  final String password;

  const SignInWithEmailRequested(this.email, this.password);

  @override
  List<Object?> get props => [email, password];
}

class SignInWithGoogleRequested extends AuthEvent {
  const SignInWithGoogleRequested();
}

class SignInWithAppleRequested extends AuthEvent {
  const SignInWithAppleRequested();
}

class SignUpRequested extends AuthEvent {
  final String name;
  final String email;
  final String password;

  const SignUpRequested(this.name, this.email, this.password);

  @override
  List<Object?> get props => [name, email, password];
}

class SignOutRequested extends AuthEvent {
  const SignOutRequested();
}

class ResetPasswordRequested extends AuthEvent {
  final String email;
  const ResetPasswordRequested(this.email);

  @override
  List<Object?> get props => [email];
}

class DeleteAccountRequested extends AuthEvent {
  const DeleteAccountRequested();
}


class UpdateProfileRequested extends AuthEvent {
  final String? displayName;
  final String? username;
  final dynamic photoFile;

  const UpdateProfileRequested({
    this.displayName,
    this.username,
    this.photoFile,
  });

  @override
  List<Object?> get props => [displayName, username, photoFile];
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\auth\presentation\bloc\auth_state.dart ===
part of 'auth_bloc.dart';

sealed class AuthState extends Equatable {
  const AuthState();
  
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  final AppUser? user;
  const AuthLoading([this.user]);
  
  @override
  List<Object?> get props => [user];
}

class Authenticated extends AuthState {
  final AppUser user;
  const Authenticated(this.user);

  @override
  List<Object?> get props => [user];
}

class Unauthenticated extends AuthState {
  const Unauthenticated();
}

class AuthError extends AuthState {
  final String message;
  const AuthError(this.message);

  @override
  List<Object?> get props => [message];
}

class PasswordResetSent extends AuthState {
  const PasswordResetSent();
}

class VerificationEmailSent extends AuthState {
  final String message;
  const VerificationEmailSent(this.message);

  @override
  List<Object?> get props => [message];
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\chore\data\models\chore_model.dart ===
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/chore.dart';

class ChoreModel extends Chore {
  const ChoreModel({
    required super.id,
    required super.householdId,
    required super.title,
    super.description,
    required super.assignedTo,
    super.assignedToName,
    required super.rotationList,
    required super.frequency,
    required super.isCompleted,
    super.lastCompletedAt,
    required super.dueDate,
    required super.createdBy,
    required super.createdAt,
    required super.updatedAt,
  });

  factory ChoreModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return ChoreModel(
      id: doc.id,
      householdId: data['householdId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      description: data['description'] as String?,
      assignedTo: data['assignedTo'] as String? ?? '',
      assignedToName: data['assignedToName'] as String?,
      rotationList: List<String>.from(data['rotationList'] as List<dynamic>? ?? []),
      frequency: ChoreFrequency.values.firstWhere(
        (e) => e.name == data['frequency'],
        orElse: () => ChoreFrequency.once,
      ),
      isCompleted: data['isCompleted'] as bool? ?? false,
      lastCompletedAt: data['lastCompletedAt'] != null
          ? (data['lastCompletedAt'] as Timestamp).toDate()
          : null,
      dueDate: data['dueDate'] != null ? (data['dueDate'] as Timestamp).toDate() : DateTime.now(),
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      updatedAt: data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'householdId': householdId,
      'title': title,
      'description': description,
      'assignedTo': assignedTo,
      'assignedToName': assignedToName,
      'rotationList': rotationList,
      'frequency': frequency.name,
      'isCompleted': isCompleted,
      'lastCompletedAt':
          lastCompletedAt != null ? Timestamp.fromDate(lastCompletedAt!) : null,
      'dueDate': Timestamp.fromDate(dueDate),
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory ChoreModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic date) {
      if (date is Timestamp) return date.toDate();
      if (date is String) return DateTime.parse(date);
      return DateTime.now();
    }

    return ChoreModel(
      id: json['id'] as String? ?? '',
      householdId: json['householdId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      assignedTo: json['assignedTo'] as String? ?? '',
      assignedToName: json['assignedToName'] as String?,
      rotationList: List<String>.from(json['rotationList'] as List<dynamic>? ?? []),
      frequency: ChoreFrequency.values.firstWhere(
        (e) => e.name == json['frequency'],
        orElse: () => ChoreFrequency.once,
      ),
      isCompleted: json['isCompleted'] as bool? ?? false,
      lastCompletedAt:
          json['lastCompletedAt'] != null ? parseDate(json['lastCompletedAt']) : null,
      dueDate: parseDate(json['dueDate']),
      createdBy: json['createdBy'] as String? ?? '',
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'householdId': householdId,
      'title': title,
      'description': description,
      'assignedTo': assignedTo,
      'assignedToName': assignedToName,
      'rotationList': rotationList,
      'frequency': frequency.name,
      'isCompleted': isCompleted,
      'lastCompletedAt': lastCompletedAt?.toIso8601String(),
      'dueDate': dueDate.toIso8601String(),
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory ChoreModel.fromEntity(Chore chore) {
    return ChoreModel(
      id: chore.id,
      householdId: chore.householdId,
      title: chore.title,
      description: chore.description,
      assignedTo: chore.assignedTo,
      assignedToName: chore.assignedToName,
      rotationList: chore.rotationList,
      frequency: chore.frequency,
      isCompleted: chore.isCompleted,
      lastCompletedAt: chore.lastCompletedAt,
      dueDate: chore.dueDate,
      createdBy: chore.createdBy,
      createdAt: chore.createdAt,
      updatedAt: chore.updatedAt,
    );
  }
}




=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\chore\domain\entities\chore.dart ===
import 'package:equatable/equatable.dart';

enum ChoreFrequency { once, daily, weekly, biweekly, monthly }

class Chore extends Equatable {
  final String id;
  final String householdId;
  final String title;
  final String? description;
  final String assignedTo;
  final String? assignedToName;
  final List<String> rotationList;
  final ChoreFrequency frequency;
  final bool isCompleted;
  final DateTime? lastCompletedAt;
  final DateTime dueDate;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Chore({
    required this.id,
    required this.householdId,
    required this.title,
    this.description,
    required this.assignedTo,
    this.assignedToName,
    required this.rotationList,
    required this.frequency,
    required this.isCompleted,
    this.lastCompletedAt,
    required this.dueDate,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isOverdue {
    if (isCompleted) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return dueDay.isBefore(today);
  }

  bool get isDueToday {
    final now = DateTime.now();
    return dueDate.year == now.year &&
        dueDate.month == now.month &&
        dueDate.day == now.day;
  }

  Chore copyWith({
    String? id,
    String? householdId,
    String? title,
    String? description,
    String? assignedTo,
    String? assignedToName,
    List<String>? rotationList,
    ChoreFrequency? frequency,
    bool? isCompleted,
    DateTime? lastCompletedAt,
    DateTime? dueDate,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Chore(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      title: title ?? this.title,
      description: description ?? this.description,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToName: assignedToName ?? this.assignedToName,
      rotationList: rotationList ?? this.rotationList,
      frequency: frequency ?? this.frequency,
      isCompleted: isCompleted ?? this.isCompleted,
      lastCompletedAt: lastCompletedAt ?? this.lastCompletedAt,
      dueDate: dueDate ?? this.dueDate,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        householdId,
        title,
        description,
        assignedTo,
        assignedToName,
        rotationList,
        frequency,
        isCompleted,
        lastCompletedAt,
        dueDate,
        createdBy,
        createdAt,
        updatedAt,
      ];
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\chore\domain\repositories\chore_repository.dart ===
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import '../entities/chore.dart';

abstract class ChoreRepository {
  Future<Either<Failure, void>> createChore(Chore chore);
  Future<Either<Failure, void>> updateChore(Chore chore);
  Future<Either<Failure, void>> deleteChore(String householdId, String choreId);
  Future<Either<Failure, List<Chore>>> getChores(String householdId);
  Stream<Either<Failure, List<Chore>>> watchChores(String householdId);
  Future<Either<Failure, void>> toggleChore(String householdId, String choreId, bool completed);
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\chore\presentation\bloc\chore_form_bloc.dart ===
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import '../../domain/entities/chore.dart';
import '../../domain/usecases/create_chore.dart';
import '../../domain/usecases/update_chore.dart';

// --- Events ---
sealed class ChoreFormEvent extends Equatable {
  const ChoreFormEvent();
  @override
  List<Object?> get props => [];
}

class SubmitChore extends ChoreFormEvent {
  final Chore chore;
  const SubmitChore(this.chore);
  @override
  List<Object?> get props => [chore];
}

class UpdateChoreSubmitted extends ChoreFormEvent {
  final Chore chore;
  const UpdateChoreSubmitted(this.chore);
  @override
  List<Object?> get props => [chore];
}

// --- States ---
sealed class ChoreFormState extends Equatable {
  const ChoreFormState();
  @override
  List<Object?> get props => [];
}

class ChoreFormInitial extends ChoreFormState {}

class ChoreFormSubmitting extends ChoreFormState {}

class ChoreFormSuccess extends ChoreFormState {
  final String message;
  const ChoreFormSuccess(this.message);
  @override
  List<Object?> get props => [message];
}

class ChoreFormError extends ChoreFormState {
  final String message;
  const ChoreFormError(this.message);
  @override
  List<Object?> get props => [message];
}

// --- Bloc ---
@injectable
class ChoreFormBloc extends Bloc<ChoreFormEvent, ChoreFormState> {
  final CreateChore _createChore;
  final UpdateChore _updateChore;

  ChoreFormBloc(this._createChore, this._updateChore)
      : super(ChoreFormInitial()) {
    on<SubmitChore>(_onSubmitChore);
    on<UpdateChoreSubmitted>(_onUpdateChoreSubmitted);
  }

  Future<void> _onSubmitChore(
      SubmitChore event, Emitter<ChoreFormState> emit) async {
    emit(ChoreFormSubmitting());
    final result = await _createChore(event.chore);
    result.fold(
      (failure) => emit(ChoreFormError(failure.message)),
      (_) => emit(const ChoreFormSuccess('Chore created successfully')),
    );
  }

  Future<void> _onUpdateChoreSubmitted(
      UpdateChoreSubmitted event, Emitter<ChoreFormState> emit) async {
    emit(ChoreFormSubmitting());
    final result = await _updateChore(event.chore);
    result.fold(
      (failure) => emit(ChoreFormError(failure.message)),
      (_) => emit(const ChoreFormSuccess('Chore updated successfully')),
    );
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\chore\presentation\bloc\chore_list_bloc.dart ===
import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import '../../domain/entities/chore.dart';
import '../../domain/usecases/get_chores.dart';
import '../../domain/usecases/watch_chores.dart';
import '../../domain/usecases/delete_chore.dart';
import '../../domain/usecases/toggle_chore.dart';

// --- Events ---
sealed class ChoreListEvent extends Equatable {
  const ChoreListEvent();

  @override
  List<Object?> get props => [];
}

class LoadChores extends ChoreListEvent {
  final String householdId;
  const LoadChores(this.householdId);
  @override
  List<Object?> get props => [householdId];
}

class WatchChoresEvent extends ChoreListEvent {
  final String householdId;
  const WatchChoresEvent(this.householdId);
  @override
  List<Object?> get props => [householdId];
}

class FilterChoresByDateEvent extends ChoreListEvent {
  final DateTime? date;
  const FilterChoresByDateEvent(this.date);
  @override
  List<Object?> get props => [date];
}

class FilterChoresEvent extends ChoreListEvent {
  final bool showCompleted;
  const FilterChoresEvent(this.showCompleted);
  @override
  List<Object?> get props => [showCompleted];
}

class DeleteChoreEvent extends ChoreListEvent {
  final String householdId;
  final String choreId;
  const DeleteChoreEvent(this.householdId, this.choreId);
  @override
  List<Object?> get props => [householdId, choreId];
}

class ToggleChoreEvent extends ChoreListEvent {
  final String householdId;
  final String choreId;
  final bool completed;
  const ToggleChoreEvent(this.householdId, this.choreId, this.completed);
  @override
  List<Object?> get props => [householdId, choreId, completed];
}

class ChoresErrorEvent extends ChoreListEvent {
  final String message;
  const ChoresErrorEvent(this.message);
  @override
  List<Object?> get props => [message];
}

class ChoresUpdated extends ChoreListEvent {
  final List<Chore> chores;
  const ChoresUpdated(this.chores);
  @override
  List<Object?> get props => [chores];
}

// --- States ---
sealed class ChoreListState extends Equatable {
  const ChoreListState();

  @override
  List<Object?> get props => [];
}

class ChoreListInitial extends ChoreListState {}

class ChoreListLoading extends ChoreListState {}

class ChoreListLoaded extends ChoreListState {
  final List<Chore> chores;
  final List<Chore> filteredChores;
  final bool showCompleted;
  final DateTime? selectedDate;

  const ChoreListLoaded({
    required this.chores,
    required this.filteredChores,
    this.showCompleted = true,
    this.selectedDate,
  });

  ChoreListLoaded copyWith({
    List<Chore>? chores,
    List<Chore>? filteredChores,
    bool? showCompleted,
    DateTime? selectedDate,
    bool clearDate = false,
  }) {
    return ChoreListLoaded(
      chores: chores ?? this.chores,
      filteredChores: filteredChores ?? this.filteredChores,
      showCompleted: showCompleted ?? this.showCompleted,
      selectedDate: clearDate ? null : (selectedDate ?? this.selectedDate),
    );
  }

  @override
  List<Object?> get props => [chores, filteredChores, showCompleted, selectedDate];
}

class ChoreListError extends ChoreListState {
  final String message;
  const ChoreListError(this.message);
  @override
  List<Object?> get props => [message];
}

// --- Bloc ---
@injectable
class ChoreListBloc extends Bloc<ChoreListEvent, ChoreListState> {
  StreamSubscription<Either<Failure, List<Chore>>>? _choresSubscription;
  final GetChores _getChores;
  final WatchChores _watchChores;
  final DeleteChore _deleteChore;
  final ToggleChore _toggleChore;

  ChoreListBloc(
    this._getChores,
    this._watchChores,
    this._deleteChore,
    this._toggleChore,
  ) : super(ChoreListInitial()) {
    on<LoadChores>(_onLoadChores);
    on<WatchChoresEvent>(_onWatchChores);
    on<ChoresErrorEvent>(_onChoresError);
    on<ChoresUpdated>(_onChoresUpdated);
    on<DeleteChoreEvent>(_onDeleteChore);
    on<ToggleChoreEvent>(_onToggleChore);
    on<FilterChoresEvent>(_onFilterChores);
    on<FilterChoresByDateEvent>(_onFilterChoresByDate);
  }

  Future<void> _onLoadChores(
      LoadChores event, Emitter<ChoreListState> emit) async {
    emit(ChoreListLoading());
    final result = await _getChores(event.householdId);
    result.fold(
      (failure) => emit(ChoreListError(failure.message)),
      (chores) => emit(ChoreListLoaded(
        chores: chores,
        filteredChores: chores,
        showCompleted: true,
      )),
    );
  }

  void _onWatchChores(
      WatchChoresEvent event, Emitter<ChoreListState> emit) {
    emit(ChoreListLoading());
    _choresSubscription?.cancel();
    _choresSubscription = _watchChores(event.householdId).listen(
      (result) {
        result.fold(
          (failure) => add(ChoresErrorEvent(failure.message)),
          (chores) => add(ChoresUpdated(chores)),
        );
      },
      onError: (error) => add(ChoresErrorEvent(error.toString())),
    );
  }

  void _onChoresError(ChoresErrorEvent event, Emitter<ChoreListState> emit) {
    emit(ChoreListError(event.message));
  }

  void _onChoresUpdated(
      ChoresUpdated event, Emitter<ChoreListState> emit) {
    final chores = event.chores;
    final showCompleted = state is ChoreListLoaded 
        ? (state as ChoreListLoaded).showCompleted 
        : true;
    final selectedDate = state is ChoreListLoaded 
        ? (state as ChoreListLoaded).selectedDate 
        : null;
    
    var filtered = showCompleted
        ? chores
        : chores.where((c) => !c.isCompleted).toList();
    
    if (selectedDate != null) {
      filtered = filtered.where((c) => 
        c.dueDate.year == selectedDate.year &&
        c.dueDate.month == selectedDate.month &&
        c.dueDate.day == selectedDate.day
      ).toList();
    }

    emit(ChoreListLoaded(
      chores: chores,
      filteredChores: filtered,
      showCompleted: showCompleted,
      selectedDate: selectedDate,
    ));
  }

  Future<void> _onDeleteChore(
      DeleteChoreEvent event, Emitter<ChoreListState> emit) async {
    await _deleteChore(DeleteChoreParams(
      householdId: event.householdId,
      choreId: event.choreId,
    ));
  }

  Future<void> _onToggleChore(
      ToggleChoreEvent event, Emitter<ChoreListState> emit) async {
    await _toggleChore(ToggleChoreParams(
      householdId: event.householdId,
      choreId: event.choreId,
      completed: event.completed,
    ));
  }

  void _onFilterChores(
      FilterChoresEvent event, Emitter<ChoreListState> emit) {
    if (state is ChoreListLoaded) {
      final currentState = state as ChoreListLoaded;
      var filtered = event.showCompleted
          ? currentState.chores
          : currentState.chores.where((c) => !c.isCompleted).toList();
          
      if (currentState.selectedDate != null) {
        final d = currentState.selectedDate!;
        filtered = filtered.where((c) => c.dueDate.year == d.year && c.dueDate.month == d.month && c.dueDate.day == d.day).toList();
      }

      emit(currentState.copyWith(
        showCompleted: event.showCompleted,
        filteredChores: filtered,
      ));
    }
  }

  void _onFilterChoresByDate(
      FilterChoresByDateEvent event, Emitter<ChoreListState> emit) {
    if (state is ChoreListLoaded) {
      final currentState = state as ChoreListLoaded;
      var filtered = currentState.showCompleted
          ? currentState.chores
          : currentState.chores.where((c) => !c.isCompleted).toList();
          
      if (event.date != null) {
        filtered = filtered.where((c) => c.dueDate.year == event.date!.year && c.dueDate.month == event.date!.month && c.dueDate.day == event.date!.day).toList();
      }

      emit(currentState.copyWith(
        selectedDate: event.date,
        clearDate: event.date == null,
        filteredChores: filtered,
      ));
    }
  }

  @override
  Future<void> close() {
    _choresSubscription?.cancel();
    return super.close();
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\dashboard\domain\entities\dashboard_summary.dart ===
import 'package:equatable/equatable.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

class DailySpending extends Equatable {
  final DateTime date;
  final double amount;

  const DailySpending({required this.date, required this.amount});

  @override
  List<Object?> get props => [date, amount];
}

class DashboardSummary extends Equatable {
  final double totalSpentThisMonth;
  final double totalSpentToday;
  final double totalSpentThisWeek;
  final Map<String, double> spendingByCategory;
  final List<DailySpending> dailySpending;
  final List<Expense> recentExpenses;
  final int totalExpensesThisMonth;
  final double averageDailySpending;

  const DashboardSummary({
    required this.totalSpentThisMonth,
    required this.totalSpentToday,
    required this.totalSpentThisWeek,
    required this.spendingByCategory,
    required this.dailySpending,
    required this.recentExpenses,
    required this.totalExpensesThisMonth,
    required this.averageDailySpending,
  });

  @override
  List<Object?> get props => [
        totalSpentThisMonth,
        totalSpentToday,
        totalSpentThisWeek,
        spendingByCategory,
        dailySpending,
        recentExpenses,
        totalExpensesThisMonth,
        averageDailySpending,
      ];
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\dashboard\domain\repositories\dashboard_repository.dart ===
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';

abstract class DashboardRepository {
  Future<Either<Failure, DashboardSummary>> getDashboardSummary(String householdId);
  Stream<Either<Failure, DashboardSummary>> watchDashboardSummary(String householdId);
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\dashboard\presentation\bloc\dashboard_bloc.dart ===
import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/usecases/get_dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/usecases/watch_dashboard_summary.dart';

sealed class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object> get props => [];
}

class LoadDashboard extends DashboardEvent {
  final String householdId;
  const LoadDashboard(this.householdId);

  @override
  List<Object> get props => [householdId];
}

class WatchDashboard extends DashboardEvent {
  final String householdId;
  const WatchDashboard(this.householdId);

  @override
  List<Object> get props => [householdId];
}

class DashboardUpdated extends DashboardEvent {
  final DashboardSummary summary;
  const DashboardUpdated(this.summary);

  @override
  List<Object> get props => [summary];
}

class RefreshDashboard extends DashboardEvent {
  final String householdId;
  const RefreshDashboard(this.householdId);

  @override
  List<Object> get props => [householdId];
}

class DashboardErrorEvent extends DashboardEvent {
  final String message;
  const DashboardErrorEvent(this.message);

  @override
  List<Object> get props => [message];
}

sealed class DashboardState extends Equatable {
  const DashboardState();

  @override
  List<Object> get props => [];
}

class DashboardInitial extends DashboardState {}

class DashboardLoading extends DashboardState {}

class DashboardLoaded extends DashboardState {
  final DashboardSummary summary;
  const DashboardLoaded(this.summary);

  @override
  List<Object> get props => [summary];
}

class DashboardError extends DashboardState {
  final String message;
  const DashboardError(this.message);

  @override
  List<Object> get props => [message];
}

@injectable
class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final GetDashboardSummary _getDashboardSummary;
  final WatchDashboardSummary _watchDashboardSummary;
  StreamSubscription<Either<Failure, DashboardSummary>>? _dashboardSubscription;

  DashboardBloc(this._getDashboardSummary, this._watchDashboardSummary) : super(DashboardInitial()) {
    on<LoadDashboard>(_onLoadDashboard);
    on<WatchDashboard>(_onWatchDashboard);
    on<DashboardUpdated>(_onDashboardUpdated);
    on<RefreshDashboard>(_onRefreshDashboard);
    on<DashboardErrorEvent>(_onDashboardErrorEvent);
  }

  Future<void> _onLoadDashboard(LoadDashboard event, Emitter<DashboardState> emit) async {
    emit(DashboardLoading());
    final result = await _getDashboardSummary(event.householdId);
    result.fold(
      (failure) => emit(DashboardError(failure.message)),
      (summary) => emit(DashboardLoaded(summary)),
    );
  }

  void _onWatchDashboard(WatchDashboard event, Emitter<DashboardState> emit) {
    emit(DashboardLoading());
    _dashboardSubscription?.cancel();
    _dashboardSubscription = _watchDashboardSummary(event.householdId).listen((result) {
      result.fold(
        (failure) => add(DashboardErrorEvent(failure.message)),
        (summary) => add(DashboardUpdated(summary)),
      );
    });
  }

  void _onDashboardUpdated(DashboardUpdated event, Emitter<DashboardState> emit) {
    emit(DashboardLoaded(event.summary));
  }

  Future<void> _onRefreshDashboard(RefreshDashboard event, Emitter<DashboardState> emit) async {
    final result = await _getDashboardSummary(event.householdId);
    result.fold(
      (failure) => emit(DashboardError(failure.message)),
      (summary) => emit(DashboardLoaded(summary)),
    );
  }

  void _onDashboardErrorEvent(DashboardErrorEvent event, Emitter<DashboardState> emit) {
    emit(DashboardError(event.message));
  }

  @override
  Future<void> close() {
    _dashboardSubscription?.cancel();
    return super.close();
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\expense\data\models\expense_model.dart ===
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

class ExpenseModel extends Expense {
  const ExpenseModel({
    required super.id,
    required super.householdId,
    required super.title,
    required super.amount,
    required super.category,
    required super.paidBy,
    super.paidByNames,
    super.splitType = SplitType.none,
    super.splits = const {},
    super.receiptId,
    super.notes,
    super.isSettled = false,
    required super.date,
    required super.createdAt,
    required super.updatedAt,
  });

  factory ExpenseModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return ExpenseModel(
      id: doc.id,
      householdId: data['householdId'] as String,
      title: data['title'] as String,
      amount: (data['amount'] as num).toDouble(),
      category: data['category'] as String,
      paidBy: data['paidBy'] != null
          ? (data['paidBy'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toDouble()))
          : { data['paidById'] as String: (data['amount'] as num).toDouble() },
      paidByNames: data['paidByNames'] != null
          ? (data['paidByNames'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String))
          : (data['paidByName'] != null ? { data['paidById'] as String: data['paidByName'] as String } : null),
      splitType: SplitType.values.firstWhere(
        (e) => e.name == data['splitType'],
        orElse: () => SplitType.none,
      ),
      splits: (data['splits'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          ) ??
          const {},
      receiptId: data['receiptId'] as String?,
      notes: data['notes'] as String?,
      isSettled: data['isSettled'] as bool? ?? false,
      date: data['date'] != null ? (data['date'] as Timestamp).toDate() : DateTime.now(),
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      updatedAt: data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now(),
    );
  }

  // ADDED: fromJson method required by your DashboardDataSource
  factory ExpenseModel.fromJson(Map<String, dynamic> json) {
    return ExpenseModel(
      id: json['id'] as String? ?? '',
      householdId: json['householdId'] as String,
      title: json['title'] as String,
      amount: (json['amount'] as num).toDouble(),
      category: json['category'] as String,
      paidBy: json['paidBy'] != null
          ? (json['paidBy'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toDouble()))
          : { json['paidById'] as String: (json['amount'] as num).toDouble() },
      paidByNames: json['paidByNames'] != null
          ? (json['paidByNames'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String))
          : (json['paidByName'] != null ? { json['paidById'] as String: json['paidByName'] as String } : null),
      splitType: SplitType.values.firstWhere(
        (e) => e.name == json['splitType'],
        orElse: () => SplitType.none,
      ),
      splits: (json['splits'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          ) ??
          const {},
      receiptId: json['receiptId'] as String?,
      notes: json['notes'] as String?,
      isSettled: json['isSettled'] as bool? ?? false,
      // Safely handles both Firestore Timestamps and standard JSON strings
      date: json['date'] is Timestamp 
          ? (json['date'] as Timestamp).toDate() 
          : DateTime.parse(json['date'].toString()),
      createdAt: json['createdAt'] is Timestamp 
          ? (json['createdAt'] as Timestamp).toDate() 
          : DateTime.parse(json['createdAt'].toString()),
      updatedAt: json['updatedAt'] is Timestamp 
          ? (json['updatedAt'] as Timestamp).toDate() 
          : DateTime.parse(json['updatedAt'].toString()),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'householdId': householdId,
      'title': title,
      'amount': amount,
      'category': category,
      'paidBy': paidBy,
      'paidByNames': paidByNames,
      'splitType': splitType.name,
      'splits': splits,
      'receiptId': receiptId,
      'notes': notes,
      'isSettled': isSettled,
      'date': Timestamp.fromDate(date),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // ADDED: toJson method for local caching
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'householdId': householdId,
      'title': title,
      'amount': amount,
      'category': category,
      'paidBy': paidBy,
      'paidByNames': paidByNames,
      'splitType': splitType.name,
      'splits': splits,
      'receiptId': receiptId,
      'notes': notes,
      'isSettled': isSettled,
      'date': date.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory ExpenseModel.fromEntity(Expense expense) {
    return ExpenseModel(
      id: expense.id,
      householdId: expense.householdId,
      title: expense.title,
      amount: expense.amount,
      category: expense.category,
      paidBy: expense.paidBy,
      paidByNames: expense.paidByNames,
      splitType: expense.splitType,
      splits: expense.splits,
      receiptId: expense.receiptId,
      notes: expense.notes,
      isSettled: expense.isSettled,
      date: expense.date,
      createdAt: expense.createdAt,
      updatedAt: expense.updatedAt,
    );
  }
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\expense\domain\entities\balance.dart ===
import 'package:equatable/equatable.dart';

class Balance extends Equatable {
  final String fromUserId;
  final String fromUserName;
  final String toUserId;
  final String toUserName;
  final double amount;

  const Balance({
    required this.fromUserId,
    required this.fromUserName,
    required this.toUserId,
    required this.toUserName,
    required this.amount,
  });

  @override
  List<Object?> get props => [
        fromUserId,
        fromUserName,
        toUserId,
        toUserName,
        amount,
      ];
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\expense\domain\entities\expense.dart ===
import 'package:equatable/equatable.dart';

/// Split type for shared expenses.
enum SplitType { none, equal, exact, percentage }

/// Core expense entity.
class Expense extends Equatable {
  final String id;
  final String householdId;
  final String title;
  final double amount;
  final String category;     // Maps to ExpenseCategory enum name
  final Map<String, double> paidBy; // userId -> amount they paid
  final Map<String, String>? paidByNames; // userId -> display name
  final SplitType splitType;
  final Map<String, double> splits;  // userId -> amount owed
  final String? receiptId;
  final String? notes;
  final bool isSettled;
  final DateTime date;       // When the expense occurred
  final DateTime createdAt;
  final DateTime updatedAt;

  const Expense({
    required this.id,
    required this.householdId,
    required this.title,
    required this.amount,
    required this.category,
    required this.paidBy,
    this.paidByNames,
    this.splitType = SplitType.none,
    this.splits = const {},
    this.receiptId,
    this.notes,
    this.isSettled = false,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Whether this is a personal (non-split) expense.
  bool get isPersonal => splitType == SplitType.none || splits.length <= 1;

  /// Total amount owed by a specific user.
  double amountOwedBy(String userId) => splits[userId] ?? 0.0;

  Expense copyWith({
    String? id,
    String? householdId,
    String? title,
    double? amount,
    String? category,
    Map<String, double>? paidBy,
    Map<String, String>? paidByNames,
    SplitType? splitType,
    Map<String, double>? splits,
    String? receiptId,
    String? notes,
    bool? isSettled,
    DateTime? date,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Expense(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      paidBy: paidBy ?? this.paidBy,
      paidByNames: paidByNames ?? this.paidByNames,
      splitType: splitType ?? this.splitType,
      splits: splits ?? this.splits,
      receiptId: receiptId ?? this.receiptId,
      notes: notes ?? this.notes,
      isSettled: isSettled ?? this.isSettled,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        householdId,
        title,
        amount,
        category,
        paidBy,
        paidByNames,
        splitType,
        splits,
        receiptId,
        notes,
        isSettled,
        date,
        createdAt,
        updatedAt,
      ];
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\expense\domain\repositories\expense_repository.dart ===
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';

abstract class ExpenseRepository {
  Future<Either<Failure, List<Expense>>> getExpenses(
    String householdId, {
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  });

  Stream<Either<Failure, List<Expense>>> watchExpenses(String householdId);

  Future<Either<Failure, Expense>> getExpenseById(
    String householdId,
    String expenseId,
  );

  Future<Either<Failure, void>> createExpense(Expense expense);

  Future<Either<Failure, void>> updateExpense(Expense expense);

  Future<Either<Failure, void>> deleteExpense(
    String householdId,
    String expenseId,
  );
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\expense\presentation\bloc\balance_bloc.dart ===
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import '../../domain/entities/balance.dart';
import '../../domain/usecases/get_balances.dart';
import 'package:equatable/equatable.dart';

sealed class BalanceEvent extends Equatable {
  const BalanceEvent();
  @override
  List<Object> get props => [];
}

class LoadBalancesEvent extends BalanceEvent {
  final String householdId;
  const LoadBalancesEvent(this.householdId);
  @override
  List<Object> get props => [householdId];
}

sealed class BalanceState extends Equatable {
  const BalanceState();
  @override
  List<Object> get props => [];
}

class BalanceInitial extends BalanceState {}
class BalanceLoading extends BalanceState {}
class BalanceLoaded extends BalanceState {
  final List<Balance> balances;
  const BalanceLoaded(this.balances);
  @override
  List<Object> get props => [balances];
}
class BalanceError extends BalanceState {
  final String message;
  const BalanceError(this.message);
  @override
  List<Object> get props => [message];
}

@injectable
class BalanceBloc extends Bloc<BalanceEvent, BalanceState> {
  final GetBalances _getBalances;

  BalanceBloc(this._getBalances) : super(BalanceInitial()) {
    on<LoadBalancesEvent>((event, emit) async {
      emit(BalanceLoading());
      final result = await _getBalances(event.householdId);
      result.fold(
        (failure) => emit(BalanceError(failure.message)),
        (balances) => emit(BalanceLoaded(balances)),
      );
    });
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\expense\presentation\bloc\expense_form_bloc.dart ===
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/create_expense.dart';
import 'package:homehq/features/expense/domain/usecases/update_expense.dart';

// Events
sealed class ExpenseFormEvent extends Equatable {
  const ExpenseFormEvent();

  @override
  List<Object?> get props => [];
}

class SubmitExpense extends ExpenseFormEvent {
  final Expense expense;

  const SubmitExpense(this.expense);

  @override
  List<Object?> get props => [expense];
}

class UpdateExpenseSubmitted extends ExpenseFormEvent {
  final Expense expense;

  const UpdateExpenseSubmitted(this.expense);

  @override
  List<Object?> get props => [expense];
}

// States
sealed class ExpenseFormState extends Equatable {
  const ExpenseFormState();

  @override
  List<Object?> get props => [];
}

class ExpenseFormInitial extends ExpenseFormState {}

class ExpenseFormSubmitting extends ExpenseFormState {}

class ExpenseFormSuccess extends ExpenseFormState {
  final String message;

  const ExpenseFormSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class ExpenseFormError extends ExpenseFormState {
  final String message;

  const ExpenseFormError(this.message);

  @override
  List<Object?> get props => [message];
}

// Bloc
@injectable
class ExpenseFormBloc extends Bloc<ExpenseFormEvent, ExpenseFormState> {
  final CreateExpense _createExpense;
  final UpdateExpense _updateExpense;

  ExpenseFormBloc(
    this._createExpense,
    this._updateExpense,
  ) : super(ExpenseFormInitial()) {
    on<SubmitExpense>(_onSubmitExpense);
    on<UpdateExpenseSubmitted>(_onUpdateExpenseSubmitted);
  }

  Future<void> _onSubmitExpense(
    SubmitExpense event,
    Emitter<ExpenseFormState> emit,
  ) async {
    emit(ExpenseFormSubmitting());
    final result = await _createExpense(event.expense);
    result.fold(
      (failure) => emit(ExpenseFormError(failure.message)),
      (_) => emit(const ExpenseFormSuccess('Expense created successfully')),
    );
  }

  Future<void> _onUpdateExpenseSubmitted(
    UpdateExpenseSubmitted event,
    Emitter<ExpenseFormState> emit,
  ) async {
    emit(ExpenseFormSubmitting());
    final result = await _updateExpense(event.expense);
    result.fold(
      (failure) => emit(ExpenseFormError(failure.message)),
      (_) => emit(const ExpenseFormSuccess('Expense updated successfully')),
    );
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\expense\presentation\bloc\expense_list_bloc.dart ===
import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/delete_expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_expenses.dart';
import 'package:homehq/features/expense/domain/usecases/watch_expenses.dart';

// Events
sealed class ExpenseListEvent extends Equatable {
  const ExpenseListEvent();

  @override
  List<Object?> get props => [];
}

class LoadExpenses extends ExpenseListEvent {
  final String householdId;

  const LoadExpenses(this.householdId);

  @override
  List<Object?> get props => [householdId];
}

class WatchExpensesEvent extends ExpenseListEvent {
  final String householdId;

  const WatchExpensesEvent(this.householdId);

  @override
  List<Object?> get props => [householdId];
}

class ExpensesUpdated extends ExpenseListEvent {
  final List<Expense> expenses;

  const ExpensesUpdated(this.expenses);

  @override
  List<Object?> get props => [expenses];
}

class DeleteExpenseEvent extends ExpenseListEvent {
  final String householdId;
  final String expenseId;

  const DeleteExpenseEvent(this.householdId, this.expenseId);

  @override
  List<Object?> get props => [householdId, expenseId];
}

class FilterByCategory extends ExpenseListEvent {
  final String? category;

  const FilterByCategory(this.category);

  @override
  List<Object?> get props => [category];
}

class FilterByDateRange extends ExpenseListEvent {
  final DateTime? start;
  final DateTime? end;

  const FilterByDateRange(this.start, this.end);

  @override
  List<Object?> get props => [start, end];
}

class ExpensesErrorEvent extends ExpenseListEvent {
  final String message;
  const ExpensesErrorEvent(this.message);
  @override
  List<Object?> get props => [message];
}

// States
sealed class ExpenseListState extends Equatable {
  const ExpenseListState();

  @override
  List<Object?> get props => [];
}

class ExpenseListInitial extends ExpenseListState {}

class ExpenseListLoading extends ExpenseListState {}

class ExpenseListLoaded extends ExpenseListState {
  final List<Expense> expenses;
  final List<Expense> filteredExpenses;
  final String? activeCategory;
  final DateTime? startDate;
  final DateTime? endDate;

  const ExpenseListLoaded({
    required this.expenses,
    required this.filteredExpenses,
    this.activeCategory,
    this.startDate,
    this.endDate,
  });

  ExpenseListLoaded copyWith({
    List<Expense>? expenses,
    List<Expense>? filteredExpenses,
    String? Function()? activeCategory,
    DateTime? Function()? startDate,
    DateTime? Function()? endDate,
  }) {
    return ExpenseListLoaded(
      expenses: expenses ?? this.expenses,
      filteredExpenses: filteredExpenses ?? this.filteredExpenses,
      activeCategory: activeCategory != null ? activeCategory() : this.activeCategory,
      startDate: startDate != null ? startDate() : this.startDate,
      endDate: endDate != null ? endDate() : this.endDate,
    );
  }

  @override
  List<Object?> get props => [
        expenses,
        filteredExpenses,
        activeCategory,
        startDate,
        endDate,
      ];
}

class ExpenseListError extends ExpenseListState {
  final String message;

  const ExpenseListError(this.message);

  @override
  List<Object?> get props => [message];
}

// Bloc
@injectable
class ExpenseListBloc extends Bloc<ExpenseListEvent, ExpenseListState> {
  final GetExpenses _getExpenses;
  final WatchExpenses _watchExpenses;
  final DeleteExpense _deleteExpense;

  StreamSubscription<Either<Failure, List<Expense>>>? _expensesSubscription;

  ExpenseListBloc(
    this._getExpenses,
    this._watchExpenses,
    this._deleteExpense,
  ) : super(ExpenseListInitial()) {
    on<LoadExpenses>(_onLoadExpenses);
    on<WatchExpensesEvent>(_onWatchExpenses);
    on<ExpensesErrorEvent>(_onExpensesError);
    on<ExpensesUpdated>(_onExpensesUpdated);
    on<DeleteExpenseEvent>(_onDeleteExpense);
    on<FilterByCategory>(_onFilterByCategory);
    on<FilterByDateRange>(_onFilterByDateRange);
  }

  Future<void> _onLoadExpenses(
    LoadExpenses event,
    Emitter<ExpenseListState> emit,
  ) async {
    emit(ExpenseListLoading());
    final result = await _getExpenses(GetExpensesParams(householdId: event.householdId));
    result.fold(
      (failure) => emit(ExpenseListError(failure.message)),
      (expenses) => emit(ExpenseListLoaded(
        expenses: expenses,
        filteredExpenses: expenses,
      )),
    );
  }

  void _onWatchExpenses(
    WatchExpensesEvent event,
    Emitter<ExpenseListState> emit,
  ) {
    emit(ExpenseListLoading());
    _expensesSubscription?.cancel();
    _expensesSubscription = _watchExpenses(event.householdId).listen(
      (result) {
        result.fold(
          (failure) => add(ExpensesErrorEvent(failure.message)),
          (expenses) => add(ExpensesUpdated(expenses)),
        );
      },
      onError: (error) => add(ExpensesErrorEvent(error.toString())),
    );
  }

  void _onExpensesError(ExpensesErrorEvent event, Emitter<ExpenseListState> emit) {
    emit(ExpenseListError(event.message));
  }

  void _onExpensesUpdated(
    ExpensesUpdated event,
    Emitter<ExpenseListState> emit,
  ) {
    if (state is ExpenseListLoaded) {
      final currentState = state as ExpenseListLoaded;
      final filtered = _applyFilters(
        event.expenses,
        currentState.activeCategory,
        currentState.startDate,
        currentState.endDate,
      );
      emit(currentState.copyWith(
        expenses: event.expenses,
        filteredExpenses: filtered,
      ));
    } else {
      emit(ExpenseListLoaded(
        expenses: event.expenses,
        filteredExpenses: event.expenses,
      ));
    }
  }

  Future<void> _onDeleteExpense(
    DeleteExpenseEvent event,
    Emitter<ExpenseListState> emit,
  ) async {
    final result = await _deleteExpense(
      DeleteExpenseParams(
        householdId: event.householdId,
        expenseId: event.expenseId,
      ),
    );
    result.fold(
      (failure) {
        // We could emit a specific error state or show a snackbar if we had a side-effect mechanism.
        // But for standard bloc we can just emit error then revert, or rely on listeners.
        emit(ExpenseListError(failure.message));
      },
      (_) {
        // Success handled by watch stream
      },
    );
  }

  void _onFilterByCategory(
    FilterByCategory event,
    Emitter<ExpenseListState> emit,
  ) {
    if (state is ExpenseListLoaded) {
      final currentState = state as ExpenseListLoaded;
      final filtered = _applyFilters(
        currentState.expenses,
        event.category,
        currentState.startDate,
        currentState.endDate,
      );
      emit(currentState.copyWith(
        filteredExpenses: filtered,
        activeCategory: () => event.category,
      ));
    }
  }

  void _onFilterByDateRange(
    FilterByDateRange event,
    Emitter<ExpenseListState> emit,
  ) {
    if (state is ExpenseListLoaded) {
      final currentState = state as ExpenseListLoaded;
      final filtered = _applyFilters(
        currentState.expenses,
        currentState.activeCategory,
        event.start,
        event.end,
      );
      emit(currentState.copyWith(
        filteredExpenses: filtered,
        startDate: () => event.start,
        endDate: () => event.end,
      ));
    }
  }

  List<Expense> _applyFilters(
    List<Expense> expenses,
    String? category,
    DateTime? startDate,
    DateTime? endDate,
  ) {
    return expenses.where((expense) {
      final matchesCategory = category == null || expense.category == category;
      final matchesStart = startDate == null || expense.date.isAfter(startDate.subtract(const Duration(days: 1)));
      final matchesEnd = endDate == null || expense.date.isBefore(endDate.add(const Duration(days: 1)));
      return matchesCategory && matchesStart && matchesEnd;
    }).toList();
  }

  @override
  Future<void> close() {
    _expensesSubscription?.cancel();
    return super.close();
  }
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\friends\data\models\friend_model.dart ===
import 'package:homehq/features/friends/domain/entities/friend.dart';

class FriendModel extends Friend {
  const FriendModel({
    required super.uid,
    required super.email,
    required super.displayName,
    required super.photoUrl,
    required super.status,
  });

  factory FriendModel.fromJson(Map<String, dynamic> json) {
    return FriendModel(
      uid: json['uid'] as String? ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      photoUrl: json['photoUrl'] as String? ?? '',
      status: json['status'] as String? ?? 'pending_received',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'status': status,
    };
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\friends\domain\entities\friend.dart ===
import 'package:equatable/equatable.dart';

class Friend extends Equatable {
  final String uid;
  final String email;
  final String displayName;
  final String photoUrl;
  final String status;

  const Friend({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.photoUrl,
    required this.status,
  });

  @override
  List<Object?> get props => [uid, email, displayName, photoUrl, status];
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\friends\domain\repositories\friends_repository.dart ===
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';

abstract class FriendsRepository {
  Future<Either<Failure, void>> sendFriendRequest(String currentUserId, String targetEmail);
  Future<Either<Failure, void>> sendFriendRequestByUid(String currentUserId, String targetUid);
  Future<Either<Failure, void>> acceptFriendRequest(String currentUserId, String friendId);
  Future<Either<Failure, void>> removeFriend(String currentUserId, String friendId);
  Stream<Either<Failure, List<Friend>>> watchFriends(String userId);
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\friends\presentation\bloc\friends_bloc.dart ===
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/features/friends/domain/usecases/accept_friend_request.dart';
import 'package:homehq/features/friends/domain/usecases/remove_friend.dart';
import 'package:homehq/features/friends/domain/usecases/send_friend_request.dart';
import 'package:homehq/features/friends/domain/usecases/watch_friends.dart';
import 'package:homehq/features/friends/domain/usecases/send_friend_request_by_uid.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_event.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart';

@injectable
class FriendsBloc extends Bloc<FriendsEvent, FriendsState> {
  final WatchFriends watchFriends;
  final SendFriendRequest sendFriendRequest;
  final SendFriendRequestByUid sendFriendRequestByUid;
  final AcceptFriendRequest acceptFriendRequest;
  final RemoveFriend removeFriend;

  StreamSubscription? _friendsSubscription;

  FriendsBloc({
    required this.watchFriends,
    required this.sendFriendRequest,
    required this.sendFriendRequestByUid,
    required this.acceptFriendRequest,
    required this.removeFriend,
  }) : super(FriendsInitial()) {
    on<WatchFriendsStarted>(_onWatchFriendsStarted);
    on<SendFriendRequestByUidEvent>(_onSendFriendRequestByUid);
    on<FriendsUpdated>(_onFriendsUpdated);
    on<FriendsErrorOccurred>(_onFriendsErrorOccurred);
    on<SendFriendRequestEvent>(_onSendFriendRequest);
    on<AcceptFriendRequestEvent>(_onAcceptFriendRequest);
    on<RemoveFriendEvent>(_onRemoveFriend);
  }

  void _onWatchFriendsStarted(WatchFriendsStarted event, Emitter<FriendsState> emit) {
    emit(FriendsLoading());
    _friendsSubscription?.cancel();
    _friendsSubscription = watchFriends(event.userId).listen(
      (failureOrFriends) {
        failureOrFriends.fold(
          (failure) => add(FriendsErrorOccurred(failure.message)),
          (friends) => add(FriendsUpdated(friends)),
        );
      },
    );
  }

  void _onFriendsUpdated(FriendsUpdated event, Emitter<FriendsState> emit) {
    emit(FriendsLoaded(event.friends));
  }

  void _onFriendsErrorOccurred(FriendsErrorOccurred event, Emitter<FriendsState> emit) {
    emit(FriendsError(event.message));
  }

  Future<void> _onSendFriendRequestByUid(SendFriendRequestByUidEvent event, Emitter<FriendsState> emit) async {
    final result = await sendFriendRequestByUid.call(SendFriendRequestByUidParams(
      currentUserId: event.currentUserId,
      targetUid: event.targetUid,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend request sent!')),
    );
  }

  Future<void> _onSendFriendRequest(SendFriendRequestEvent event, Emitter<FriendsState> emit) async {
    final result = await sendFriendRequest(SendFriendRequestParams(
      currentUserId: event.currentUserId,
      targetEmail: event.targetEmail,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend request sent')),
    );
  }

  Future<void> _onAcceptFriendRequest(AcceptFriendRequestEvent event, Emitter<FriendsState> emit) async {
    final result = await acceptFriendRequest(AcceptFriendRequestParams(
      currentUserId: event.currentUserId,
      friendId: event.friendId,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend request accepted')),
    );
  }

  Future<void> _onRemoveFriend(RemoveFriendEvent event, Emitter<FriendsState> emit) async {
    final result = await removeFriend(RemoveFriendParams(
      currentUserId: event.currentUserId,
      friendId: event.friendId,
    ));
    result.fold(
      (failure) => emit(FriendActionFailure(failure.message)),
      (_) => emit(const FriendActionSuccess('Friend removed')),
    );
  }

  @override
  Future<void> close() {
    _friendsSubscription?.cancel();
    return super.close();
  }
}







=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\friends\presentation\bloc\friends_event.dart ===
import 'package:equatable/equatable.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';

abstract class FriendsEvent extends Equatable {
  const FriendsEvent();

  @override
  List<Object> get props => [];
}

class WatchFriendsStarted extends FriendsEvent {
  final String userId;

  const WatchFriendsStarted(this.userId);

  @override
  List<Object> get props => [userId];
}

class FriendsUpdated extends FriendsEvent {
  final List<Friend> friends;

  const FriendsUpdated(this.friends);

  @override
  List<Object> get props => [friends];
}

class FriendsErrorOccurred extends FriendsEvent {
  final String message;

  const FriendsErrorOccurred(this.message);

  @override
  List<Object> get props => [message];
}

class SendFriendRequestByUidEvent extends FriendsEvent {
  final String currentUserId;
  final String targetUid;

  const SendFriendRequestByUidEvent({
    required this.currentUserId,
    required this.targetUid,
  });

  @override
  List<Object> get props => [currentUserId, targetUid];
}

class SendFriendRequestEvent extends FriendsEvent {
  final String currentUserId;
  final String targetEmail;

  const SendFriendRequestEvent({required this.currentUserId, required this.targetEmail});

  @override
  List<Object> get props => [currentUserId, targetEmail];
}

class AcceptFriendRequestEvent extends FriendsEvent {
  final String currentUserId;
  final String friendId;

  const AcceptFriendRequestEvent({required this.currentUserId, required this.friendId});

  @override
  List<Object> get props => [currentUserId, friendId];
}

class RemoveFriendEvent extends FriendsEvent {
  final String currentUserId;
  final String friendId;

  const RemoveFriendEvent({required this.currentUserId, required this.friendId});

  @override
  List<Object> get props => [currentUserId, friendId];
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\friends\presentation\bloc\friends_state.dart ===
import 'package:equatable/equatable.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';

abstract class FriendsState extends Equatable {
  const FriendsState();
  
  @override
  List<Object> get props => [];
}

class FriendsInitial extends FriendsState {}

class FriendsLoading extends FriendsState {}

class FriendsLoaded extends FriendsState {
  final List<Friend> friends;

  const FriendsLoaded(this.friends);

  @override
  List<Object> get props => [friends];
  
  List<Friend> get pendingReceived => friends.where((f) => f.status == 'pending_received').toList();
  List<Friend> get pendingSent => friends.where((f) => f.status == 'pending_sent').toList();
  List<Friend> get accepted => friends.where((f) => f.status == 'accepted').toList();
}

class FriendsError extends FriendsState {
  final String message;

  const FriendsError(this.message);

  @override
  List<Object> get props => [message];
}

class FriendActionLoading extends FriendsState {}

class FriendActionSuccess extends FriendsState {
  final String message;

  const FriendActionSuccess(this.message);

  @override
  List<Object> get props => [message];
}

class FriendActionFailure extends FriendsState {
  final String message;

  const FriendActionFailure(this.message);

  @override
  List<Object> get props => [message];
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\household\data\models\household_member_model.dart ===
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/household_member.dart';

class HouseholdMemberModel extends HouseholdMember {
  const HouseholdMemberModel({
    required super.uid,
    required super.displayName,
    required super.email,
    super.photoUrl,
    required super.role,
  });

  factory HouseholdMemberModel.fromFirestore(DocumentSnapshot doc, String role) {
    final data = doc.data() as Map<String, dynamic>;
    return HouseholdMemberModel(
      uid: doc.id,
      displayName: data['displayName'] as String? ?? 'Unknown User',
      email: data['email'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      role: role,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'role': role,
    };
  }
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\household\data\models\household_model.dart ===
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/household.dart';

class HouseholdModel extends Household {
  const HouseholdModel({
    required super.id,
    required super.name,
    required super.inviteCode,
    required super.memberIds,
    required super.roles,
    required super.createdBy,
    required super.createdAt,
    required super.updatedAt,
    super.currency,
  });

  factory HouseholdModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    return HouseholdModel(
      id: doc.id,
      name: data['name'] as String? ?? 'Unnamed Household',
      inviteCode: data['inviteCode'] as String? ?? doc.id.substring(0, 6).toUpperCase(),
      memberIds: List<String>.from(data['memberIds'] as List<dynamic>? ?? []),
      roles: Map<String, String>.from(data['roles'] as Map<dynamic, dynamic>? ?? {}),
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      currency: data['currency'] as String? ?? 'PKR',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'inviteCode': inviteCode,
      'memberIds': memberIds,
      'roles': roles,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'currency': currency,
    };
  }

  factory HouseholdModel.fromJson(Map<String, dynamic> json) {
    return HouseholdModel(
      id: json['id'] as String,
      name: json['name'] as String,
      inviteCode: json['inviteCode'] as String,
      memberIds: List<String>.from(json['memberIds'] as List<dynamic>? ?? []),
      roles: Map<String, String>.from(json['roles'] as Map<dynamic, dynamic>? ?? {}),
      createdBy: json['createdBy'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      currency: (json['currency'] as String?) ?? 'PKR',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'inviteCode': inviteCode,
      'memberIds': memberIds,
      'roles': roles,
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'currency': currency,
    };
  }

  factory HouseholdModel.fromEntity(Household household) {
    return HouseholdModel(
      id: household.id,
      name: household.name,
      inviteCode: household.inviteCode,
      memberIds: household.memberIds,
      roles: household.roles,
      createdBy: household.createdBy,
      createdAt: household.createdAt,
      updatedAt: household.updatedAt,
      currency: household.currency,
    );
  }
}





=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\household\domain\entities\household.dart ===
import 'package:equatable/equatable.dart';

class Household extends Equatable {
  final String id;
  final String name;
  final String inviteCode;
  final List<String> memberIds;
  final Map<String, String> roles;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String currency;

  const Household({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.memberIds,
    required this.roles,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.currency = 'PKR',
  });

  bool get isPersonal => name == 'Personal';

  Household copyWith({
    String? id,
    String? name,
    String? inviteCode,
    List<String>? memberIds,
    Map<String, String>? roles,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? currency,
  }) {
    return Household(
      id: id ?? this.id,
      name: name ?? this.name,
      inviteCode: inviteCode ?? this.inviteCode,
      memberIds: memberIds ?? this.memberIds,
      roles: roles ?? this.roles,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      currency: currency ?? this.currency,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        inviteCode,
        memberIds,
        roles,
        createdBy,
        createdAt,
        updatedAt,
        currency,
      ];
}



=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\household\domain\entities\household_member.dart ===
import 'package:equatable/equatable.dart';

class HouseholdMember extends Equatable {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String role;

  const HouseholdMember({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.role,
  });

  bool get isAdmin => role == 'admin';

  @override
  List<Object?> get props => [uid, displayName, email, photoUrl, role];
}


=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\household\domain\repositories\household_repository.dart ===
import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import '../entities/household.dart';
import '../entities/household_member.dart';

abstract class HouseholdRepository {
  Future<Either<Failure, Household>> createHousehold(String name, String currency);
  Future<Either<Failure, Household>> joinHousehold(String inviteCode);
  Future<Either<Failure, void>> addFriendToHousehold(String friendId, String householdId);
  Future<Either<Failure, void>> leaveHousehold(String householdId);
  Future<Either<Failure, List<HouseholdMember>>> getHouseholdMembers(String householdId);
  Future<Either<Failure, void>> setActiveHousehold(String householdId);
  Stream<Either<Failure, Household>> watchHousehold(String householdId);
  Future<Either<Failure, List<Household>>> getUserHouseholds();
}




=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\household\presentation\bloc\household_bloc.dart ===
import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:injectable/injectable.dart';
import '../../domain/entities/household.dart';
import '../../domain/entities/household_member.dart';
import '../../domain/usecases/create_household.dart';
import '../../domain/usecases/get_household_members.dart';
import '../../domain/usecases/get_user_households.dart';
import '../../domain/usecases/join_household.dart';
import '../../domain/usecases/add_friend_to_household.dart';
import '../../domain/usecases/leave_household.dart';
import '../../domain/usecases/set_active_household.dart';
import '../../domain/usecases/watch_household.dart';

sealed class HouseholdEvent extends Equatable {
  const HouseholdEvent();

  @override
  List<Object> get props => [];
}

class CreateHouseholdEvent extends HouseholdEvent {
  final String name;
  final String currency;
  const CreateHouseholdEvent({required this.name, required this.currency});
  @override
  List<Object> get props => [name, currency];
}

class AddFriendToHouseholdEvent extends HouseholdEvent {
  final String friendId;
  final String householdId;

  const AddFriendToHouseholdEvent({required this.friendId, required this.householdId});

  @override
  List<Object> get props => [friendId, householdId];
}

class JoinHouseholdEvent extends HouseholdEvent {
  final String inviteCode;
  const JoinHouseholdEvent(this.inviteCode);
  @override
  List<Object> get props => [inviteCode];
}

class LeaveHouseholdEvent extends HouseholdEvent {
  final String householdId;
  const LeaveHouseholdEvent(this.householdId);
  @override
  List<Object> get props => [householdId];
}

class LoadHouseholdsEvent extends HouseholdEvent {}

class InitializeHouseholdEvent extends HouseholdEvent {
  final String activeHouseholdId;
  const InitializeHouseholdEvent(this.activeHouseholdId);
  @override
  List<Object> get props => [activeHouseholdId];
}





class LoadMembersEvent extends HouseholdEvent {
  final String householdId;
  const LoadMembersEvent(this.householdId);
  @override
  List<Object> get props => [householdId];
}

class SetActiveHouseholdEvent extends HouseholdEvent {
  final String householdId;
  const SetActiveHouseholdEvent(this.householdId);
  @override
  List<Object> get props => [householdId];
}

sealed class HouseholdState extends Equatable {
  const HouseholdState();
  
  @override
  List<Object?> get props => [];
}

class HouseholdInitial extends HouseholdState {}

class HouseholdLoading extends HouseholdState {}

class HouseholdsLoaded extends HouseholdState {
  final List<Household> households;
  final List<HouseholdMember> members;
  final String? activeHouseholdId;

  const HouseholdsLoaded({
    required this.households,
    required this.members,
    this.activeHouseholdId,
  });

  @override
  List<Object?> get props => [households, members, activeHouseholdId];
}

class HouseholdActionSuccess extends HouseholdState {
  final String message;
  const HouseholdActionSuccess(this.message);
  @override
  List<Object> get props => [message];
}

class HouseholdError extends HouseholdState {
  final String message;
  const HouseholdError(this.message);
  @override
  List<Object> get props => [message];
}

@injectable
class HouseholdBloc extends Bloc<HouseholdEvent, HouseholdState> {
  final CreateHousehold createHousehold;
  final JoinHousehold joinHousehold;
  final LeaveHousehold leaveHousehold;
  final GetHouseholdMembers getHouseholdMembers;
  final SetActiveHousehold setActiveHousehold;
  final WatchHousehold watchHousehold;
  final GetUserHouseholds getUserHouseholds;
  final AddFriendToHousehold addFriendToHousehold;

  HouseholdBloc({
    required this.createHousehold,
    required this.joinHousehold,
    required this.leaveHousehold,
    required this.getHouseholdMembers,
    required this.setActiveHousehold,
    required this.watchHousehold,
    required this.getUserHouseholds,
    required this.addFriendToHousehold,
  }) : super(HouseholdInitial()) {
    on<CreateHouseholdEvent>(_onCreateHousehold);
    on<JoinHouseholdEvent>(_onJoinHousehold);
    on<LeaveHouseholdEvent>(_onLeaveHousehold);
    on<LoadHouseholdsEvent>(_onLoadHouseholds);
    on<InitializeHouseholdEvent>(_onInitializeHousehold);
    on<LoadMembersEvent>(_onLoadMembers);
    on<AddFriendToHouseholdEvent>(_onAddFriendToHousehold);
    on<SetActiveHouseholdEvent>(_onSetActiveHousehold);
  }

  Future<void> _onCreateHousehold(CreateHouseholdEvent event, Emitter<HouseholdState> emit) async {
    emit(HouseholdLoading());
    final result = await createHousehold(CreateHouseholdParams(name: event.name, currency: event.currency));
    result.fold(
      (failure) => emit(HouseholdError(failure.message)),
      (household) => emit(const HouseholdActionSuccess('Household created successfully')),
    );
  }

  Future<void> _onJoinHousehold(JoinHouseholdEvent event, Emitter<HouseholdState> emit) async {
    emit(HouseholdLoading());
    final result = await joinHousehold(event.inviteCode);
    result.fold(
      (failure) => emit(HouseholdError(failure.message)),
      (household) => emit(const HouseholdActionSuccess('Joined household successfully')),
    );
  }

  Future<void> _onAddFriendToHousehold(AddFriendToHouseholdEvent event, Emitter<HouseholdState> emit) async {
    emit(HouseholdLoading());
    final result = await addFriendToHousehold(AddFriendToHouseholdParams(
      friendId: event.friendId,
      householdId: event.householdId,
    ));
    result.fold(
      (failure) => emit(HouseholdError(failure.message)),
      (_) {
        emit(const HouseholdActionSuccess('Friend added to household!'));
        add(LoadMembersEvent(event.householdId));
      },
    );
  }

  Future<void> _onLeaveHousehold(LeaveHouseholdEvent event, Emitter<HouseholdState> emit) async {
    emit(HouseholdLoading());
    final result = await leaveHousehold(event.householdId);
    result.fold(
      (failure) => emit(HouseholdError(failure.message)),
      (success) => emit(const HouseholdActionSuccess('Left household')),
    );
  }

  Future<void> _onLoadHouseholds(LoadHouseholdsEvent event, Emitter<HouseholdState> emit) async {
    emit(HouseholdLoading());
    final result = await getUserHouseholds(const NoParams());
    result.fold(
      (failure) => emit(HouseholdError(failure.message)),
      (households) {
        emit(HouseholdsLoaded(households: households, members: const []));
      },
    );
  }

  Future<void> _onLoadMembers(LoadMembersEvent event, Emitter<HouseholdState> emit) async {
    final result = await getHouseholdMembers(event.householdId);
    result.fold(
      (failure) => emit(HouseholdError(failure.message)),
      (members) {
        if (state is HouseholdsLoaded) {
          final currentState = state as HouseholdsLoaded;
          emit(HouseholdsLoaded(
            households: currentState.households,
            members: members,
            activeHouseholdId: currentState.activeHouseholdId,
          ));
        }
      },
    );
  }

  Future<void> _onSetActiveHousehold(SetActiveHouseholdEvent event, Emitter<HouseholdState> emit) async {
    final result = await setActiveHousehold(event.householdId);
    result.fold(
      (failure) => emit(HouseholdError(failure.message)),
      (success) {
        if (state is HouseholdsLoaded) {
          final currentState = state as HouseholdsLoaded;
          emit(HouseholdsLoaded(
            households: currentState.households,
            members: currentState.members,
            activeHouseholdId: event.householdId,
          ));
        }
      },
    );
  }
  Future<void> _onInitializeHousehold(InitializeHouseholdEvent event, Emitter<HouseholdState> emit) async {
    emit(HouseholdLoading());
    final householdsResult = await getUserHouseholds(const NoParams());
    await householdsResult.fold(
      (failure) async => emit(HouseholdError(failure.message)),
      (households) async {
        if (event.activeHouseholdId.isNotEmpty) {
          final membersResult = await getHouseholdMembers(event.activeHouseholdId);
          membersResult.fold(
            (failure) => emit(HouseholdError(failure.message)),
            (members) => emit(HouseholdsLoaded(households: households, members: members, activeHouseholdId: event.activeHouseholdId)),
          );
        } else {
          emit(HouseholdsLoaded(households: households, members: const []));
        }
      },
    );
  }
}









=== C:\Users\abdul\.gemini\antigravity\scratch\homehq\lib\features\settings\presentation\bloc\settings_bloc.dart ===
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

sealed class SettingsEvent extends Equatable {
  const SettingsEvent();
  @override
  List<Object> get props => [];
}

class UpdateCurrency extends SettingsEvent {
  final String currencyCode;
  const UpdateCurrency(this.currencyCode);
  @override
  List<Object> get props => [currencyCode];
}

class UpdateTheme extends SettingsEvent {
  final ThemeMode themeMode;
  const UpdateTheme(this.themeMode);
  @override
  List<Object> get props => [themeMode];
}

class UpdateNotifications extends SettingsEvent {
  final bool enabled;
  const UpdateNotifications(this.enabled);
  @override
  List<Object> get props => [enabled];
}

class SettingsState extends Equatable {
  final String currencyCode;
  final ThemeMode themeMode;
  final bool notificationsEnabled;

  const SettingsState({
    required this.currencyCode,
    required this.themeMode,
    required this.notificationsEnabled,
  });

  SettingsState copyWith({
    String? currencyCode,
    ThemeMode? themeMode,
    bool? notificationsEnabled,
  }) {
    return SettingsState(
      currencyCode: currencyCode ?? this.currencyCode,
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    );
  }

  @override
  List<Object> get props => [currencyCode, themeMode, notificationsEnabled];
}

@injectable
class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  final Box<dynamic> _box;

  SettingsBloc(@Named('settingsBox') this._box) : super(SettingsState(
    currencyCode: _box.get('currencyCode', defaultValue: 'USD') as String,
    themeMode: ThemeMode.values[_box.get('themeMode', defaultValue: 0) as int],
    notificationsEnabled: _box.get('notificationsEnabled', defaultValue: true) as bool,
  )) {
    on<UpdateCurrency>((event, emit) {
      _box.put('currencyCode', event.currencyCode);
      emit(state.copyWith(currencyCode: event.currencyCode));
    });

    on<UpdateTheme>((event, emit) {
      _box.put('themeMode', event.themeMode.index);
      emit(state.copyWith(themeMode: event.themeMode));
    });

    on<UpdateNotifications>((event, emit) {
      _box.put('notificationsEnabled', event.enabled);
      emit(state.copyWith(notificationsEnabled: event.enabled));
    });
  }
}

