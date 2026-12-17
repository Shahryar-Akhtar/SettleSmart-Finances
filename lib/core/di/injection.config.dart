// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:get_it/get_it.dart' as _i174;
import 'package:google_sign_in/google_sign_in.dart' as _i116;
import 'package:hive_ce/hive.dart' as _i738;
import 'package:injectable/injectable.dart' as _i526;
import 'package:supabase_flutter/supabase_flutter.dart' as _i454;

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
import '../services/chat_service.dart' as _i698;
import '../services/settlement_service.dart' as _i78;
import 'register_module.dart' as _i291;
import 'supabase_module.dart' as _i695;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final registerModule = _$RegisterModule();
    final supabaseModule = _$SupabaseModule();
    gh.lazySingleton<_i116.GoogleSignIn>(() => registerModule.googleSignIn);
    gh.lazySingleton<_i738.Box<dynamic>>(() => registerModule.expenseBox);
    gh.lazySingleton<_i454.SupabaseClient>(() => supabaseModule.supabaseClient);
    gh.lazySingleton<_i1029.ExpenseLocalDataSource>(
      () => _i1029.ExpenseLocalDataSourceImpl(gh<_i738.Box<dynamic>>()),
    );
    gh.lazySingleton<_i192.ChoreRemoteDataSource>(
      () => _i192.ChoreRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i738.Box<dynamic>>(
      () => registerModule.settingsBox,
      instanceName: 'settingsBox',
    );
    gh.lazySingleton<_i258.DashboardRemoteDataSource>(
      () => _i258.DashboardRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i466.ChoreRepository>(
      () => _i408.ChoreRepositoryImpl(gh<_i192.ChoreRemoteDataSource>()),
    );
    gh.lazySingleton<_i960.HouseholdRemoteDataSource>(
      () => _i960.HouseholdRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i107.AuthRemoteDataSource>(
      () => _i107.AuthRemoteDataSourceImpl(
        gh<_i454.SupabaseClient>(),
        gh<_i116.GoogleSignIn>(),
      ),
    );
    gh.lazySingleton<_i698.ChatService>(
      () => _i698.ChatService(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i78.SettlementService>(
      () => _i78.SettlementService(gh<_i454.SupabaseClient>()),
    );
    gh.factory<_i585.SettingsBloc>(
      () => _i585.SettingsBloc(
        gh<_i738.Box<dynamic>>(instanceName: 'settingsBox'),
      ),
    );
    gh.lazySingleton<_i66.ExpenseRemoteDataSource>(
      () => _i66.ExpenseRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i815.FriendsRemoteDataSource>(
      () => _i815.FriendsRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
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
    gh.lazySingleton<_i30.FriendsRepository>(
      () => _i120.FriendsRepositoryImpl(gh<_i815.FriendsRemoteDataSource>()),
    );
    gh.factory<_i18.ChoreFormBloc>(
      () =>
          _i18.ChoreFormBloc(gh<_i605.CreateChore>(), gh<_i667.UpdateChore>()),
    );
    gh.lazySingleton<_i787.AuthRepository>(
      () => _i153.AuthRepositoryImpl(gh<_i107.AuthRemoteDataSource>()),
    );
    gh.lazySingleton<_i385.HouseholdRepository>(
      () =>
          _i244.HouseholdRepositoryImpl(gh<_i960.HouseholdRemoteDataSource>()),
    );
    gh.factory<_i635.ChoreListBloc>(
      () => _i635.ChoreListBloc(
        gh<_i358.GetChores>(),
        gh<_i626.WatchChores>(),
        gh<_i830.DeleteChore>(),
        gh<_i196.ToggleChore>(),
      ),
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

class _$RegisterModule extends _i291.RegisterModule {}

class _$SupabaseModule extends _i695.SupabaseModule {}
