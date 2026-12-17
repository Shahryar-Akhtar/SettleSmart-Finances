import 'dart:io';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/router/main_shell.dart';
import 'package:homehq/core/widgets/animated_indexed_stack.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAuthBloc mockAuthBloc;
  late MockHouseholdBloc mockHouseholdBloc;

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp();
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>('settings_box');
  });

  setUp(() async {
    TourService.mockCompleted = false;
    final box = Hive.box<dynamic>('settings_box');
    await box.put('has_selected_currency', true);
    mockAuthBloc = MockAuthBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());
    when(() => mockAuthBloc.stream).thenAnswer((_) => Stream.value(const Unauthenticated()));
    when(() => mockHouseholdBloc.state).thenReturn(HouseholdInitial());
    when(() => mockHouseholdBloc.stream).thenAnswer((_) => Stream.value(HouseholdInitial()));
  });

  testWidgets('Settings tour tab switch works smoothly and preserves tab responsiveness', (tester) async {
    final rootNavKey = GlobalKey<NavigatorState>();

    final router = GoRouter(
      navigatorKey: rootNavKey,
      initialLocation: '/dashboard',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (context, state) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/dashboard');
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  TourService.reset();
                });
              },
              child: const Text('Tour App From Settings'),
            ),
          ),
        ),
        StatefulShellRoute(
          builder: (context, state, navigationShell) {
            return MultiBlocProvider(
              providers: [
                BlocProvider<AuthBloc>.value(value: mockAuthBloc),
                BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
              ],
              child: MainShell(navigationShell: navigationShell),
            );
          },
          navigatorContainerBuilder: (context, navigationShell, children) {
            return AnimatedIndexedStack(
              index: navigationShell.currentIndex,
              children: children,
            );
          },
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => context.push('/settings'),
                      child: const Text('Go To Settings'),
                    ),
                  ),
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/expenses',
                builder: (context, state) => const Scaffold(
                  body: Center(child: Text('Expenses Page Body')),
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/chores',
                builder: (context, state) => const Scaffold(
                  body: Center(child: Text('Chores Page Body')),
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/friends',
                builder: (context, state) => const Scaffold(
                  body: Center(child: Text('Friends Page Body')),
                ),
              ),
            ]),
          ],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Go To Settings'), findsOneWidget);

    // Step 1: User navigates to Settings
    await tester.tap(find.text('Go To Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tour App From Settings'), findsOneWidget);

    // Step 2: User taps 'Tour App From Settings'
    await tester.tap(find.text('Tour App From Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    debugPrint('Current router location: ${router.routeInformationProvider.value.uri}');
    debugPrint('TourTriggerNotifier: ${TourService.tourTriggerNotifier.value}');

    // Tour is showing Chapter 1 (Welcome)
    expect(find.text('Shared Expenses, Zero Stress'), findsOneWidget);

    // Step 3: Advance through chapters to Chapter 4 (Expenses) and Chapter 5 (Chores)
    for (int i = 0; i < 7; i++) {
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
    }

    // Now at Chapter 8 (Let's Go!)
    expect(find.text("Let's Go!"), findsOneWidget);
    await tester.tap(find.text("Let's Go!"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // Tour is now finished!
    expect(TourService.isCompleted, isTrue);

    // Step 4: Verify navigation bar tabs work and are NOT frozen!
    // Tap on Chores navigation destination in the NavigationBar
    await tester.tap(find.text('Chores'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Chores Page Body'), findsOneWidget);

    // Tap on Expenses navigation destination
    await tester.tap(find.text('Expenses'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Expenses Page Body'), findsOneWidget);
  });
}
