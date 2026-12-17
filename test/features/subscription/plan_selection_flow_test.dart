import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/router/app_router.dart';
import 'package:homehq/core/router/route_names.dart';
import 'package:homehq/core/services/plan_selection_gate_service.dart';
import 'package:homehq/core/theme/app_theme.dart';
import 'package:homehq/core/widgets/settlesmart_paywall_sheet.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/subscription/presentation/pages/plan_selection_page.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthBloc mockAuthBloc;
  late StreamController<AuthState> authStreamController;

  final newUser = AppUser(
    uid: 'new-user-plan-gate',
    email: 'newuser@settlesmart.app',
    displayName: 'New User',
    createdAt: DateTime.utc(2026, 11, 12, 12, 0),
    updatedAt: DateTime.utc(2026, 11, 12, 12, 0),
  );

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('plan_flow_tests');
    Hive.init(tempDir.path);
    if (!Hive.isBoxOpen('settings_box')) {
      await Hive.openBox<dynamic>('settings_box');
    }
  });

  setUp(() async {
    await Hive.box<dynamic>('settings_box').clear();
    mockAuthBloc = MockAuthBloc();
    authStreamController = StreamController<AuthState>.broadcast();
    when(() => mockAuthBloc.state).thenReturn(Authenticated(newUser));
    when(() => mockAuthBloc.stream).thenAnswer((_) => authStreamController.stream);
  });

  tearDown(() async {
    await authStreamController.close();
  });

  group('Mandatory SettleSmartPro Plan Selection', () {
    testWidgets(
      'mandatory full-screen paywall hides close button, blocks back pop, shows Monthly & Yearly plans, and activates selected plan',
      (tester) async {
        String? completedPlan;
        var signOutPressed = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: SettleSmartPaywallSheet(
                isMandatory: true,
                isFullScreen: true,
                onPlanActivated: (planId) async {
                  completedPlan = planId;
                },
                onSignOut: () => signOutPressed = true,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const Key('paywall_close_button')), findsNothing);
        expect(find.byKey(const Key('paywall_mandatory_banner')), findsOneWidget);
        expect(find.text('Unlock SettleSmart Pro'), findsOneWidget);
        expect(find.text('Yearly'), findsOneWidget);
        expect(find.text('Monthly'), findsOneWidget);
        expect(find.text('Start 7-Day Free Trial'), findsOneWidget);

        final popScope = tester.widget<PopScope>(find.byType(PopScope).first);
        expect(popScope.canPop, isFalse);

        // Select Monthly plan and start 7-day trial.
        final monthlyCard = find.byKey(const Key('paywall_plan_monthly'));
        await tester.ensureVisible(monthlyCard);
        await tester.tap(monthlyCard);
        await tester.pump(const Duration(milliseconds: 100));

        final ctaButton = find.byKey(const Key('paywall_cta_button'));
        await tester.ensureVisible(ctaButton);
        await tester.tap(ctaButton);
        await tester.pump(const Duration(milliseconds: 200));

        expect(completedPlan, 'monthly');

        // Verify optional sign-out escape hatch invokes callback.
        final signOutFinder = find.byKey(const Key('paywall_sign_out_button'));
        await tester.ensureVisible(signOutFinder);
        await tester.tap(signOutFinder);
        await tester.pump();
        expect(signOutPressed, isTrue);
      },
    );

    testWidgets(
      'AppRouter redirects newly signed-up user to /plan-selection, preserves gate across app restart, and unlocks /dashboard once plan selected',
      (tester) async {
        await tester.runAsync(
          () => PlanSelectionGateService.markPending(
            newUser.uid,
            email: newUser.email,
          ),
        );

        GoRouter buildTestRouter() => GoRouter(
              initialLocation: '/dashboard',
              refreshListenable: AppRouter.createRefreshListenable(mockAuthBloc),
              redirect: (_, state) =>
                  AppRouter.resolveRedirect(mockAuthBloc, state.matchedLocation),
              routes: [
                GoRoute(
                  path: '/dashboard',
                  builder: (_, __) => const Scaffold(
                    body: Center(child: Text('Dashboard Unlocked')),
                  ),
                ),
                GoRoute(
                  path: RouteNames.planSelectionPath,
                  name: RouteNames.planSelection,
                  builder: (_, __) => const PlanSelectionPage(),
                ),
              ],
            );

        // 1. First session after signup -> redirected straight to PlanSelectionPage.
        final firstSessionRouter = buildTestRouter();

        await tester.pumpWidget(
          BlocProvider<AuthBloc>.value(
            value: mockAuthBloc,
            child: MaterialApp.router(
              theme: AppTheme.darkTheme,
              routerConfig: firstSessionRouter,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(PlanSelectionPage), findsOneWidget);
        expect(find.text('Dashboard Unlocked'), findsNothing);
        expect(find.byKey(const Key('paywall_close_button')), findsNothing);

        // 2. Simulate closing and reopening the app completely (fresh router & widget tree).
        await tester.pumpWidget(const SizedBox.shrink());
        firstSessionRouter.dispose();

        final reopenedRouter = buildTestRouter();
        addTearDown(reopenedRouter.dispose);

        await tester.pumpWidget(
          BlocProvider<AuthBloc>.value(
            value: mockAuthBloc,
            child: MaterialApp.router(
              theme: AppTheme.darkTheme,
              routerConfig: reopenedRouter,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Still blocked on mandatory plan selection window after restart!
        expect(find.byType(PlanSelectionPage), findsOneWidget);
        expect(find.text('Dashboard Unlocked'), findsNothing);

        // 3. User selects a plan (default Yearly) and taps Start 7-Day Free Trial -> continues into Dashboard.
        final ctaButton = find.byKey(const Key('paywall_cta_button'));
        await tester.ensureVisible(ctaButton);
        await tester.tap(ctaButton);
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          if (PlanSelectionGateService.isCompletedForUser(newUser.uid) &&
              !PlanSelectionGateService.hasPendingEmail(newUser.email) &&
              find.text('Dashboard Unlocked').evaluate().isNotEmpty) {
            break;
          }
        }
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(PlanSelectionGateService.isPendingForUser(newUser.uid), isFalse);
        expect(PlanSelectionGateService.isCompletedForUser(newUser.uid), isTrue);
        expect(PlanSelectionGateService.hasPendingEmail(newUser.email), isFalse);
        expect(PlanSelectionGateService.selectedPlanForUser(newUser.uid), 'yearly');
        expect(
          AppRouter.resolveRedirect(mockAuthBloc, '/dashboard'),
          isNull,
        );
        expect(
          AppRouter.resolveRedirect(mockAuthBloc, RouteNames.planSelectionPath),
          '/dashboard',
        );
        expect(reopenedRouter.routeInformationProvider.value.uri.path, '/dashboard');
        expect(find.text('Dashboard Unlocked'), findsOneWidget);
        expect(find.byType(PlanSelectionPage), findsNothing);
      },
    );
  });
}
