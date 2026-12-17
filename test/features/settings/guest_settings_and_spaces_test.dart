import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/widgets/space_switcher_button.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/features/settings/presentation/pages/settings_page.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockSettingsBloc mockSettingsBloc;

  setUp(() {
    TourService.mockHasSmartBudget = null;
    TourService.mockCompleted = null;
    TourService.mockBudgetTourCompleted = null;
    mockAuthBloc = MockAuthBloc();
    mockSettingsBloc = MockSettingsBloc();

    when(() => mockSettingsBloc.state).thenReturn(
      const SettingsState(
        themeMode: ThemeMode.system,
        currencyCode: 'PKR',
        notificationsEnabled: true,
      ),
    );
  });

  testWidgets('SettingsPage renders Tour App button in guest mode', (tester) async {
    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: const MaterialApp(
          home: SettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify 'Tour App' and 'Tour Smart Budget' are shown in guest mode
    expect(find.text('Tour App'), findsOneWidget);
    expect(find.text('Tour Smart Budget'), findsOneWidget);
    expect(find.text('Experience the interactive walkthrough again'), findsOneWidget);

    // Verify other options remain available
    expect(find.text('Help'), findsOneWidget);
    expect(find.text('About SettleSmart'), findsOneWidget);
  });

  testWidgets('SettingsPage shows Tour App button when authenticated', (tester) async {
    final user = AppUser(
      uid: 'u1',
      email: 'test@user.com',
      displayName: 'Test User',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    when(() => mockAuthBloc.state).thenReturn(Authenticated(user));

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: const MaterialApp(
          home: SettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll to make sure it's in view
    await tester.scrollUntilVisible(find.text('Tour App'), 200);
    await tester.pumpAndSettle();

    // Verify 'Tour App' IS shown when authenticated
    expect(find.text('Tour App'), findsOneWidget);
  });

  testWidgets('SettingsPage shows Tour Smart Budget as locked when smart budget is not created', (tester) async {
    TourService.mockHasSmartBudget = false;
    final user = AppUser(
      uid: 'u1',
      email: 'test@user.com',
      displayName: 'Test User',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    when(() => mockAuthBloc.state).thenReturn(Authenticated(user));

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: const MaterialApp(
          home: SettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Tour Smart Budget'), 200);
    await tester.pumpAndSettle();

    expect(find.text('Tour Smart Budget'), findsOneWidget);
    expect(find.text('Locked'), findsOneWidget);
    expect(find.text('Set up your smart budget first to unlock'), findsOneWidget);

    // Tap locked Tour Smart Budget -> shows SnackBar
    await tester.tap(find.text('Tour Smart Budget'));
    await tester.pump();

    expect(find.text('Set up your monthly smart budget first to unlock the interactive walkthrough.'), findsOneWidget);
  });

  testWidgets('SettingsPage shows Tour Smart Budget as unlocked when smart budget is created', (tester) async {
    TourService.mockHasSmartBudget = true;
    final user = AppUser(
      uid: 'u1',
      email: 'test@user.com',
      displayName: 'Test User',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    when(() => mockAuthBloc.state).thenReturn(Authenticated(user));

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: const MaterialApp(
          home: SettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Tour Smart Budget'), 200);
    await tester.pumpAndSettle();

    expect(find.text('Tour Smart Budget'), findsOneWidget);
    expect(find.text('Locked'), findsNothing);
    expect(find.text('Experience the Smart Budget walkthrough again'), findsOneWidget);
  });

  testWidgets('SpaceSwitcherButton in guest mode triggers Create an account to continue sheet', (tester) async {
    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpaceSwitcherButton(spaceName: 'Spaces'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap on Spaces button
    await tester.tap(find.text('Spaces'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Must show SignUpBottomSheet with 'Create an account to continue'
    expect(find.byType(SignUpBottomSheet), findsOneWidget);
    expect(find.text('Create an account to continue'), findsOneWidget);
  });
}
