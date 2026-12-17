import 'dart:io';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/presentation/widgets/budget_hero_card.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/features/settings/presentation/pages/settings_page.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthBloc mockAuthBloc;
  late MockSettingsBloc mockSettingsBloc;

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp();
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>('settings_box');
  });

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    mockSettingsBloc = MockSettingsBloc();

    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());
    when(() => mockAuthBloc.stream).thenAnswer((_) => Stream.value(const Unauthenticated()));

    when(() => mockSettingsBloc.state).thenReturn(
      const SettingsState(
        themeMode: ThemeMode.system,
        currencyCode: 'USD',
        notificationsEnabled: true,
      ),
    );
    when(() => mockSettingsBloc.stream).thenAnswer(
      (_) => Stream.value(
        const SettingsState(
          themeMode: ThemeMode.system,
          currencyCode: 'USD',
          notificationsEnabled: true,
        ),
      ),
    );

    TourService.mockGuestBudgetTourTried = null;
    TourService.mockBudgetTourCompleted = null;
  });

  tearDown(() {
    TourService.mockGuestBudgetTourTried = null;
    TourService.mockBudgetTourCompleted = null;
  });

  testWidgets('BudgetHeroCard in guest mode: first try marks tried and triggers budget tour', (tester) async {
    TourService.mockGuestBudgetTourTried = false;
    TourService.budgetTourTriggerNotifier.value = false;

    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const Scaffold(
            body: BudgetHeroCard(
              budgetData: BudgetData(
                monthlyBudget: 0,
                spentThisMonth: 0,
                spentLastMonth: 0,
                rollover: 0,
                unallocatedRollover: 0,
                effectiveBudget: 0,
                remaining: 0,
                safeToSpendPerDay: 0,
                daysLeftInMonth: 30,
                spentByCategoryThisMonth: {},
                fixedBillsTotal: 0,
                disposableBudget: 0,
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/budget',
          builder: (context, state) => const Scaffold(body: Text('BudgetHub')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        ],
        child: MaterialApp.router(
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Set Your Monthly Budget'), findsOneWidget);
    expect(find.text('View Smart Budget Tour'), findsNothing);

    // Tap setup card on first try
    await tester.tap(find.text('Set Your Monthly Budget'));
    await tester.pumpAndSettle();

    expect(TourService.mockGuestBudgetTourTried, isTrue);
    expect(TourService.budgetTourTriggerNotifier.value, isTrue);
    expect(find.text('BudgetHub'), findsOneWidget);
  });

  testWidgets('BudgetHeroCard in guest mode: after first try shows SignUpBottomSheet and direct tour pill', (tester) async {
    TourService.mockGuestBudgetTourTried = true;

    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const Scaffold(
            body: BudgetHeroCard(
              budgetData: BudgetData(
                monthlyBudget: 0,
                spentThisMonth: 0,
                spentLastMonth: 0,
                rollover: 0,
                unallocatedRollover: 0,
                effectiveBudget: 0,
                remaining: 0,
                safeToSpendPerDay: 0,
                daysLeftInMonth: 30,
                spentByCategoryThisMonth: {},
                fixedBillsTotal: 0,
                disposableBudget: 0,
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/budget',
          builder: (context, state) => const Scaffold(body: Text('BudgetHub')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        ],
        child: MaterialApp.router(
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Set Your Monthly Budget'), findsOneWidget);
    expect(find.text('View Smart Budget Tour'), findsOneWidget);

    // Tapping the card body opens SignUpBottomSheet with the tour option
    await tester.tap(find.text('Set Your Monthly Budget'));
    await tester.pumpAndSettle();

    expect(find.byType(SignUpBottomSheet), findsOneWidget);
    expect(find.text('View Smart Budget Tour Again'), findsOneWidget);
  });

  testWidgets('SettingsPage in guest mode renders both Tour App and Tour Smart Budget unlocked', (tester) async {
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsPage(),
        ),
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const Scaffold(body: Text('Dashboard')),
        ),
        GoRoute(
          path: '/budget',
          builder: (context, state) => const Scaffold(body: Text('BudgetHub')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: MaterialApp.router(
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Tour App'), 200);
    await tester.pumpAndSettle();

    expect(find.text('Tour App', skipOffstage: false), findsOneWidget);
    expect(find.text('Tour Smart Budget', skipOffstage: false), findsOneWidget);
    // Should NOT show Locked badge for guests
    expect(find.text('Locked', skipOffstage: false), findsNothing);
  });
}
