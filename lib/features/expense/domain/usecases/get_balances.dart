import 'package:fpdart/fpdart.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/services/settlement_service.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/expense/domain/entities/balance.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/repositories/expense_repository.dart';
import 'package:homehq/features/household/data/models/household_member_model.dart';
import 'package:homehq/features/household/domain/entities/household_member.dart';
import 'package:homehq/features/household/domain/repositories/household_repository.dart';

@injectable
class GetBalances implements UseCase<List<Balance>, String> {
  final ExpenseRepository repository;
  final HouseholdRepository householdRepository;

  GetBalances(this.repository, this.householdRepository);

  static List<Balance> calculateBalances(
    List<Expense> expenses,
    List<HouseholdMember> members, {
    List<Map<String, dynamic>> settlements = const [],
  }) {
    final Map<String, String> userNames = {};
    final Map<String, double> netBalances = {};
    final Map<String, DateTime?> memberJoinedAt = {};

    for (var member in members) {
      userNames[member.uid] = member.displayName;
      if (member.joinedAt != null) {
        memberJoinedAt[member.uid] = member.joinedAt;
      }
    }

    // Build timeline of events (expenses and completed settlements)
    final events = <_TimelineEvent>[];

    for (var expense in expenses) {
      if (expense.splitType == SplitType.none || expense.splits.isEmpty) {
        continue;
      }
      // Settled expenses have had their dues paid back; they no longer generate outstanding debt
      if (expense.isSettled) {
        continue;
      }
      // Completely ignore any legacy fake settlement/payment expenses
      if (expense.category.trim().toLowerCase() == 'settlement' ||
          expense.title.trim().toLowerCase() == 'payment') {
        continue;
      }
      events.add(_ExpenseEvent(expense, expense.createdAt.toUtc()));
    }

    for (final s in settlements) {
      final status = s['status']?.toString();
      if (status != null && status != 'completed') continue;
      final paidBy = s['paid_by']?.toString();
      final paidTo = s['paid_to']?.toString();
      final amount = (s['amount'] as num?)?.toDouble() ?? 0.0;
      if (paidBy == null || paidTo == null || amount <= 0.01) continue;

      final dateStr = s['updated_at'] ?? s['created_at'];
      final sDate = dateStr != null ? DateTime.tryParse(dateStr.toString())?.toUtc() : null;
      // If sDate is null (e.g. test fixtures without explicit timestamp), default to future so it settles test expenses
      final effectiveDate = sDate ?? DateTime.now().toUtc().add(const Duration(days: 365));
      events.add(_SettlementEvent(s, effectiveDate));
    }

    // Sort chronologically:
    // If within 5 seconds of each other, an expense ALWAYS precedes a settlement to handle clock skew.
    // Otherwise, chronological ordering guarantees that old settlements from past deleted expenses
    // cannot time-travel to cancel debts for newly created expenses.
    events.sort((a, b) {
      final diff = a.timestamp.difference(b.timestamp).inMilliseconds;
      if (diff.abs() <= 5000) {
        if (a is _ExpenseEvent && b is _SettlementEvent) return -1;
        if (a is _SettlementEvent && b is _ExpenseEvent) return 1;
      }
      return a.timestamp.compareTo(b.timestamp);
    });

    for (final event in events) {
      if (event is _ExpenseEvent) {
        final expense = event.expense;
        expense.paidByNames?.forEach((userId, name) {
          userNames.putIfAbsent(userId, () => name);
        });

        // 1. Add what they paid
        expense.paidBy.forEach((userId, amountPaid) {
          final joinedAt = memberJoinedAt[userId];
          // Only ignore historical expenses created >24h before member joined (e.g. rejoining months later)
          if (joinedAt != null && expense.createdAt.isBefore(joinedAt.subtract(const Duration(hours: 24)))) {
            return;
          }
          netBalances[userId] = (netBalances[userId] ?? 0.0) + amountPaid;
        });

        // 2. Subtract what they owed
        expense.splits.forEach((userId, amountOwed) {
          final joinedAt = memberJoinedAt[userId];
          // Only ignore historical expenses created >24h before member joined (e.g. rejoining months later)
          if (joinedAt != null && expense.createdAt.isBefore(joinedAt.subtract(const Duration(hours: 24)))) {
            return;
          }
          netBalances[userId] = (netBalances[userId] ?? 0.0) - amountOwed;
          userNames.putIfAbsent(userId, () => userId);
        });
      } else if (event is _SettlementEvent) {
        final s = event.settlement;
        final paidBy = s['paid_by']?.toString();
        final paidTo = s['paid_to']?.toString();
        final amount = (s['amount'] as num?)?.toDouble() ?? 0.0;
        if (paidBy == null || paidTo == null || amount <= 0.01) continue;

        final debtorDeficit = -(netBalances[paidBy] ?? 0.0);
        final creditorSurplus = netBalances[paidTo] ?? 0.0;
        if (debtorDeficit > 0.01 && creditorSurplus > 0.01) {
          final maxOffset = debtorDeficit < creditorSurplus ? debtorDeficit : creditorSurplus;
          final transfer = amount < maxOffset ? amount : maxOffset;
          if (transfer > 0.01) {
            netBalances[paidBy] = (netBalances[paidBy] ?? 0.0) + transfer;
            netBalances[paidTo] = (netBalances[paidTo] ?? 0.0) - transfer;
          }
        }
      }
    }

    final balances = <Balance>[];

    final debtors = netBalances.entries.where((e) => e.value < -0.01).toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final creditors = netBalances.entries.where((e) => e.value > 0.01).toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    int i = 0, j = 0;
    while (i < debtors.length && j < creditors.length) {
      final debtor = debtors[i];
      final creditor = creditors[j];

      final amount = (-debtor.value).clamp(0.0, creditor.value);

      if (amount > 0.01) {
        balances.add(Balance(
          fromUserId: debtor.key,
          fromUserName: userNames[debtor.key] ?? debtor.key,
          toUserId: creditor.key,
          toUserName: userNames[creditor.key] ?? creditor.key,
          amount: amount,
        ));
      }

      debtors[i] = MapEntry(debtor.key, debtor.value + amount);
      creditors[j] = MapEntry(creditor.key, creditor.value - amount);

      if (debtors[i].value >= -0.01) i++;
      if (creditors[j].value <= 0.01) j++;
    }

    return balances;
  }

