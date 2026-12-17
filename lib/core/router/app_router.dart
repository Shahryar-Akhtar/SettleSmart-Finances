import 'package:homehq/features/chat/presentation/pages/chat_page.dart';
import 'package:homehq/features/chat/presentation/pages/space_chat_page.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:homehq/core/widgets/animated_indexed_stack.dart';
import 'package:homehq/features/settings/presentation/pages/help_page.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../services/plan_selection_gate_service.dart';
import '../../features/subscription/presentation/pages/plan_selection_page.dart';
import 'route_names.dart';
import 'route_observer.dart';
import 'main_shell.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/dashboard/presentation/pages/notifications_page.dart';
import '../../features/expense/presentation/pages/expense_list_page.dart';
import '../../features/expense/presentation/pages/add_expense_page.dart';
import '../../features/expense/presentation/pages/review_receipt_page.dart';
import '../../features/expense/presentation/bloc/expense_form_bloc.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import '../../features/expense/domain/entities/expense.dart';
import '../../features/expense/data/models/expense_model.dart';
import '../../features/chore/presentation/pages/chore_list_page.dart';
import '../../features/chore/presentation/pages/add_chore_page.dart';
import '../../features/chore/domain/entities/chore.dart';
import '../../features/chore/data/models/chore_model.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/friends/presentation/pages/qr_scanner_page.dart';
import '../../features/auth/presentation/pages/edit_profile_page.dart';
import '../../features/household/presentation/pages/create_household_page.dart';
import '../../features/household/presentation/pages/join_household_page.dart';
import '../../features/household/presentation/pages/household_settings_page.dart';
import '../../features/household/presentation/bloc/household_bloc.dart';
import '../../features/household/data/models/household_model.dart';
import '../../features/household/data/models/household_member_model.dart';
import 'package:homehq/features/profile/presentation/pages/profile_page.dart';
import 'package:homehq/features/splash/presentation/pages/splash_page.dart';
import 'package:homehq/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:homehq/features/friends/presentation/pages/friends_page.dart';


import 'package:homehq/features/statement_import/presentation/pages/statement_import_page.dart';
import 'package:homehq/features/budget/presentation/pages/budget_hub_page.dart';
import 'package:homehq/features/mascot/presentation/pages/notey_playground_page.dart';
import 'package:homehq/features/budget/presentation/pages/category_budgets_page.dart';
import 'package:homehq/features/budget/presentation/pages/fixed_bills_page.dart';
import 'package:homehq/features/budget/presentation/pages/savings_goals_page.dart';
import 'package:homehq/features/budget/presentation/pages/ai_insights_page.dart';
import 'package:homehq/features/budget/domain/entities/vault_asset.dart';
import 'package:homehq/features/budget/presentation/pages/asset_vault_page.dart';
import 'package:homehq/features/budget/presentation/pages/add_asset_page.dart';
import 'package:homehq/features/budget/presentation/pages/asset_detail_page.dart';
import 'package:homehq/features/budget/presentation/pages/all_spaces_analytics_page.dart';
import 'package:homehq/features/expense/presentation/pages/personal_expenses_page.dart';



/// Converts a [Stream] into a [ChangeNotifier] for [GoRouter.refreshListenable].
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen(
      (dynamic _) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (hasListeners) {
            notifyListeners();
          }
        });
      },
    );
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Application router configuration using [GoRouter].
///
/// Implements auth-guarded routing with a [StatefulShellRoute] for
/// bottom navigation tab persistence.
class AppRouter {
  AppRouter._();

  static final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>();

  /// Root navigator key for dialogs, overlays, and deep-link actions across the app.
  static GlobalKey<NavigatorState> get rootNavigatorKey => _rootNavigatorKey;

