import 'package:homehq/core/widgets/currency_picker_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/constants/currency_constants.dart';
import 'package:homehq/core/constants/app_constants.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:flutter/services.dart';
import '../bloc/household_bloc.dart';

class CreateHouseholdPage extends StatefulWidget {
  const CreateHouseholdPage({super.key});

  @override
  State<CreateHouseholdPage> createState() => _CreateHouseholdPageState();
}

class _CreateHouseholdPageState extends State<CreateHouseholdPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  String _selectedCurrency = 'USD';
  

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    OfflineGuard.run(
      context,
      featureName: 'Creating a new space',
      action: () {
        if (_formKey.currentState!.validate()) {
          context.read<HouseholdBloc>().add(
                CreateHouseholdEvent(
                  name: _nameController.text.trim(),
                  currency: _selectedCurrency,
                ),
              );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Space'),
      ),
      body: BlocConsumer<HouseholdBloc, HouseholdState>(
        listener: (context, state) {
          if (state is HouseholdActionSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
            context.pop();
          } else if (state is HouseholdError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
          }
        },
        builder: (context, state) {
          final isLoading = state is HouseholdLoading;
          final selectedCurrencyObj = globalCurrencies.firstWhere(
            (c) => c.code == _selectedCurrency,
            orElse: () => globalCurrencies.first,
          );

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(26),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: isDark
                                ? [
                                    const Color(0xFF10B981).withValues(alpha: 0.22),
                                    const Color(0xFF047857).withValues(alpha: 0.08),
                                  ]
                                : [
                                    const Color(0xFF10B981).withValues(alpha: 0.16),
                                    const Color(0xFF059669).withValues(alpha: 0.06),
                                  ],
                          ),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.35 : 0.25),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.20 : 0.12),
                              blurRadius: 28,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.home_work_rounded,
                          size: 64,
                          color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                        ),
                      ).animate().fadeIn().slideY(begin: -0.2, end: 0),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'New Space',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                      textAlign: TextAlign.center,
                    ).animate().fadeIn().slideY(begin: -0.2, end: 0),
                    const SizedBox(height: 8),
                    Text(
                      'Create a shared space for expenses and chores.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ).animate().fadeIn().slideY(begin: -0.2, end: 0),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: _nameController,
                      maxLength: AppConstants.maxSpaceNameLength,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(AppConstants.maxSpaceNameLength),
                      ],
                      buildCounter: (
                        context, {
                        required currentLength,
                        required isFocused,
                        maxLength,
                      }) {
                        final isNearLimit = currentLength >= (maxLength ?? AppConstants.maxSpaceNameLength) - 3;
                        final isAtLimit = currentLength >= (maxLength ?? AppConstants.maxSpaceNameLength);
                        return Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            '$currentLength/$maxLength',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              fontWeight: isNearLimit ? FontWeight.bold : FontWeight.w500,
                              color: isAtLimit
                                  ? theme.colorScheme.error
                                  : (isNearLimit
                                      ? Colors.amber.shade700
                                      : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
                            ),
                          ),
                        );
                      },
                      decoration: InputDecoration(
                        labelText: 'Space Name',
                        hintText: 'e.g., Beach House, Flat 4B',
                        prefixIcon: Icon(
                          Icons.other_houses_rounded,
                          color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                        ),
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF1E293B).withValues(alpha: 0.6)
                            : const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(
                            color: Color(0xFF10B981),
                            width: 2,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide(
                            color: theme.colorScheme.error,
                            width: 1.5,
                          ),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide(
                            color: theme.colorScheme.error,
                            width: 2,
                          ),
                        ),
                      ),
                      enabled: !isLoading,
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a name';
                        }
                        if (value.trim().length > AppConstants.maxSpaceNameLength) {
                          return 'Space name cannot exceed ${AppConstants.maxSpaceNameLength} characters';
                        }
                        return null;
                      },
                    ).animate().fadeIn().slideX(begin: 0.2, end: 0),
                    const SizedBox(height: 18),
                    InkWell(
                      onTap: isLoading ? null : () async {
                        HapticFeedback.lightImpact();
                        final result = await CurrencyPickerBottomSheet.show(context, _selectedCurrency);
                        if (result != null) {
                          setState(() {
                            _selectedCurrency = result;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E293B).withValues(alpha: 0.6)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                    : const Color(0xFF10B981).withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 22,
                                color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Space Currency',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    selectedCurrencyObj.displayName,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn().slideX(begin: 0.2, end: 0),
                    const SizedBox(height: 36),
                    PremiumPrimaryButton(
                      width: double.infinity,
                      height: 54,
                      icon: Icons.add_home_work_rounded,
                      label: 'Create Space',
                      isLoading: isLoading,
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        _submit();
                      },
                    ).animate().fadeIn().scale(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
