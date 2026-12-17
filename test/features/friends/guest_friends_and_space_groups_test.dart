import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_event.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart';
import 'package:homehq/features/friends/presentation/pages/friends_page.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockFriendsBloc extends MockBloc<FriendsEvent, FriendsState> implements FriendsBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockFriendsBloc mockFriendsBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockSettingsBloc mockSettingsBloc;

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    mockFriendsBloc = MockFriendsBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    mockSettingsBloc = MockSettingsBloc();

    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());
    when(() => mockAuthBloc.stream).thenAnswer((_) => Stream.value(const Unauthenticated()));

    when(() => mockFriendsBloc.state).thenReturn(FriendsInitial());
    when(() => mockFriendsBloc.stream).thenAnswer((_) => Stream.value(FriendsInitial()));

    when(() => mockHouseholdBloc.state).thenReturn(HouseholdInitial());
    when(() => mockHouseholdBloc.stream).thenAnswer((_) => Stream.value(HouseholdInitial()));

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
  });

  Widget buildTestableWidget() {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        BlocProvider<FriendsBloc>.value(value: mockFriendsBloc),
        BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
      ],
      child: const MaterialApp(
        home: FriendsPage(),
      ),
    );
  }

  testWidgets('FriendsPage in guest mode renders standard Friends UI matching signed-in UX', (tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Both tabs should be present
    expect(find.text('Friends'), findsNWidgets(2)); // AppBar title & Pill option
    expect(find.text('Space Groups'), findsOneWidget);

    // Verify Standard Friends UI is shown (matching signed-in empty state)
    expect(find.text('My Friends'), findsOneWidget);
    expect(find.text('No friends added yet'), findsOneWidget);
    expect(find.text('Tap + to send a friend request'), findsOneWidget);

    // Tapping FAB opens SignUpBottomSheet
    final fab = find.byType(FloatingActionButton);
    expect(fab, findsOneWidget);
    await tester.tap(fab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SignUpBottomSheet), findsOneWidget);
    expect(find.text('Create an account to continue'), findsOneWidget);
  });

  testWidgets('FriendsPage FAB in guest mode triggers SignUpBottomSheet', (tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Find Floating Action Button
    final fab = find.byType(FloatingActionButton);
    expect(fab, findsOneWidget);

    // Tapping FAB should trigger SignUpBottomSheet
    await tester.tap(fab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SignUpBottomSheet), findsOneWidget);
    expect(find.text('Create an account to continue'), findsOneWidget);
  });

  testWidgets('FriendsPage Space Groups tab in guest mode shows Demo space and triggers SignUpBottomSheet on tap', (tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Tap on Space Groups pill
    await tester.tap(find.text('Space Groups'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Should display 'Your Space Groups' and 'Demo' space
    expect(find.text('Your Space Groups'), findsOneWidget);
    expect(find.text('Demo'), findsOneWidget);
    expect(find.text('No messages yet • Say hello!'), findsOneWidget);

    // Tap on the Demo space card
    await tester.tap(find.text('Demo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Should show SignUpBottomSheet
    expect(find.byType(SignUpBottomSheet), findsOneWidget);
    expect(find.text('Create an account to continue'), findsOneWidget);
  });
}
