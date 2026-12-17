import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/statement_parser_service.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/domain/usecases/create_expense.dart';
import 'package:homehq/features/expense/domain/usecases/get_expenses.dart';

class StatementImportPage extends StatefulWidget {
  const StatementImportPage({super.key});

  @override
  State<StatementImportPage> createState() => _StatementImportPageState();
}

class _StatementImportPageState extends State<StatementImportPage> {
  final StatementParserService _parserService = StatementParserService();

  bool _isLoading = false;
  String? _error;
  List<StatementTransaction>? _transactions;
  final Set<int> _selectedIndexes = {};
  final Set<int> _duplicateIndexes = {};
  final Map<int, String> _customCategories = {};

  static const List<String> _availableCategories = [
    'Groceries',
    'Dining',
    'Transport',
    'Utilities',
    'Entertainment',
    'Shopping',
    'Health',
    'Rent',
    'Tax',
    'Other',
  ];

  Future<void> _pickAndParseFile() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'csv'],
      );

      if (result != null && result.files.isNotEmpty && result.files.first.path != null) {
        final files = result.files;
        setState(() {
          _isLoading = true;
          _error = null;
          _transactions = null;
          _selectedIndexes.clear();
          _customCategories.clear();
        });

        final transactions = await _parserService.parseStatement(files.first);

        _duplicateIndexes.clear();
        if (!mounted) return;
        final authState = context.read<AuthBloc>().state;
        String householdId = '';
        if (authState is Authenticated) {
          householdId = authState.user.personalHouseholdId ?? '';
        }

        if (householdId.isNotEmpty) {
          final getExpenses = sl<GetExpenses>();
          final result = await getExpenses(GetExpensesParams(householdId: householdId));
          List<Expense> existingExpenses = [];
          result.fold((_) {}, (expenses) => existingExpenses = expenses);

          for (int i = 0; i < transactions.length; i++) {
            final tx = transactions[i];
            DateTime parsedDate;
            try {
              parsedDate = DateTime.parse(tx.date);
            } catch (_) {
              parsedDate = DateTime.now();
            }

            final bool isDuplicate = existingExpenses.any((e) {
              final amountDiff = (e.amount - tx.amount).abs();
              final dateDiff = e.date.difference(parsedDate).inDays.abs();
              return amountDiff < 0.01 && dateDiff <= 1;
            });
            if (isDuplicate) {
              _duplicateIndexes.add(i);
            }
          }
        }

        setState(() {
          _transactions = transactions;
          // By default, select all debits EXCEPT duplicates
          for (int i = 0; i < transactions.length; i++) {
            if (transactions[i].isDebit && !_duplicateIndexes.contains(i)) {
              _selectedIndexes.add(i);
            }
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        if (e.toString().contains('GEMINI_KEY_MISSING')) {
          _error = 'Please add your AI API key in Settings first.';
        } else {
          _error = e.toString().replaceFirst('Exception: ', '');
        }
      });
    }
  }

  void _openCategoryPicker(int index, String currentCategory, bool isDark) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161F28) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Change Category',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Select the most fitting expense category for this transaction.',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _availableCategories.map((cat) {
                    final isSelected = cat == currentCategory;
                    final catColor = AppColors.getCategoryColor(cat);
                    final catIcon = AppColors.getCategoryIcon(cat);

                    return GestureDetector(
                      onTap: () {
                        unawaited(HapticFeedback.selectionClick());
                        setState(() {
                          _customCategories[index] = cat;
                        });
                        Navigator.of(sheetContext).pop();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? catColor.withValues(alpha: isDark ? 0.35 : 0.20)
                              : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? catColor
                                : (isDark ? Colors.white12 : const Color(0xFFCBD5E1)),
                            width: isSelected ? 1.5 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: catColor.withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(catIcon, size: 16, color: catColor),
                            const SizedBox(width: 8),
                            Text(
                              cat,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _addSelectedExpenses() async {
    if (_transactions == null || _selectedIndexes.isEmpty) return;

    final authState = context.read<AuthBloc>().state;
    if (authState is! Authenticated) return;

    final userId = authState.user.uid;
    final householdId = authState.user.personalHouseholdId ?? '';

    if (householdId.isEmpty) return;

    setState(() {
      _isLoading = true;
    });

    int addedCount = 0;
    double totalAmount = 0.0;
    final createExpense = sl<CreateExpense>();

    for (int i = 0; i < _transactions!.length; i++) {
      if (_selectedIndexes.contains(i)) {
        final tx = _transactions![i];
        if (tx.isDebit) {
          DateTime parsedDate;
          try {
            parsedDate = DateTime.parse(tx.date);
          } catch (_) {
            parsedDate = DateTime.now();
          }

          final assignedCategory = _customCategories[i] ?? tx.category;

          final expense = Expense(
            id: const Uuid().v4(),
            householdId: householdId,
            title: tx.description,
            amount: tx.amount,
            category: assignedCategory,
            paidBy: {userId: tx.amount},
            paidByNames: const {},
            splitType: SplitType.equal,
            splits: const {},
            date: parsedDate,
            isSettled: false,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );

          await createExpense(expense);
          addedCount++;
          totalAmount += tx.amount;
        }
      }
    }

    // Immediately trigger app events so Dashboard, Smart Budget card and Balances update instantaneously!
    AppEventBus.emit(ExpenseCreatedEvent(
      householdId: householdId,
      amount: totalAmount,
      category: 'Imported',
    ));
    AppEventBus.emit(ExpensesSyncedEvent(count: addedCount));

    if (mounted) {
      unawaited(HapticFeedback.mediumImpact());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Imported $addedCount expenses directly into your Smart Budget!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF047857),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  void _toggleSelectAll() {
    unawaited(HapticFeedback.lightImpact());
    setState(() {
      if (_selectedIndexes.length == _transactions!.length) {
        _selectedIndexes.clear();
      } else {
        _selectedIndexes.clear();
        for (int i = 0; i < _transactions!.length; i++) {
          _selectedIndexes.add(i);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0F12) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? const Color(0xFF161F28) : Colors.white,
                border: Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: IconButton(
                icon: Icon(
                  Icons.arrow_back_rounded,
                  size: 19,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                onPressed: () => Navigator.of(context).pop(),
                padding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
        title: Text(
          'Import Bank Statement',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        actions: [
          if (_transactions != null && _transactions!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                onPressed: _toggleSelectAll,
                child: Text(
                  _selectedIndexes.length == _transactions!.length ? 'Clear' : 'Select All',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF10B981),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(isDark),
      bottomNavigationBar: _transactions != null && _selectedIndexes.isNotEmpty
          ? Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0A0F12) : const Color(0xFFF8FAFC),
                border: Border(
                  top: BorderSide(
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                  ),
                ),
              ),
              child: SafeArea(
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF047857), Color(0xFF059669), Color(0xFF10B981)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.35 : 0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _addSelectedExpenses,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.download_done_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Import ${_selectedIndexes.length} Expenses',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildBody(bool isDark) {
    if (_isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SettleSmartMascotLoader(
                size: 140,
                background: isDark
                    ? SettleSmartLoaderBackground.dark
                    : SettleSmartLoaderBackground.light,
              ),
              const SizedBox(height: 24),
              Text(
                'Analyzing Statement with AI',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.2,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Extracting transactions, dates, and automatically categorizing expenses...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF161F28) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.error_outline_rounded, size: 28, color: Colors.red),
                ),
                const SizedBox(height: 16),
                Text(
                  'Statement Processing Error',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF047857),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  onPressed: _pickAndParseFile,
                  child: const Text('Try Again', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_transactions == null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22.0),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF161F28) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF059669)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.35 : 0.20),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.upload_file_rounded, size: 32, color: Colors.white),
                ),
                const SizedBox(height: 20),
                Text(
                  'Import Bank Statement',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Upload a PDF or CSV statement. Gemini AI automatically parses your transactions, dates, amounts, and auto-detects categories.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF047857), Color(0xFF059669), Color(0xFF10B981)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF10B981).withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _pickAndParseFile,
                      icon: const Icon(Icons.file_open_rounded, color: Colors.white, size: 18),
                      label: const Text(
                        'Select Statement File',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_transactions!.isEmpty) {
      return Center(
        child: Text(
          'No transactions found in this statement.',
          style: TextStyle(color: isDark ? Colors.white70 : const Color(0xFF64748B)),
        ),
      );
    }

    final currencyFormatter = NumberFormat.currency(symbol: 'Rs. ', decimalDigits: 2);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      itemCount: _transactions!.length,
      itemBuilder: (context, index) {
        final tx = _transactions![index];
        final isSelected = _selectedIndexes.contains(index);
        final category = _customCategories[index] ?? tx.category;
        final catColor = AppColors.getCategoryColor(category);
        final catIcon = AppColors.getCategoryIcon(category);
        final isDuplicate = _duplicateIndexes.contains(index);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161F28) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.45 : 0.35)
                  : (isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0)),
              width: isSelected ? 1.4 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.035),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Custom Luxury Checkbox
                GestureDetector(
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    setState(() {
                      if (isSelected) {
                        _selectedIndexes.remove(index);
                      } else {
                        _selectedIndexes.add(index);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(top: 2, right: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF10B981) : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF10B981)
                            : (isDark ? Colors.white30 : const Color(0xFF94A3B8)),
                        width: 1.8,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                        : null,
                  ),
                ),

                // Main Info: Title, Date, Category pill, Duplicate badge
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.15,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Date badge
                          Text(
                            tx.date,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                          Text(
                            '•',
                            style: TextStyle(
                              color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                            ),
                          ),
                          // Interactive Category Pill (Auto by AI + Editable on Tap)
                          GestureDetector(
                            onTap: () => _openCategoryPicker(index, category, isDark),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: catColor.withValues(alpha: isDark ? 0.18 : 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: catColor.withValues(alpha: isDark ? 0.35 : 0.25),
                                  width: 0.9,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(catIcon, size: 12, color: catColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    category,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.arrow_drop_down_rounded,
                                    size: 14,
                                    color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isDuplicate)
                        Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.16 : 0.10),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.35 : 0.25),
                                width: 0.8,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.warning_amber_rounded, size: 12, color: Color(0xFFF59E0B)),
                                SizedBox(width: 4),
                                Text(
                                  'Possible Duplicate',
                                  style: TextStyle(
                                    color: Color(0xFFF59E0B),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                // Amount
                Text(
                  '${tx.isDebit ? '-' : '+'} ${currencyFormatter.format(tx.amount)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.2,
                    color: tx.isDebit
                        ? (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
                        : (isDark ? const Color(0xFF34D399) : const Color(0xFF059669)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
