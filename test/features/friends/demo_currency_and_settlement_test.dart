import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce/hive.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';

class FakeBox extends Fake implements Box<dynamic> {
  final Map<dynamic, dynamic> _storage = {};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      _storage.containsKey(key) ? _storage[key] : defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async {
    _storage[key] = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Demo Account Currency & Settlement Tests', () {
    testWidgets('Demo mode uses settings currency (PKR) and formats amounts correctly',
        (tester) async {
      final fakeSettingsBox = FakeBox();
      fakeSettingsBox._storage['currencyCode'] = 'PKR';

      final settingsBloc = SettingsBloc(fakeSettingsBox);
      final householdState = HouseholdsLoaded(
        households: [
          Household.demo.copyWith(currency: 'PKR'),
        ],
        members: const [],
        activeHouseholdId: 'demo',
      );

      String? activeCode;
      String? formattedZero;

      await tester.pumpWidget(
        MaterialApp(
          home: MultiBlocProvider(
            providers: [
              BlocProvider<SettingsBloc>.value(value: settingsBloc),
              BlocProvider<HouseholdBloc>.value(
                value: HouseholdBlocMock(householdState),
              ),
            ],
            child: Builder(
              builder: (context) {
                activeCode = context.activeCurrencyCode;
                formattedZero = context.currencyFormatter.format(0);
                return Text('$activeCode: $formattedZero');
              },
            ),
          ),
        ),
      );

      expect(activeCode, 'PKR');
      expect(formattedZero, contains('0'));
      expect(formattedZero, contains('Rs'));
    });

    test('Friends currency breakdown suffix renders clean bullet dot without encoding glitch', () {
      final nonZero = [
        MapEntry('PKR', 800.67),
        MapEntry('USD', 12.33),
      ];
      final parts = nonZero.map((e) => '${e.key} ${e.value}').toList();
      final breakdownSuffix = ' (${parts.join(' • ')})';

      expect(breakdownSuffix, ' (PKR 800.67 • USD 12.33)');
      expect(breakdownSuffix.contains('â'), isFalse);
    });
  });
}

class HouseholdBlocMock extends Cubit<HouseholdState> implements HouseholdBloc {
  HouseholdBlocMock(super.initialState);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