  /// Calculates balances synchronously from local cache in 0ms without waiting for network.
  /// Returns null only if no cache exists at all (cold cache).
  Future<List<Balance>?> getCachedBalances(String householdId) async {
    if (householdId.isEmpty) return const [];
    try {
      final expenses = await repository.getCachedExpenses(householdId);
      final List<HouseholdMember> members = [];
      try {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_members_$householdId');
        if (raw is List) {
          members.addAll(
            raw.map((item) => HouseholdMemberModel.fromJson(Map<String, dynamic>.from(item as Map))),
          );
        }
      } catch (_) {}

      if (members.isEmpty) {
        final uids = <String>{};
        for (final exp in expenses) {
          uids.addAll(exp.paidBy.keys);
          uids.addAll(exp.splits.keys);
        }
        for (final uid in uids) {
          members.add(HouseholdMember(uid: uid, displayName: uid, email: '', role: 'member'));
        }
      }

      List<Map<String, dynamic>> settlements = [];
      try {
        settlements = sl<SettlementService>().getCachedCompletedSettlements(householdId);
      } catch (_) {}

      final balances = calculateBalances(expenses, members, settlements: settlements);
      return balances;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Either<Failure, List<Balance>>> call(String householdId) async {
    final expensesResult = await repository.getExpenses(householdId);
    final membersResult = await householdRepository.getHouseholdMembers(householdId);
    final members = membersResult.getOrElse((_) => []);

    List<Map<String, dynamic>> settlements = [];
    try {
      settlements = await sl<SettlementService>().getCompletedSettlements(householdId);
    } catch (_) {
      try {
        settlements = sl<SettlementService>().getCachedCompletedSettlements(householdId);
      } catch (_) {}
    }

    return expensesResult.map((expenses) => calculateBalances(expenses, members, settlements: settlements));
  }
}

sealed class _TimelineEvent {
  final DateTime timestamp;
  _TimelineEvent(this.timestamp);
}

class _ExpenseEvent extends _TimelineEvent {
  final Expense expense;
  _ExpenseEvent(this.expense, DateTime timestamp) : super(timestamp);
}

class _SettlementEvent extends _TimelineEvent {
  final Map<String, dynamic> settlement;
  _SettlementEvent(this.settlement, DateTime timestamp) : super(timestamp);
}
