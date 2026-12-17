import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:app_links/app_links.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'core/di/injection.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/data/datasources/auth_remote_data_source.dart';
import 'features/household/presentation/bloc/household_bloc.dart';
import 'features/household/data/datasources/household_remote_data_source.dart';
import 'features/household/presentation/widgets/space_joined_dialog.dart';

import 'features/settings/presentation/bloc/settings_bloc.dart';
import 'features/friends/presentation/bloc/friends_bloc.dart';
import 'features/friends/presentation/bloc/friends_event.dart';
import 'features/friends/data/datasources/friends_remote_data_source.dart';
import 'features/friends/presentation/widgets/friend_connected_dialog.dart';
import 'features/chore/presentation/bloc/chore_list_bloc.dart';
import 'core/widgets/loading_overlay.dart';

class SettleSmartApp extends StatefulWidget {
  const SettleSmartApp({super.key});

  @override
  State<SettleSmartApp> createState() => _SettleSmartAppState();
}

class _SettleSmartAppState extends State<SettleSmartApp> {
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;
  late final GoRouter _router;
  late final AuthBloc _authBloc;
  late final HouseholdBloc _householdBloc;
  Uri? _pendingDeepLink;

  @override
  void initState() {
    super.initState();
    _authBloc = sl<AuthBloc>();
    _householdBloc = sl<HouseholdBloc>();
    final authState = _authBloc.state;
    if (authState is Authenticated) {
      final hid = authState.user.activeHouseholdId ?? authState.user.personalHouseholdId ?? '';
      _householdBloc.add(InitializeHouseholdEvent(hid));
    } else {
      _householdBloc.add(LoadHouseholdsEvent());
    }
    _router = AppRouter.router(_authBloc, _householdBloc);
    _initDeepLinks();
  }

  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();
    
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        unawaited(_handleDeepLink(initialUri));
      }
    } catch (e) {
      debugPrint('Failed to get initial deep link: $e');
    }

    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      unawaited(_handleDeepLink(uri));
    }, onError: (Object err) {
      debugPrint('Deep link stream error: $err');
    });
  }

  Future<void> _handleDeepLink(Uri uri) async {
    debugPrint('Received deep link: $uri');

    // 1. Process Supabase Auth callback (e.g. io.supabase.settlesmart://login-callback)
    final isAuthCallback = (uri.scheme == 'io.supabase.settlesmart' && uri.host == 'login-callback') ||
        uri.path.contains('login-callback') ||
        uri.queryParameters.containsKey('token_hash') ||
        uri.queryParameters.containsKey('refresh_token') ||
        (uri.hasFragment && (uri.fragment.contains('token_hash') || uri.fragment.contains('refresh_token')));

    if (isAuthCallback) {
      try {
        final params = <String, String>{};
        if (uri.queryParameters.isNotEmpty) {
          params.addAll(uri.queryParameters);
        }
        if (uri.hasFragment && uri.fragment.isNotEmpty) {
          params.addAll(Uri.splitQueryString(uri.fragment));
        }

        debugPrint('Auth deep link received with keys: ${params.keys.toList()}');

        if (params.containsKey('token_hash')) {
          final tokenHash = params['token_hash']!;
          final type = params['type'];
          final otpType = (type == 'recovery')
              ? OtpType.recovery
              : ((type == 'email_change') ? OtpType.emailChange : OtpType.signup);
          await Supabase.instance.client.auth.verifyOTP(tokenHash: tokenHash, type: otpType);
        } else if (params.containsKey('refresh_token')) {
          try {
            await Supabase.instance.client.auth.setSession(params['refresh_token']!);
          } catch (_) {
            await Supabase.instance.client.auth.getSessionFromUrl(uri);
          }
        } else {
          await Supabase.instance.client.auth.getSessionFromUrl(uri);
        }

        // Immediately fetch user profile and transition AuthBloc to Authenticated
        final currentSession = Supabase.instance.client.auth.currentSession;
        if (currentSession != null) {
          final userModel = await sl<AuthRemoteDataSource>().getCurrentUser();
          if (userModel != null) {
            _authBloc.add(AuthStateChanged(userModel));
          }
        }

        debugPrint('Supabase Auth session successfully established via deep link');
      } catch (e) {
        debugPrint('Error handling auth deep link: $e');
      }
    }

    // 2. Extract invite parameters (friends and spaces)
    String? friendTag = uri.queryParameters['friend'] ?? uri.queryParameters['tag'] ?? uri.queryParameters['friend_tag'];
    String? friendUid = uri.queryParameters['uid'] ?? uri.queryParameters['friend_uid'];
    String? spaceCode = uri.queryParameters['space'] ?? uri.queryParameters['household'] ?? uri.queryParameters['code'] ?? uri.queryParameters['space_code'];

    // Also check if encoded in referrer parameter
    if (uri.queryParameters.containsKey('referrer')) {
      final ref = uri.queryParameters['referrer'] ?? '';
      final refParams = Uri.splitQueryString(ref);
      friendTag ??= refParams['friend'] ?? refParams['tag'] ?? refParams['friend_tag'];
      friendUid ??= refParams['uid'] ?? refParams['friend_uid'];
      spaceCode ??= refParams['space'] ?? refParams['household'] ?? refParams['code'];
    }

    // If an invite was detected, process it
    if (friendTag != null || friendUid != null || spaceCode != null) {
      final authState = _authBloc.state;
      if (authState is! Authenticated) {
        debugPrint('User not authenticated yet; saving pending invite deep link: $uri');
        _pendingDeepLink = uri;
        return;
      }

      final currentUserId = authState.user.uid;

      // A. Process Friend invite: Automatically accept and connect as friends!
      if (friendTag != null || friendUid != null) {
        try {
          final connectedName = await sl<FriendsRemoteDataSource>().autoAcceptFriend(
            currentUserId: currentUserId,
            targetTag: friendTag,
            targetUid: friendUid,
          );

          if (connectedName == '__SELF__') {
            _router.go('/friends');
            final navContext = AppRouter.rootNavigatorKey.currentContext;
            if (navContext != null && navContext.mounted) {
              ScaffoldMessenger.of(navContext).showSnackBar(
                const SnackBar(
                  content: Text('This is your personal invite link! Share it with friends to connect.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } else if (connectedName != null) {
            debugPrint('Auto-accepted friendship with $connectedName');
            sl<FriendsBloc>().add(WatchFriendsStarted(currentUserId));
            _router.go('/friends');
            unawaited(_showCelebrationDialogWithRetry(connectedName));
          } else {
            // Target was not found or network issue; still redirect to friends tab
            sl<FriendsBloc>().add(WatchFriendsStarted(currentUserId));
            _router.go('/friends');
            unawaited(Future<void>.delayed(const Duration(milliseconds: 400), () {
              final navContext = AppRouter.rootNavigatorKey.currentContext;
              if (navContext != null && navContext.mounted) {
                ScaffoldMessenger.of(navContext).showSnackBar(
                  SnackBar(
                    content: Text('Friend invite link received ($friendTag), but profile was not found.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }));
          }
        } catch (e) {
          debugPrint('Error auto-accepting friend invite: $e');
          _router.go('/friends');
        }
      }

      // B. Process Space invite: Automatically join the space & redirect to Manage Space!
      if (spaceCode != null && spaceCode.trim().isNotEmpty) {
        try {
          final cleanCode = spaceCode.replaceAll('-', '').trim();
          debugPrint('Auto-joining space with code: $cleanCode');

          final joinedSpace = await sl<HouseholdRemoteDataSource>().autoJoinHouseholdByCode(cleanCode);

          if (joinedSpace != null) {
            debugPrint('Auto-joined space: ${joinedSpace.name} (${joinedSpace.id})');
            _householdBloc.add(LoadHouseholdsEvent());
            _householdBloc.add(SetActiveHouseholdEvent(joinedSpace.id));
            _householdBloc.add(LoadMembersEvent(joinedSpace.id));
            _router.go('/household/settings', extra: joinedSpace.id);
            unawaited(_showSpaceCelebrationDialogWithRetry(
              joinedSpace.name,
              inviteCode: joinedSpace.inviteCode.isNotEmpty ? joinedSpace.inviteCode : cleanCode,
            ));
          } else {
            debugPrint('Space with code $cleanCode could not be found');
            _router.go('/household/settings');
            unawaited(Future<void>.delayed(const Duration(milliseconds: 400), () {
              final navContext = AppRouter.rootNavigatorKey.currentContext;
              if (navContext != null && navContext.mounted) {
                ScaffoldMessenger.of(navContext).showSnackBar(
                  SnackBar(
                    content: Text('Space invite link received ($spaceCode), but space was not found.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }));
          }
        } catch (e) {
          debugPrint('Error auto-joining space: $e');
          _router.go('/household/settings');
        }
      }
    }
  }

  Future<void> _showCelebrationDialogWithRetry(String friendName, {int maxAttempts = 6}) async {
    for (int i = 0; i < maxAttempts; i++) {
      await Future<void>.delayed(Duration(milliseconds: 250 + (i * 150)));
      final navContext = AppRouter.rootNavigatorKey.currentContext;
      if (navContext != null && navContext.mounted) {
        await FriendConnectedDialog.show(navContext, friendName: friendName);
        return;
      }
    }
  }

  Future<void> _showSpaceCelebrationDialogWithRetry(
    String spaceName, {
    String? inviteCode,
    int maxAttempts = 6,
  }) async {
    for (int i = 0; i < maxAttempts; i++) {
      await Future<void>.delayed(Duration(milliseconds: 250 + (i * 150)));
      final navContext = AppRouter.rootNavigatorKey.currentContext;
      if (navContext != null && navContext.mounted) {
        await SpaceJoinedDialog.show(
          navContext,
          spaceName: spaceName,
          inviteCode: inviteCode,
        );
        return;
      }
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(
          value: _authBloc,
        ),
        BlocProvider<HouseholdBloc>.value(
          value: _householdBloc,
        ),
        BlocProvider<SettingsBloc>(
          create: (context) => sl<SettingsBloc>(),
        ),
        BlocProvider<FriendsBloc>(
          create: (context) {
            final bloc = sl<FriendsBloc>();
            final authState = _authBloc.state;
            if (authState is Authenticated) {
              bloc.add(WatchFriendsStarted(authState.user.uid));
            }
            return bloc;
          },
        ),
        BlocProvider<ChoreListBloc>(
          create: (context) {
            final bloc = sl<ChoreListBloc>();
            final authState = _authBloc.state;
            if (authState is Authenticated) {
              final hid = authState.user.activeHouseholdId ?? authState.user.personalHouseholdId ?? '';
              if (hid.isNotEmpty) {
                bloc.add(WatchChoresEvent(hid));
              }
            }
            return bloc;
          },
        ),
      ],
      child: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, settingsState) {
          return Builder(
            builder: (context) {
              return BlocListener<AuthBloc, AuthState>(
                listener: (context, state) {
                  if (state is Authenticated) {
                    LoadingOverlay.hide();
                    final hid = state.user.activeHouseholdId ?? state.user.personalHouseholdId ?? '';
                    if (hid.isNotEmpty) {
                      context.read<HouseholdBloc>().add(InitializeHouseholdEvent(hid));
                    } else {
                      context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                    }
                    context.read<FriendsBloc>().add(WatchFriendsStarted(state.user.uid));
                    if (_pendingDeepLink != null) {
                      final pending = _pendingDeepLink!;
                      _pendingDeepLink = null;
                      unawaited(_handleDeepLink(pending));
                    }
                  } else if (state is Unauthenticated) {
                    LoadingOverlay.hide();
                    context.read<HouseholdBloc>().add(const ClearHouseholdEvent());
                    context.read<FriendsBloc>().add(const ClearFriendsEvent());
                    context.read<ChoreListBloc>().add(const ClearChoresEvent());
                  }
                },
                child: MaterialApp.router(
                  title: 'SettleSmart',
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: settingsState.themeMode,
                  themeAnimationDuration: const Duration(milliseconds: 350),
                  themeAnimationCurve: Curves.easeInOutCubic,
                  routerConfig: _router,
                  debugShowCheckedModeBanner: false,
                  builder: (context, child) {
                    if (child == null) return const SizedBox.shrink();
                    final mediaQuery = MediaQuery.of(context);
                    return MediaQuery(
                      data: mediaQuery.copyWith(
                        textScaler: mediaQuery.textScaler.clamp(
                          minScaleFactor: 0.85,
                          maxScaleFactor: 1.15,
                        ),
                      ),
                      child: child,
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
