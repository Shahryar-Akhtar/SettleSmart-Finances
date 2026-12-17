import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class MockHouseholdBloc extends MockBloc<HouseholdEvent, HouseholdState> implements HouseholdBloc {}
class MockSettingsBloc extends MockBloc<SettingsEvent, SettingsState> implements SettingsBloc {}

void main() {
  late MockHouseholdBloc mockHouseholdBloc;
  late MockSettingsBloc mockSettingsBloc;

  final personalHousehold = Household(
    id: 'h_personal',
    name: 'Personal',
    inviteCode: 'P1',
    currency: 'PKR',
    memberIds: const ['u1'],
    roles: const {'u1': 'admin'},
    createdBy: 'u1',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testingHousehold = Household(
    id: 'h_testing',
    name: 'Testing',
    inviteCode: 'T1',
    currency: 'USD',
    memberIds: const ['u1'],
    roles: const {'u1': 'admin'},
    createdBy: 'u1',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  setUp(() {
    mockHouseholdBloc = MockHouseholdBloc();
    mockSettingsBloc = MockSettingsBloc();

    when(() => mockSettingsBloc.state).thenReturn(const SettingsState(
      currencyCode: 'PKR',
      themeMode: ThemeMode.system,
      notificationsEnabled: true,
    ));
  });

  testWidgets('CurrencyExtension uses active household currency for currencyFormatter and personal currency for personalCurrencyFormatter', (tester) async {
    // When active household is Testing (USD)
    when(() => mockHouseholdBloc.state).thenReturn(HouseholdsLoaded(
      households: [personalHousehold, testingHousehold],
      members: const [],
      activeHouseholdId: 'h_testing',
    ));

    late String activeCode;
    late String personalCode;
    late String formattedActive;
    late String formattedPersonal;
    late String compactPersonal;

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<HouseholdBloc>.value(value: mockHouseholdBloc),
          BlocProvider<SettingsBloc>.value(value: mockSettingsBloc),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              activeCode = context.activeCurrencyCode;
              personalCode = context.personalCurrencyCode;
              formattedActive = context.currencyFormatter.format(100);
              formattedPersonal = context.personalCurrencyFormatter.format(100);
              compactPersonal = context.personalCompactCurrencyFormatter.format(50000);

              return Text('$formattedActive | $formattedPersonal');
            },
          ),
        ),
      ),
    );

    // Active space is Testing (USD), so active currency is USD ($100)
    expect(activeCode, 'USD');
    expect(formattedActive, contains('\$'));

    // Personal / base currency is PKR (Rs100 / Rs50K)
    expect(personalCode, 'PKR');
    expect(formattedPersonal, contains('Rs'));
    expect(compactPersonal, contains('Rs'));
  });
}
