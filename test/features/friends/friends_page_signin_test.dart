import 'dart:async';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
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
  late StreamController<AuthState> authStreamController;

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    mockFriendsBloc = MockFriendsBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    mockSettingsBloc = MockSettingsBloc();
    authStreamController = StreamController<AuthState>.broadcast();

    when(() => mockAuthBloc.state).thenReturn(const Unauthenticated());
    when(() => mockAuthBloc.stream).thenAnswer((_) => authStreamController.stream);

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

  tearDown(() {
    authStreamController.close();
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

  testWidgets('FriendsPage transitions from Unauthenticated to Authenticated without assertion error', (tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Now transition to Authenticated with a username
    final authUser = AppUser(
      uid: 'user-123',
      email: 'test@example.com',
      displayName: 'Test User',
      username: 'testuser',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    when(() => mockAuthBloc.state).thenReturn(Authenticated(authUser));
    authStreamController.add(Authenticated(authUser));

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  });
}
