import 'package:homehq/features/expense/domain/entities/expense.dart';

class ExpenseModel extends Expense {
  const ExpenseModel({
    required super.id,
    required super.householdId,
    required super.title,
    required super.amount,
    required super.category,
    required super.paidBy,
    super.paidByNames,
    super.splitType = SplitType.none,
    super.splits = const {},
    super.receiptId,
    super.notes,
    super.isSettled = false,
    super.isPendingSync = false,
    super.originalAmount,
    super.originalCurrency,
    required super.date,
    required super.createdAt,
    required super.updatedAt,
  });

  factory ExpenseModel.fromSupabase(Map<String, dynamic> json) {
    return ExpenseModel(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      title: json['title'] as String,
      amount: (json['amount'] as num).toDouble(),
      category: json['category'] as String,
      paidBy: (json['paid_by'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, (v as num).toDouble())) ?? {},
      paidByNames: (json['paid_by_names'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v as String)),
      splitType: SplitType.values.firstWhere((e) => e.name == json['split_type'], orElse: () => SplitType.none),
      splits: (json['splits'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, (v as num).toDouble())) ?? {},
      receiptId: json['receipt_id'] as String?,
      notes: json['notes'] as String?,
      isSettled: json['is_settled'] as bool? ?? false,
      isPendingSync: false,
      originalAmount: json['original_amount'] != null ? (json['original_amount'] as num).toDouble() : null,
      originalCurrency: json['original_currency'] as String?,
      date: DateTime.parse(json['date'] as String),
      createdAt: () {
        final parsed = DateTime.parse(json['created_at'] as String).toUtc();
        final nowUtc = DateTime.now().toUtc();
        return parsed.isAfter(nowUtc.add(const Duration(minutes: 5))) ? nowUtc : parsed;
      }(),
      updatedAt: () {
        final parsed = DateTime.parse(json['updated_at'] as String).toUtc();
        final nowUtc = DateTime.now().toUtc();
        return parsed.isAfter(nowUtc.add(const Duration(minutes: 5))) ? nowUtc : parsed;
      }(),
    );
  }

  Map<String, dynamic> toSupabase() {
    return {
      'id': id,
      'household_id': householdId,
      'title': title,
      'amount': amount,
      'category': category,
      'paid_by': paidBy,
      'paid_by_names': paidByNames,
      'split_type': splitType.name,
      'splits': splits,
      'receipt_id': receiptId,
      'notes': notes,
      'is_settled': isSettled,
      'date': date.toUtc().toIso8601String(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ExpenseModel.fromJson(Map<dynamic, dynamic> json) {
    Map<String, double> parsePaidBy() {
      final raw = json['paidBy'] ?? json['paid_by'];
      if (raw is Map) {
        return raw.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
      }
      final paidById = json['paidById'] ?? json['paid_by_id'];
      final amount = json['amount'] as num?;
      if (paidById != null && amount != null) {
        return {paidById.toString(): amount.toDouble()};
      }
      return {};
    }

    Map<String, String>? parsePaidByNames() {
      final raw = json['paidByNames'] ?? json['paid_by_names'];
      if (raw is Map) {
        return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
      final paidByName = json['paidByName'] ?? json['paid_by_name'];
      final paidById = json['paidById'] ?? json['paid_by_id'];
      if (paidByName != null && paidById != null) {
        return {paidById.toString(): paidByName.toString()};
      }
      return null;
    }

    Map<String, double> parseSplits() {
      final raw = json['splits'];
      if (raw is Map) {
        return raw.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
      }
      return const {};
    }

    final splitVal = json['splitType'] ?? json['split_type'];

    return ExpenseModel(
      id: json['id'] as String? ?? '',
      householdId: (json['householdId'] ?? json['household_id'] ?? '') as String,
      title: json['title'] as String? ?? '',
      amount: ((json['amount'] as num?) ?? 0).toDouble(),
      category: json['category'] as String? ?? 'General',
      paidBy: parsePaidBy(),
      paidByNames: parsePaidByNames(),
      splitType: SplitType.values.firstWhere(
        (e) => e.name == splitVal,
        orElse: () => SplitType.none,
      ),
      splits: parseSplits(),
      receiptId: (json['receiptId'] ?? json['receipt_id']) as String?,
      notes: json['notes'] as String?,
      isSettled: (json['isSettled'] ?? json['is_settled']) as bool? ?? false,
      isPendingSync: (json['isPendingSync'] ?? json['is_pending_sync']) as bool? ?? false,
      originalAmount: (json['originalAmount'] ?? json['original_amount']) != null
          ? ((json['originalAmount'] ?? json['original_amount']) as num).toDouble()
          : null,
      originalCurrency: (json['originalCurrency'] ?? json['original_currency']) as String?,
      date: json['date'] != null ? DateTime.parse(json['date'].toString()) : DateTime.now(),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : (json['created_at'] != null
              ? DateTime.parse(json['created_at'].toString())
              : DateTime.now()),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'].toString())
          : (json['updated_at'] != null
              ? DateTime.parse(json['updated_at'].toString())
              : DateTime.now()),
    );
  }

  // ADDED: toJson method for local caching
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'householdId': householdId,
      'title': title,
      'amount': amount,
      'category': category,
      'paidBy': paidBy,
      'paidByNames': paidByNames,
      'splitType': splitType.name,
      'splits': splits,
      'receiptId': receiptId,
      'notes': notes,
      'isSettled': isSettled,
      'isPendingSync': isPendingSync,
      'originalAmount': originalAmount,
      'originalCurrency': originalCurrency,
      'date': date.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory ExpenseModel.fromEntity(Expense expense) {
    return ExpenseModel(
      id: expense.id,
      householdId: expense.householdId,
      title: expense.title,
      amount: expense.amount,
      category: expense.category,
      paidBy: expense.paidBy,
      paidByNames: expense.paidByNames,
      splitType: expense.splitType,
      splits: expense.splits,
      receiptId: expense.receiptId,
      notes: expense.notes,
      isSettled: expense.isSettled,
      isPendingSync: expense.isPendingSync,
      originalAmount: expense.originalAmount,
      originalCurrency: expense.originalCurrency,
      date: expense.date,
      createdAt: expense.createdAt,
      updatedAt: expense.updatedAt,
    );
  }

  @override
  ExpenseModel copyWith({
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
    return ExpenseModel(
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
}
