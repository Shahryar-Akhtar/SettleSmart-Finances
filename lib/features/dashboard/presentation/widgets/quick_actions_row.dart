import 'dart:async';
import 'package:homehq/features/mascot/presentation/widgets/mascot_celebration_dialog.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/budget/services/budget_service.dart';
import 'package:homehq/features/expense/presentation/bloc/balance_bloc.dart';

import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

class QuickActionsRow extends StatelessWidget {
  final VoidCallback? onExpenseAdded;
  const QuickActionsRow({super.key, this.onExpenseAdded});

  Widget _buildQuickAction(
    BuildContext context, {
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
  }) {
    final theme = Theme.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final isLargeFont = textScaler.scale(14) > 15.0;
    final hPad = isLargeFont ? 6.0 : 10.0;
    final vPad = isLargeFont ? 10.0 : 12.0;
    final iconBoxSize = isLargeFont ? 32.0 : 36.0;
    final iconGlyphSize = isLargeFont ? 18.0 : 20.0;

    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppColors.shadowLevel1(theme.brightness),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              HapticFeedback.lightImpact();
              onPressed();
            },
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: vPad,
                horizontal: hPad,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: iconBoxSize,
                    height: iconBoxSize,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: theme.colorScheme.primary,
                      size: iconGlyphSize,
                    ),
                  ),
                  SizedBox(width: isLargeFont ? 6 : 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.05, end: 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildQuickAction(
          context,
          onPressed: () => GuestGuard.executeAddExpense(context, () async {
            final result = await context.push('/expenses/add');
            if (result != null && result is Map) {
              if (context.mounted) {
                final hState = context.read<HouseholdBloc>().state;
                final authState = context.read<AuthBloc>().state;
                final defaultHid = authState is! Authenticated
                    ? 'demo'
                    : ((hState is HouseholdsLoaded
                        ? hState.activeHouseholdId
                        : null) ??
                    authState.user.activeHouseholdId ??
                    authState.user.personalHouseholdId);
                final hid = (result['householdId'] as String?) ?? defaultHid;

                if (hid != null && hid.isNotEmpty) {
                  String? spaceCurrency;
                  if (hState is HouseholdsLoaded) {
                    final currH = hState.households
                        .where((h) => h.id == hid)
                        .firstOrNull;
                    spaceCurrency = currH?.currency;
                  }

                  final amount = (result['amount'] as num?)?.toDouble() ?? 0.0;
                  final category = result['category'] as String? ?? 'Other';

                  if (amount > 0) {
                    BudgetService().applyOptimisticExpense(
                      amount,
                      category,
                      hid,
                      spaceCurrency,
                    );
                  }
                  context.read<DashboardBloc>().add(RefreshDashboard(hid));
                  context.read<BalanceBloc>().add(LoadBalancesEvent(hid));
                  onExpenseAdded?.call();
                }
              }
            }
          }),
          icon: Icons.add,
          label: 'Add Expense',
        ),
        const SizedBox(width: 16),
        _buildQuickAction(
          context,
          onPressed: () => GuestGuard.execute(context, () async {
            final canProceed = await OfflineGuard.check(
              context,
              featureName: 'AI Receipt Scanning',
            );
            if (!canProceed) return;

            final scanner = ReceiptScannerService();

            // 1. Open Camera
            XFile? image;
            try {
              image = await scanner.pickImageOnly();
            } on PlatformException catch (e) {
              if (context.mounted && (e.code == 'camera_access_denied' || e.code.contains('denied'))) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Camera access was denied. Please allow camera permission in settings.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
              return;
            } catch (_) {
              return;
            }
            if (image == null) return;

            // 2. Show Loading overlay
            if (!context.mounted) return;
            unawaited(
              showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (context) => Center(
                  child: SettleSmartMascotLoader(
                    size: 140,
                    background: Theme.of(context).brightness == Brightness.dark
                        ? SettleSmartLoaderBackground.dark
                        : SettleSmartLoaderBackground.light,
                  ),
                ),
              ),
            );

            // 3. Process
            ReceiptData? data;
            try {
              data = await scanner.processImageOnly(image);
            } catch (e) {
              if (context.mounted) {
                Navigator.of(context, rootNavigator: true).pop();
              }
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed: $e'),
                    duration: const Duration(seconds: 5),
                  ),
                );
              }
              return;
            }

            // 4. Hide Loading overlay
            if (!context.mounted) return;
            Navigator.of(context, rootNavigator: true).pop();

            if (data != null) {
              await MascotCelebrationDialog.showReceiptScanReaction(context, merchantName: data.merchantName, amount: data.totalAmount);
              if (!context.mounted) return;
              await context.push(
                '/expenses/add',
                extra: {
                  'title': data.merchantName,
                  'amount': data.totalAmount,
                  'receiptData': data,
                },
              );
              onExpenseAdded?.call();
            }
          }),
          icon: Icons.camera_alt,
          label: 'Scan Receipt',
        ),
      ],
    );
  }
}
