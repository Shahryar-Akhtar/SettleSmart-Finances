import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/features/friends/presentation/pages/friend_details_page.dart';

void main() {
  group('FriendDetailsPage Initialization Tests', () {
    test('accepts initialBalance and initialCurrencyBreakdown from FriendsPage', () {
      const page = FriendDetailsPage(
        friendId: 'friend-123',
        friendName: 'Sherry',
        currentUserId: 'me-456',
        initialBalance: 0.0,
        initialCurrencyBreakdown: {'PKR': 0.0},
      );

      expect(page.initialBalance, 0.0);
      expect(page.initialCurrencyBreakdown?['PKR'], 0.0);
    });

    test('initializes with non-zero debt accurately without discrepancy', () {
      const page = FriendDetailsPage(
        friendId: 'friend-789',
        friendName: 'Shahryar Akhtar',
        currentUserId: 'me-456',
        initialBalance: -500.0,
        initialCurrencyBreakdown: {'PKR': -500.0},
      );

      expect(page.initialBalance, -500.0);
      expect(page.initialCurrencyBreakdown?['PKR'], -500.0);
    });
  });
}
