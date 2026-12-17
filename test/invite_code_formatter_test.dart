import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/household/presentation/pages/join_household_page.dart';

void main() {
  group('InviteCodeInputFormatter tests', () {
    final formatter = InviteCodeInputFormatter();

    TextEditingValue format(String text, [String old = '']) {
      return formatter.formatEditUpdate(
        TextEditingValue(text: old),
        TextEditingValue(text: text),
      );
    }

    test('Passes through 6 digits directly', () {
      final res = format('687800');
      expect(res.text, '687800');
    });

    test('Strips leading HQ when pasted with uppercase', () {
      final res = format('HQ687800');
      expect(res.text, '687800');
    });

    test('Strips leading hq when pasted with lowercase', () {
      final res = format('hq687800');
      expect(res.text, '687800');
    });

    test('Extracts 6-character code from full share message', () {
      const message =
          'Join my space "Testing" on SettleSmart!\n\nLink: https://play.google.com/store/apps/details?id=com.settlesmart.app\n\nUse Space Invite Code: HQ-687800';
      final res = format(message);
      expect(res.text, '687800');
    });

    test('Handles HQ with hyphens or spaces', () {
      expect(format('HQ-687800').text, '687800');
      expect(format('HQ 687800').text, '687800');
      expect(format('HQ:687800').text, '687800');
    });

    test('Caps input at 6 characters', () {
      final res = format('123456789');
      expect(res.text, '123456');
    });

    test('Clears standalone HQ, HQ-, or hyphen if user types it', () {
      expect(format('HQ').text, '');
      expect(format('HQ-').text, '');
      expect(format('-').text, '');
      expect(format('H').text, '');
    });

    test('Filters out non-alphanumeric characters', () {
      final res = format('12#3@4\$5%6');
      expect(res.text, '123456');
    });
  });
}
