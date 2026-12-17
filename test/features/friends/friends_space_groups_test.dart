import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/chat_service.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/friends/domain/entities/friend.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_bloc.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_event.dart';
import 'package:homehq/features/friends/presentation/bloc/friends_state.dart';
import 'package:homehq/features/friends/presentation/pages/friends_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockFriendsBloc extends MockBloc<FriendsEvent, FriendsState> implements FriendsBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}
class MockChatService extends Mock implements ChatService {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockFriendsBloc mockFriendsBloc;
  late MockHouseholdBloc mockHouseholdBloc;
  late MockSettingsBloc mockSettingsBloc;
  late MockChatService mockChatService;

  final currentUser = AppUser(
    uid: 'user-me',
    email: 'me@example.com',
    displayName: 'My Name',
    username: 'my_tag',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final activeHousehold = Household(
    id: 'hh-1',
    name: 'Penthouse Loft',
    inviteCode: 'PENT12',
    memberIds: const ['user-me', 'user-2'],
    roles: const {'user-me': 'admin', 'user-2': 'member'},
    createdBy: 'user-me',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final personalHousehold = Household(
    id: 'hh-personal',
    name: 'Personal',
    inviteCode: 'PERS99',
    memberIds: const ['user-me'],
    roles: const {'user-me': 'admin'},
    createdBy: 'user-me',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final member1 = const HouseholdMember(
    uid: 'user-me',
    displayName: 'My Name',
    email: 'me@example.com',
    role: 'admin',
  );
  final member2 = const HouseholdMember(
    uid: 'user-2',
    displayName: 'Alex',
    email: 'alex@example.com',
    role: 'member',
  );

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    mockFriendsBloc = MockFriendsBloc();
    mockHouseholdBloc = MockHouseholdBloc();
    mockSettingsBloc = MockSettingsBloc();
    mockChatService = MockChatService();

    when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
    when(() => mockAuthBloc.stream).thenAnswer((_) => Stream.value(Authenticated(currentUser)));

    when(() => mockFriendsBloc.state).thenReturn(const FriendsLoaded([]));
    when(() => mockFriendsBloc.stream).thenAnswer((_) => Stream.value(const FriendsLoaded([])));

    when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
      households: [activeHousehold, personalHousehold],
      members: [member1, member2],
      activeHouseholdId: activeHousehold.id,
    ));
    when(() => mockHouseholdBloc.stream).thenAnswer((_) => Stream.value(HouseholdsLoaded(
      households: [activeHousehold, personalHousehold],
      members: [member1, member2],
      activeHouseholdId: activeHousehold.id,
    )));

    when(() => mockSettingsBloc.state).thenReturn(const SettingsState(
      currencyCode: 'USD',
      themeMode: ThemeMode.dark,
      notificationsEnabled: true,
    ));
    when(() => mockSettingsBloc.stream).thenAnswer((_) => Stream.value(const SettingsState(
      currencyCode: 'USD',
      themeMode: ThemeMode.dark,
      notificationsEnabled: true,
    )));

    when(() => mockChatService.onlineUsers).thenReturn(ValueNotifier<Set<String>>({}));

    if (!sl.isRegistered<ChatService>()) {
      sl.registerSingleton<ChatService>(mockChatService);
    }
  });

  tearDown(() {
    if (sl.isRegistered<ChatService>()) {
      sl.unregister<ChatService>();
    }
  });

  Widget buildTestWidget() {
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

  group('FriendsPage Space Groups & Friends Segmented Toggle', () {
    testWidgets('displays segmented pill switch with Friends and Space Groups options', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pump();

      // Verify segmented switch pills
      expect(find.text('Friends'), findsWidgets);
      expect(find.text('Space Groups'), findsOneWidget);
    });

    testWidgets('tapping Space Groups switches to Space Groups view with households', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pump();

      // Tap 'Space Groups' pill option
      final spaceGroupsPill = find.text('Space Groups');
      await tester.tap(spaceGroupsPill);
      await tester.pumpAndSettle();

      // Verify Space Groups content
      expect(find.text('Penthouse Loft'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Only You'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);

      // Verify switch space buttons are removed as requested
      expect(find.text('Switch Space'), findsNothing);
      expect(find.byIcon(Icons.swap_horiz_rounded), findsNothing);
    });

    testWidgets('tapping back to Friends returns to Friends view', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pump();

      // Switch to Space Groups
      await tester.tap(find.text('Space Groups'));
      await tester.pumpAndSettle();
      expect(find.text('Penthouse Loft'), findsOneWidget);

      // Switch back to Friends (index 1 is the pill switch, index 0 is appbar title)
      await tester.tap(find.text('Friends').last);
      await tester.pumpAndSettle();

      // Verify returned to Friends tab
      expect(find.byIcon(Icons.qr_code), findsOneWidget);
      expect(find.byIcon(Icons.qr_code_scanner), findsOneWidget);
    });
  });
}
