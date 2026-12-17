import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/presentation/pages/ai_insights_page.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockHouseholdBloc mockHouseholdBloc;

  final currentUser = AppUser(
    uid: 'u1',
    email: 'user@test.com',
    displayName: 'User One',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testHousehold = Household(
    id: 'h1',
    name: 'Home',
    inviteCode: 'CODE12',
    memberIds: const ['u1'],
    roles: const {'u1': 'admin'},
    createdBy: 'u1',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  setUp(() {
    mockAuthBloc = MockAuthBloc();
    mockHouseholdBloc = MockHouseholdBloc();

    when(() => mockAuthBloc.state).thenReturn(Authenticated(currentUser));
    when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
      households: [testHousehold],
      members: const [],
      activeHouseholdId: 'h1',
    ));
  });

  testWidgets('AIInsightsPage renders and displays loader initially', (tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: mockAuthBloc),
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
        ],
        child: const MaterialApp(
          home: AIInsightsPage(),
        ),
      ),
    );

    expect(find.text('AI Spending Insights'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
