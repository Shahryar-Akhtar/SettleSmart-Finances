import 'package:equatable/equatable.dart';

/// Split type for shared expenses.
enum SplitType { none, equal, exact, percentage }

/// Core expense entity.
class Expense extends Equatable {
  final String id;
  final String householdId;
  final String title;
  final double amount;
  final String category;     // Maps to ExpenseCategory enum name
  final Map<String, double> paidBy; // userId -> amount they paid
  final Map<String, String>? paidByNames; // userId -> display name
  final SplitType splitType;
  final Map<String, double> splits;  // userId -> amount owed
  final String? receiptId;
  final String? notes;
  final bool isSettled;
  final bool isPendingSync;
  final double? originalAmount;
  final String? originalCurrency;
  final DateTime date;       // When the expense occurred
  final DateTime createdAt;
  final DateTime updatedAt;

  const Expense({
    required this.id,
    required this.householdId,
    required this.title,
    required this.amount,
    required this.category,
    required this.paidBy,
    this.paidByNames,
    this.splitType = SplitType.none,
    this.splits = const {},
    this.receiptId,
    this.notes,
    this.isSettled = false,
    this.isPendingSync = false,
    this.originalAmount,
    this.originalCurrency,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Whether this is a personal (non-split) expense.
  bool get isPersonal => splitType == SplitType.none || splits.length <= 1;

  /// Total amount owed by a specific user.
  double amountOwedBy(String userId) => splits[userId] ?? 0.0;

  Expense copyWith({
    String? id,
    String? householdId,
    String? title,
    double? amount,
    String? category,
    Map<String, double>? paidBy,
    Map<String, String>? paidByNames,
    SplitType? splitType,
    Map<String, double>? splits,
    String? receiptId,
    String? notes,
    bool? isSettled,
    bool? isPendingSync,
    double? originalAmount,
    String? originalCurrency,
    DateTime? date,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Expense(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      paidBy: paidBy ?? this.paidBy,
      paidByNames: paidByNames ?? this.paidByNames,
      splitType: splitType ?? this.splitType,
      splits: splits ?? this.splits,
      receiptId: receiptId ?? this.receiptId,
      notes: notes ?? this.notes,
      isSettled: isSettled ?? this.isSettled,
      isPendingSync: isPendingSync ?? this.isPendingSync,
      originalAmount: originalAmount ?? this.originalAmount,
      originalCurrency: originalCurrency ?? this.originalCurrency,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        householdId,
        title,
        amount,
        category,
        paidBy,
        paidByNames,
        splitType,
        splits,
        receiptId,
        notes,
        isSettled,
        isPendingSync,
        originalAmount,
        originalCurrency,
        date,
        createdAt,
        updatedAt,
      ];
}

