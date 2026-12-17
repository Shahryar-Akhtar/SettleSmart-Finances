import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import '../bloc/household_bloc.dart';

/// Formatter that automatically:
/// 1. Strips any leading 'HQ' (or extracts 'HQxxxxxx' from a full share message).
/// 2. Cleans out non-alphanumeric characters.
/// 3. Uppercases all characters.
/// 4. Caps the input strictly at 6 characters.
class InviteCodeInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawUpper = newValue.text.toUpperCase();

    // 1. If text contains HQ followed by characters (e.g. pasted "HQ687800", "HQ-687800", or a full share message)
    final hqMatch = RegExp(r'HQ[\s\-:]*([A-Z0-9]{1,6})', caseSensitive: false).firstMatch(rawUpper);
    if (hqMatch != null) {
      final code = hqMatch.group(1)!;
      return TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
    }

    // 2. If user pasted or typed exact 'HQ', 'HQ-', 'H', or '-', clear it because HQ- is already hardcoded
    if (rawUpper == 'HQ' || rawUpper == 'HQ-' || rawUpper == 'H' || rawUpper == '-') {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // 3. Normal path: keep only alphanumeric characters, cap at 6
    var clean = rawUpper.replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (clean.length > 6) {
      clean = clean.substring(0, 6);
    }

    return TextEditingValue(
      text: clean,
      selection: TextSelection.collapsed(offset: clean.length),
    );
  }
}

class JoinHouseholdPage extends StatefulWidget {
  const JoinHouseholdPage({super.key});

  @override
  State<JoinHouseholdPage> createState() => _JoinHouseholdPageState();
}

class _JoinHouseholdPageState extends State<JoinHouseholdPage> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      final formatted = InviteCodeInputFormatter().formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(text: data.text!.trim()),
      );
      if (formatted.text.isNotEmpty) {
        _codeController.value = formatted;
        setState(() {});
        HapticFeedback.lightImpact();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Join Space'),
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
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 16.0),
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
                        Icons.group_add_rounded,
                        size: 64,
                        color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                      ),
                    ).animate().fadeIn().slideY(begin: -0.2, end: 0),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Enter invite code',
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn().slideY(begin: 0.1),
                  const SizedBox(height: 8),
                  Text(
                    'Ask a space admin for the 6-character invite code.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1),
                  const SizedBox(height: 32),

                  // Invite code input with hardcoded HQ prefix
                  TextFormField(
                    controller: _codeController,
                    keyboardType: TextInputType.text,
                    textCapitalization: TextCapitalization.characters,
                    textAlign: TextAlign.start,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      letterSpacing: 5,
                      fontWeight: FontWeight.bold,
                    ),
                    inputFormatters: [
                      InviteCodeInputFormatter(),
                    ],
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1E293B).withValues(alpha: 0.6)
                          : const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF047857),
                                    Color(0xFF10B981),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF047857).withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                  width: 1,
                                ),
                              ),
                              child: const Text(
                                'HQ',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  fontSize: 16,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '—',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ),
                      ),
                      suffixIcon: _codeController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 20),
                              tooltip: 'Clear',
                              onPressed: () {
                                _codeController.clear();
                                setState(() {});
                              },
                            )
                          : IconButton(
                              icon: const Icon(Icons.content_paste_rounded, size: 20),
                              tooltip: 'Paste Code',
                              onPressed: _pasteFromClipboard,
                            ),
                      hintText: '687800',
                      hintStyle: theme.textTheme.headlineSmall?.copyWith(
                        letterSpacing: 5,
                        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                        fontWeight: FontWeight.normal,
                      ),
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
                      counterText: '',
                    ),
                    validator: (value) {
                      var text = value?.trim().toUpperCase() ?? '';
                      if (text.startsWith('HQ-')) {
                        text = text.substring(3);
                      } else if (text.startsWith('HQ')) {
                        text = text.substring(2);
                      }
                      if (text.isEmpty) {
                        return 'Please enter the 6-character invite code';
                      }
                      if (text.length != 6) {
                        return 'Invite code must be exactly 6 characters';
                      }
                      return null;
                    },
                    enabled: state is! HouseholdLoading,
                    onChanged: (value) {
                      setState(() {});
                      if (value.length == 6) {
                        HapticFeedback.lightImpact();
                      }
                    },
                  ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),

                  const Spacer(),

                  PremiumPrimaryButton(
                    width: double.infinity,
                    height: 54,
                    icon: Icons.login_rounded,
                    label: 'Join Space',
                    isLoading: state is HouseholdLoading,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      OfflineGuard.run(
                        context,
                        featureName: 'Joining a space',
                        action: () {
                          if (_formKey.currentState!.validate()) {
                            var code = _codeController.text.trim().toUpperCase();
                            if (code.startsWith('HQ-')) {
                              code = code.substring(3);
                            } else if (code.startsWith('HQ')) {
                              code = code.substring(2);
                            }
                            final fullCode = 'HQ$code';
                            context.read<HouseholdBloc>().add(
                                  JoinHouseholdEvent(fullCode),
                                );
                          }
                        },
                      );
                    },
                  ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1),
                  const SizedBox(height: 24),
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
