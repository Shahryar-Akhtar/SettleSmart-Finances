import '../entities/expense.dart';

/// Compares two expenses in descending chronological order:
/// 1. Newest calendar date first.
/// 2. If both expenses occurred on the same date and belong to the same receipt/merchant:
///    - Line items are ordered sequentially (Item 1, Item 2, Item 3...) from top to bottom.
///    - Tax, Surcharge, Tip, or Service fee items are positioned at the bottom of the receipt group.
/// 3. If from different merchants or independent on the same date:
///    - Compares full timestamp / createdAt descending (latest created first).
/// 4. Tie-breaker by ID for deterministic sorting.
int expenseSortComparator(Expense a, Expense b) {
  // 1. Primary: Compare calendar date (Year, Month, Day) descending
  final aDay = DateTime(a.date.year, a.date.month, a.date.day);
  final bDay = DateTime(b.date.year, b.date.month, b.date.day);
  final dayCmp = bDay.compareTo(aDay);
  if (dayCmp != 0) return dayCmp;

  // 2. Check if both expenses belong to the same merchant / receipt group
  final aMerchant = _extractMerchant(a);
  final bMerchant = _extractMerchant(b);

  if (aMerchant.isNotEmpty && aMerchant == bMerchant) {
    // Within the same receipt group:
    // A) Tax / Surcharge lines should always be placed at the bottom of the group
    final aIsTax = _isTaxOrSurcharge(a);
    final bIsTax = _isTaxOrSurcharge(b);
    if (aIsTax && !bIsTax) return 1; // 'a' is tax -> goes after 'b' (towards the bottom)
    if (!aIsTax && bIsTax) return -1; // 'b' is tax -> 'a' goes before 'b' (towards the top)

    // B) Sequence comparison: Item 1 < Item 2 < Item 3 (ascending item sequence from top to bottom)
    final seqCmp = _compareItemSequence(a, b);
    if (seqCmp != 0) return seqCmp;
  }

  // 3. Compare full date (including any hours, minutes, seconds, milliseconds) descending
  final dateCmp = b.date.compareTo(a.date);
  if (dateCmp != 0) return dateCmp;

  // 4. Compare createdAt descending
  final createdCmp = b.createdAt.compareTo(a.createdAt);
  if (createdCmp != 0) return createdCmp;

  // 5. Deterministic tie-breaker
  return b.id.compareTo(a.id);
}

/// Extract merchant name from title e.g. "item 1 (walmart)" -> "walmart"
/// or from notes e.g. "From walmart • Qty: 1"
String _extractMerchant(Expense e) {
  final match = RegExp(r'\(([^)]+)\)$').firstMatch(e.title.trim());
  if (match != null) {
    return match.group(1)!.trim().toLowerCase();
  }
  if (e.notes != null) {
    final notesMatch = RegExp(r'From\s+([^•\n]+)', caseSensitive: false).firstMatch(e.notes!);
    if (notesMatch != null) {
      return notesMatch.group(1)!.trim().toLowerCase();
    }
  }
  return '';
}

/// Checks if expense represents a tax or surcharge line item
bool _isTaxOrSurcharge(Expense e) {
  if (e.category.trim().toLowerCase() == 'tax') return true;
  final lower = e.title.toLowerCase();
  return lower.startsWith('tax') ||
      lower.contains('tax /') ||
      lower.contains('tax/') ||
      lower.contains('surcharge') ||
      lower.contains('service fee') ||
      lower.contains('tip');
}

/// Compares item order sequence (Item 1 comes before Item 2, etc.)
int _compareItemSequence(Expense a, Expense b) {
  // 1. Try extracting "Item #X" from notes
  final indexA = _extractItemIndex(a.notes);
  final indexB = _extractItemIndex(b.notes);
  if (indexA != null && indexB != null && indexA != indexB) {
    return indexA.compareTo(indexB);
  }

  // 2. Try extracting item number from title, e.g. "item1 (walmart)" vs "Item 2 (walmart)"
  final cleanA = a.title.replaceAll(RegExp(r'\s*\([^)]*\)$'), '').trim();
  final cleanB = b.title.replaceAll(RegExp(r'\s*\([^)]*\)$'), '').trim();

  final numA = RegExp(r'\d+').firstMatch(cleanA)?.group(0);
  final numB = RegExp(r'\d+').firstMatch(cleanB)?.group(0);

  if (numA != null && numB != null) {
    final intA = int.tryParse(numA);
    final intB = int.tryParse(numB);
    if (intA != null && intB != null && intA != intB) {
      return intA.compareTo(intB);
    }
  }

  // 3. Fallback to alphabetical ascending item name comparison
  final nameCmp = cleanA.toLowerCase().compareTo(cleanB.toLowerCase());
  if (nameCmp != 0) return nameCmp;

  return 0;
}

/// Extract "Item #X" index from notes if available
int? _extractItemIndex(String? notes) {
  if (notes == null) return null;
  final match = RegExp(r'Item\s*#?(\d+)', caseSensitive: false).firstMatch(notes);
  if (match != null) {
    return int.tryParse(match.group(1)!);
  }
  return null;
}