  /// Creates and returns the configured [GoRouter] instance.
  ///
  /// Builds the reactive [Listenable] that re-evaluates router redirects
  /// whenever auth state or mandatory plan-selection gate state changes.
  static Listenable createRefreshListenable(AuthBloc authBloc) {
    return Listenable.merge([
      GoRouterRefreshStream(authBloc.stream),
      PlanSelectionGateService.listenable,
    ]);
  }

  /// Resolves global route redirects for auth, mandatory post-signup plan
  /// selection, and guest access guards.
  static String? resolveRedirect(AuthBloc authBloc, String matchedLocation) {
    final authState = authBloc.state;
    final isAuthenticated = authState is Authenticated;
    final isAuthRoute = matchedLocation.startsWith('/auth');
    final isPlanSelectionRoute =
        matchedLocation == RouteNames.planSelectionPath;
    final isSplashRoute = matchedLocation == '/';
    final requiresPlanSelection = isAuthenticated &&
        PlanSelectionGateService.isPendingForUser(authState.user.uid);

    if (requiresPlanSelection) {
      if (!isPlanSelectionRoute && !isSplashRoute) {
        return RouteNames.planSelectionPath;
      }
      return null;
    }

    if (isPlanSelectionRoute) {
      return '/dashboard';
    }

    if (isAuthenticated && isAuthRoute) {
      return '/dashboard';
    }

    if (!isAuthenticated && matchedLocation == '/mascot') {
      return '/dashboard';
    }

    return null;
  }

