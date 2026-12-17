import 'package:homehq/core/constants/category_constants.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

/// Resolves the underlying expense category for a settlement transaction.
/// Settlements represent balance settlements between two users. They must not
/// appear as a standalone "Settlement" category; instead, the settlement
/// amount should be attributed to the category where the debt was incurred (e.g. Groceries).
class SettlementCategoryResolver {
  const SettlementCategoryResolver._();

  /// Resolves the effective category for a settlement expense given candidate expenses.
  static String resolveCategory({
    required Map<String, dynamic> paidBy,
    required Map<String, dynamic> splits,
    required String householdId,
    required List<ExpenseModel> candidateExpenses,
  }) {
    // Payer of the settlement is debtor; receiver is creditor
    final debtorId = paidBy.keys.firstOrNull;
    final creditorId = splits.keys.firstOrNull;

    final settlementAmount = paidBy.values.firstOrNull is num
        ? (paidBy.values.firstOrNull as num).toDouble()
        : null;

    // Filter candidate non-settlement expenses in the same space/household
    final matchingExpenses = candidateExpenses.where((e) {
      final isSettlement = e.category.trim().toLowerCase() == 'settlement' ||
          e.title.trim().toLowerCase() == 'payment';
      if (isSettlement) return false;
      if (householdId.isNotEmpty && e.householdId.isNotEmpty && e.householdId != householdId) {
        return false;
      }

      final bool creditorPaid = creditorId == null || e.paidBy.containsKey(creditorId);
      final bool debtorSplit = debtorId == null || e.splits.containsKey(debtorId);
      return creditorPaid && debtorSplit;
    }).toList();

    if (matchingExpenses.isNotEmpty) {
      // 1. Prioritize exact debt amount match (e.g., debtor's split matches settlement amount)
      if (settlementAmount != null && debtorId != null) {
        for (final exp in matchingExpenses) {
          final splitVal = (exp.splits[debtorId] as num?)?.toDouble();
          if (splitVal != null && (splitVal - settlementAmount).abs() < 0.05) {
            return ExpenseCategoryExtension.normalize(exp.category);
          }
        }
      }

      // 2. Fallback to the most recent candidate expense
      matchingExpenses.sort((a, b) => b.date.compareTo(a.date));
      return ExpenseCategoryExtension.normalize(matchingExpenses.first.category);
    }

    // 3. Fallback: space's most frequent non-settlement category
    final nonSettlementsInSpace = candidateExpenses.where((e) {
      final isSettlement = e.category.trim().toLowerCase() == 'settlement' ||
          e.title.trim().toLowerCase() == 'payment';
      return !isSettlement &&
          (householdId.isEmpty || e.householdId.isEmpty || e.householdId == householdId);
    }).toList();

    if (nonSettlementsInSpace.isNotEmpty) {
      final freq = <String, int>{};
      for (final e in nonSettlementsInSpace) {
        final cat = ExpenseCategoryExtension.normalize(e.category);
        freq[cat] = (freq[cat] ?? 0) + 1;
      }
      final sortedEntries = freq.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return sortedEntries.first.key;
    }

    // 4. Default fallback
    return 'Other';
  }
}