  /// Requires an [AuthBloc] to reactively redirect based on auth state.
    static GoRouter router(AuthBloc authBloc, HouseholdBloc householdBloc) {
    return GoRouter(
      navigatorKey: _rootNavigatorKey,
      observers: [appRouteObserver],
      initialLocation: '/',
      refreshListenable: createRefreshListenable(authBloc),
      redirect: (context, state) =>
          resolveRedirect(authBloc, state.matchedLocation),
      routes: [
    GoRoute(
      path: '/',
      name: 'splash',
      builder: (context, state) => const SplashPage(),
    ),
    GoRoute(
      path: '/onboarding',
      name: RouteNames.onboarding,
      builder: (context, state) => const OnboardingPage(),
    ),
        // --- Auth Routes ---
        GoRoute(
          path: '/auth/login',
          name: RouteNames.login,
          builder: (context, state) => const LoginPage(),
        ),
        GoRoute(
          path: '/auth/register',
          name: RouteNames.register,
          builder: (context, state) => const RegisterPage(),
        ),
        GoRoute(
          path: '/auth/forgot-password',
          name: RouteNames.forgotPassword,
          builder: (context, state) => const ForgotPasswordPage(),
        ),
        GoRoute(
          path: RouteNames.planSelectionPath,
          name: RouteNames.planSelection,
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => const PlanSelectionPage(),
        ),
        // --- Household Routes ---
        GoRoute(
          path: '/household/create',
          name: RouteNames.createHousehold,
          builder: (context, state) => const CreateHouseholdPage(),
        ),
        GoRoute(
          path: '/household/join',
          name: RouteNames.joinHousehold,
          builder: (context, state) => const JoinHouseholdPage(),
        ),
        GoRoute(
          path: '/household/settings',
          name: RouteNames.household,
          builder: (context, state) {
            final spaceId = state.extra as String? ?? state.uri.queryParameters['id'];
            return HouseholdSettingsPage(initialHouseholdId: spaceId);
          },
        ),

        GoRoute(
          path: '/friends/scan',
          name: 'qr_scanner',
          builder: (context, state) => const QrScannerPage(),
        ),
        GoRoute(
          path: '/profile/edit',
          name: 'edit_profile',
          builder: (context, state) => const EditProfilePage(),
        ),
        GoRoute(
            path: '/chat',
            name: RouteNames.chat,
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>? ?? {};
              return ChatPage(
                friendId: extra['friendId'] as String? ?? '',
                friendName: extra['friendName'] as String? ?? 'Unknown',
                friendPhotoUrl: extra['friendPhotoUrl'] as String?,
                currentUserId: extra['currentUserId'] as String? ?? '',
              );
            },
          ),
        GoRoute(
            path: '/space-chat',
            name: RouteNames.spaceChat,
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) {
              Household? household;
              List<HouseholdMember>? members;

              final extraObj = state.extra;
              Map<dynamic, dynamic>? extraMap;

              if (extraObj is Household) {
                household = extraObj;
              } else if (extraObj is Map) {
                extraMap = extraObj;
                final rawHousehold = extraMap['household'];
                if (rawHousehold is Household) {
                  household = rawHousehold;
                } else if (rawHousehold is Map) {
                  try {
                    household = HouseholdModel.fromJson(Map<dynamic, dynamic>.from(rawHousehold));
                  } catch (_) {}
                } else if (extraMap.containsKey('id') &&
                    (extraMap.containsKey('name') ||
                        extraMap.containsKey('currency') ||
                        extraMap.containsKey('inviteCode') ||
                        extraMap.containsKey('invite_code'))) {
                  try {
                    household = HouseholdModel.fromJson(Map<dynamic, dynamic>.from(extraMap));
                  } catch (_) {}
                }

                final rawMembers = extraMap['members'];
                if (rawMembers is List) {
                  members = rawMembers.map((m) {
                    if (m is HouseholdMember) return m;
                    if (m is Map) {
                      try {
                        return HouseholdMemberModel.fromJson(Map<String, dynamic>.from(m));
                      } catch (_) {}
                    }
                    return null;
                  }).whereType<HouseholdMember>().toList();
                }
              }

              // Resolve household by ID if not yet resolved
              final householdId = extraMap?['householdId']?.toString() ??
                  extraMap?['id']?.toString() ??
                  state.uri.queryParameters['householdId'] ??
                  state.uri.queryParameters['id'] ??
                  '';

              if (household == null && householdId.isNotEmpty) {
                try {
                  final hBloc = context.read<HouseholdBloc>();
                  if (hBloc.state is HouseholdsLoaded) {
                    final loaded = hBloc.state as HouseholdsLoaded;
                    for (final h in loaded.households) {
                      if (h.id == householdId) {
                        household = h;
                        if ((members == null || members.isEmpty) &&
                            loaded.activeHouseholdId == householdId) {
                          members = loaded.members;
                        }
                        break;
                      }
                    }
                  }
                } catch (_) {}

                if (household == null) {
                  try {
                    if (Hive.isBoxOpen('settings_box')) {
                      final box = Hive.box<dynamic>('settings_box');
                      final raw = box.get('cached_households');
                      if (raw is List) {
                        for (final item in raw) {
                          if (item is Map && item['id']?.toString() == householdId) {
                            household = HouseholdModel.fromJson(Map<dynamic, dynamic>.from(item));
                            break;
                          }
                        }
                      }
                    }
                  } catch (_) {}
                }

                if (household == null && (householdId == 'demo' || householdId == 'guest')) {
                  household = Household.demo;
                }
              }

              if (household == null) {
                return Scaffold(
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  appBar: AppBar(
                    title: const Text('Space Chat'),
                    leading: IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  body: const Center(
                    child: Text('Space not found', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                );
              }

              if (members == null || members.isEmpty) {
                try {
                  final hBloc = context.read<HouseholdBloc>();
                  if (hBloc.state is HouseholdsLoaded) {
                    final loaded = hBloc.state as HouseholdsLoaded;
                    if (loaded.activeHouseholdId == household.id && loaded.members.isNotEmpty) {
                      members = loaded.members;
                    }
                  }
                } catch (_) {}
              }

              return SpaceChatPage(
                household: household,
                members: members,
              );
            },
          ),
          GoRoute(
          path: '/profile',
          name: 'profile',
          builder: (context, state) => const ProfilePage(),
        ),
        GoRoute(
          path: '/settings',
          name: RouteNames.settings,
          builder: (context, state) => const SettingsPage(),
        ),
        GoRoute(
          path: '/help',
          name: RouteNames.help,
          builder: (context, state) => const HelpPage(),
        ),
        GoRoute(
          path: '/notifications',
          name: 'notifications',
          builder: (context, state) => const NotificationsPage(),
        ),
        GoRoute(
          path: '/mascot',
          name: RouteNames.mascot,
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => const NoteyPlaygroundPage(),
        ),

        // --- Budget Hub Route ---
        GoRoute(
          path: '/budget',
          name: RouteNames.budgetHub,
          builder: (context, state) => const BudgetHubPage(),
        ),
        GoRoute(
          path: '/budget/categories',
          name: RouteNames.categoryBudgets,
          builder: (context, state) => const CategoryBudgetsPage(),
        ),
        GoRoute(
          path: '/budget/fixed',
          name: RouteNames.fixedBills,
          builder: (context, state) => const FixedBillsPage(),
        ),
        GoRoute(
          path: '/budget/savings',
          name: RouteNames.savingsGoals,
          builder: (context, state) => const SavingsGoalsPage(),
        ),
        GoRoute(
          path: '/budget/insights',
          name: RouteNames.aiInsights,
          builder: (context, state) => const AIInsightsPage(),
        ),
        GoRoute(
          path: '/budget/vault',
          name: RouteNames.assetVault,
          builder: (context, state) => const AssetVaultPage(),
        ),
        GoRoute(
          path: '/budget/vault/add',
          name: RouteNames.addAsset,
          builder: (context, state) {
            final asset = state.extra is VaultAsset ? state.extra as VaultAsset : null;
            return AddAssetPage(existingAsset: asset);
          },
        ),
        GoRoute(
          path: '/budget/vault/detail',
          name: RouteNames.assetDetail,
          builder: (context, state) {
            if (state.extra is! VaultAsset) {
              return const Scaffold(
                body: Center(child: Text('Asset not found')),
              );
            }
            final asset = state.extra as VaultAsset;
            return AssetDetailPage(asset: asset);
          },
        ),
        GoRoute(
          path: '/budget/analytics',
          name: RouteNames.allSpacesAnalytics,
          builder: (context, state) {
            final extra = state.extra as Map<String, dynamic>?;
            return AllSpacesAnalyticsPage(
              initialMonth: extra?['month'] as DateTime?,
            );
          },
        ),
        GoRoute(
          path: '/budget/personal_expenses',
            name: 'personal_expenses',
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>?;
              return PersonalExpensesPage(
                startDate: extra?['startDate'] as DateTime?,
                endDate: extra?['endDate'] as DateTime?,
                initialCategory: extra?['category'] as String?,
                initialSpaceId: extra?['spaceId'] as String?,
              );
            },
          ),
          GoRoute(
            path: '/budget/expenses',
            name: 'budget_expenses',
            builder: (context, state) {
              final authState = authBloc.state;
              final hState = householdBloc.state;
              final hid = (hState is HouseholdsLoaded)
                  ? (hState.activeHouseholdId ?? '')
                  : (authState is Authenticated
                      ? (authState.user.activeHouseholdId ?? authState.user.personalHouseholdId ?? '')
                      : '');
              final extra = state.extra as Map<String, dynamic>?;
              return ExpenseListPage(
                key: ValueKey(hid),
                activeHouseholdId: hid,
                initialStartDate: extra?['startDate'] as DateTime?,
                initialEndDate: extra?['endDate'] as DateTime?,
              );
            },
          ),


        // --- Statement Import Route ---
        GoRoute(
          path: '/statement/import',
          name: RouteNames.statementImport,
          builder: (context, state) => const StatementImportPage(),
        ),

        // --- Main Shell with Bottom Navigation ---
        StatefulShellRoute(
          builder: (context, state, navigationShell) {
            return MainShell(navigationShell: navigationShell);
          },
          navigatorContainerBuilder: (context, navigationShell, children) {
            return AnimatedIndexedStack(
              index: navigationShell.currentIndex,
              children: children,
            );
          },
          branches: [
            // Branch 1: Dashboard
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/dashboard',
                  name: RouteNames.dashboard,
                  builder: (context, state) => const DashboardPage(),
                ),
              ],
            ),

            // Branch 2: Expenses
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/expenses',
                  name: RouteNames.expenses,
                  builder: (context, state) {
                    final authState = authBloc.state;
                    final hState = householdBloc.state;
                    final hid = (hState is HouseholdsLoaded)
                        ? (hState.activeHouseholdId ?? '')
                        : (authState is Authenticated
                            ? (authState.user.activeHouseholdId ?? authState.user.personalHouseholdId ?? '')
                            : 'demo');
                      return ExpenseListPage(
                        activeHouseholdId: hid,
                      );
                  },
                  routes: [
                    GoRoute(
                      path: 'add',
                      name: RouteNames.addExpense,
                      parentNavigatorKey: _rootNavigatorKey,
                      builder: (context, state) {
                        final authState = authBloc.state;
                        final extraMap = state.extra as Map<String, dynamic>?;
                        ReceiptData? initialReceipt;
                        if (state.extra is ReceiptData) {
                          initialReceipt = state.extra as ReceiptData;
                        } else if (extraMap != null && extraMap['receiptData'] is ReceiptData) {
                          initialReceipt = extraMap['receiptData'] as ReceiptData;
                        }

                        if (authState is Authenticated) {
                          final hState = context.read<HouseholdBloc>().state;
                          List<Map<String, String>>? members;
                          if (hState is HouseholdsLoaded) {
                            members = hState.members.map((m) => {
                              'uid': m.uid,
                              'displayName': m.displayName,
                                'photoUrl': m.photoUrl ?? '',
                            }).toList();
                          }
                          final hid = (hState is HouseholdsLoaded) ? (hState.activeHouseholdId ?? '') : (authState.user.activeHouseholdId ?? '');
                          return AddExpensePage(
                            activeHouseholdId: hid,
                            currentUserId: authState.user.uid,
                            householdMembers: members,
                            initialTitle: extraMap?['title'] as String? ?? initialReceipt?.merchantName,
                            initialAmount: (extraMap?['amount'] as num?)?.toDouble() ?? initialReceipt?.totalAmount,
                            initialDate: extraMap?['date'] as DateTime?,
                            initialReceiptData: initialReceipt,
                          );
                        }

                        // Guest mode: check max limit of 3
                        if (!GuestGuard.canGuestAddExpense()) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (context.mounted) {
                              SignUpBottomSheet.show(context);
                            }
                          });
                          return const SizedBox.shrink();
                        }
                        return AddExpensePage(
                          activeHouseholdId: 'demo',
                          currentUserId: 'guest_user',
                          householdMembers: const [
                            {
                              'uid': 'guest_user',
                              'displayName': 'Guest User',
                              'photoUrl': '',
                            }
                          ],
                          initialTitle: extraMap?['title'] as String? ?? initialReceipt?.merchantName,
                          initialAmount: (extraMap?['amount'] as num?)?.toDouble() ?? initialReceipt?.totalAmount,
                          initialDate: extraMap?['date'] as DateTime?,
                          initialReceiptData: initialReceipt,
                        );
                      },
                    ),
                    GoRoute(
                      path: 'edit/:id',
                      name: RouteNames.editExpense,
                      parentNavigatorKey: _rootNavigatorKey,
                      builder: (context, state) {
                        final authState = authBloc.state;
                        Expense? expense;
                        bool isReadOnly = false;
                        if (state.extra is Expense) {
                          expense = state.extra as Expense;
                        } else if (state.extra is Map<String, dynamic>) {
                          final map = state.extra as Map<String, dynamic>;
                          if (map['expense'] is Expense) {
                            expense = map['expense'] as Expense;
                          } else {
                            try {
                              expense = ExpenseModel.fromJson(map);
                            } catch (_) {}
                          }
                          if (map['isReadOnly'] == true) {
                            isReadOnly = true;
                          }
                        }

                        // Robust fallback by ID: If extra is not an Expense (e.g. from state restoration or history back navigation),
                        // look up the expense from Hive cache so it never crashes and preserves the expense data.
                        if (expense == null) {
                          final expenseId = state.pathParameters['id'];
                          if (expenseId != null && expenseId.isNotEmpty) {
                            try {
                              if (Hive.isBoxOpen('expenses_box')) {
                                final box = Hive.box<dynamic>('expenses_box');
                                for (final key in box.keys) {
                                  if (key.toString().startsWith('cached_expenses_')) {
                                    final rawList = box.get(key);
                                    if (rawList is List) {
                                      for (final raw in rawList) {
                                        if (raw is Map && raw['id']?.toString() == expenseId) {
                                          expense = ExpenseModel.fromJson(Map<String, dynamic>.from(raw));
                                          break;
                                        }
                                      }
                                    }
                                  }
                                  if (expense != null) break;
                                }
                              }
                            } catch (_) {}
                          }
                        }

                        if (authState is Authenticated) {
                          final hState = context.read<HouseholdBloc>().state;
                          List<Map<String, String>>? members;
                          if (hState is HouseholdsLoaded) {
                            members = hState.members.map((m) => {
                              'uid': m.uid,
                              'displayName': m.displayName,
                                'photoUrl': m.photoUrl ?? '',
                            }).toList();
                          }
                          final hid = (hState is HouseholdsLoaded) ? (hState.activeHouseholdId ?? '') : (authState.user.activeHouseholdId ?? '');
                          return AddExpensePage(
                            expense: expense,
                            activeHouseholdId: hid,
                            currentUserId: authState.user.uid,
                            householdMembers: members,
                            isReadOnly: isReadOnly,
                          );
                        }

                        // Guest mode
                        return AddExpensePage(
                          expense: expense,
                          activeHouseholdId: 'demo',
                          currentUserId: 'guest_user',
                          householdMembers: const [
                            {
                              'uid': 'guest_user',
                              'displayName': 'Guest User',
                              'photoUrl': '',
                            }
                          ],
                          isReadOnly: isReadOnly,
                        );
                      },
                    ),
                    GoRoute(
                      path: 'review-receipt',
                      name: RouteNames.receiptReview,
                      parentNavigatorKey: _rootNavigatorKey,
                      builder: (context, state) {
                        ReceiptData receiptData;
                        if (state.extra is ReceiptData) {
                          receiptData = state.extra as ReceiptData;
                        } else {
                          receiptData = ReceiptData(
                            merchantName: '',
                            totalAmount: 0.0,
                            date: DateTime.now().toIso8601String(),
                          );
                        }

                        final isManual = state.uri.queryParameters['manual'] == 'true';
                        final defaultCat = state.uri.queryParameters['category'] ?? 'Groceries';
                        final existingId = state.uri.queryParameters['existingId'];
                        final paramHid = state.uri.queryParameters['householdId'];
                        final hState = context.read<HouseholdBloc>().state;
                        final activeHid = (hState is HouseholdsLoaded) ? hState.activeHouseholdId : null;
                        final hid = (paramHid != null && paramHid.isNotEmpty) ? paramHid : activeHid;
                        return BlocProvider<ExpenseFormBloc>(
                          create: (context) => sl<ExpenseFormBloc>(),
                          child: ReviewReceiptPage(
                            receiptData: receiptData,
                            initialHouseholdId: hid,
                            isManual: isManual,
                            defaultCategory: defaultCat,
                            existingExpenseId: existingId,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),

                        // Branch 3: Chores
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/chores',
                  name: RouteNames.chores,
                  builder: (context, state) {
                    final authState = authBloc.state;
                    final hState = householdBloc.state;
                    final hid = (hState is HouseholdsLoaded)
                        ? (hState.activeHouseholdId ?? '')
                        : (authState is Authenticated
                            ? (authState.user.activeHouseholdId ?? authState.user.personalHouseholdId ?? '')
                            : 'demo');
                      return ChoreListPage(
                        key: ValueKey(hid),
                        activeHouseholdId: hid,
                      );
                  },
                  routes: [
                    GoRoute(
                      path: 'add',
                      name: RouteNames.addChore,
                      parentNavigatorKey: _rootNavigatorKey,
                      builder: (context, state) {
                        final authState = authBloc.state;
                        final hState = householdBloc.state;
                        if (authState is Authenticated) {
                          List<Map<String, String>>? members;
                          if (hState is HouseholdsLoaded) {
                            members = hState.members.map((m) => { 'uid': m.uid, 'displayName': m.displayName }).toList();
                          }
                          final hid = (hState is HouseholdsLoaded) ? (hState.activeHouseholdId ?? '') : (authState.user.activeHouseholdId ?? '');
                          return AddChorePage(
                            activeHouseholdId: hid,
                            currentUserId: authState.user.uid,
                            householdMembers: members,
                          );
                        }

                        // Guest mode: check max limit of 3
                        if (!GuestGuard.canGuestAddChore()) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (context.mounted) {
                              SignUpBottomSheet.show(context);
                            }
                          });
                          return const SizedBox.shrink();
                        }
                        return const AddChorePage(
                          activeHouseholdId: 'demo',
                          currentUserId: 'guest_user',
                          householdMembers: [
                            {
                              'uid': 'guest_user',
                              'displayName': 'Guest User',
                            }
                          ],
                        );
                      },
                    ),
                    GoRoute(
                      path: 'edit/:id',
                      name: RouteNames.editChore,
                      parentNavigatorKey: _rootNavigatorKey,
                      builder: (context, state) {
                        final authState = authBloc.state;
                        final hState = householdBloc.state;
                        Chore? chore;
                        bool isReadOnly = false;
                        if (state.extra is Chore) {
                          chore = state.extra as Chore;
                        } else if (state.extra is Map<String, dynamic>) {
                          final map = state.extra as Map<String, dynamic>;
                          if (map['chore'] is Chore) {
                            chore = map['chore'] as Chore;
                          } else {
                            try {
                              chore = ChoreModel.fromJson(map);
                            } catch (_) {}
                          }
                          if (map['isReadOnly'] == true) {
                            isReadOnly = true;
                          }
                        }
                        if (authState is Authenticated) {
                          List<Map<String, String>>? members;
                          if (hState is HouseholdsLoaded) {
                            members = hState.members.map((m) => { 'uid': m.uid, 'displayName': m.displayName }).toList();
                          }
                          final hid = (hState is HouseholdsLoaded) ? (hState.activeHouseholdId ?? '') : (authState.user.activeHouseholdId ?? '');
                          return AddChorePage(
                            chore: chore,
                            activeHouseholdId: hid,
                            currentUserId: authState.user.uid,
                            householdMembers: members,
                            isReadOnly: isReadOnly,
                          );
                        }

                        // Guest mode
                        return AddChorePage(
                          chore: chore,
                          activeHouseholdId: 'demo',
                          currentUserId: 'guest_user',
                          householdMembers: const [
                            {
                              'uid': 'guest_user',
                              'displayName': 'Guest User',
                            }
                          ],
                          isReadOnly: isReadOnly,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),

            // Branch 4: Friends
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/friends',
                  name: RouteNames.friends,
                  builder: (context, state) {
                    final authState = authBloc.state;
                    if (authState is Authenticated) {
                        return FriendsPage(currentUser: authState.user);
                      }
                      return const FriendsPage(currentUser: null);
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

































