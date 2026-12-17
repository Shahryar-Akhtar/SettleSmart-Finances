import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/utils/currency_extension.dart';

class AmountInput extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;
  final bool autoFocus;
  final String? currencySymbol;
  final bool isOptional;
  final FocusNode? focusNode;

  const AmountInput({
    super.key,
    required this.controller,
    this.enabled = true,
    this.autoFocus = false,
    this.currencySymbol,
    this.isOptional = false,
    this.focusNode,
  });

  @override
  State<AmountInput> createState() => _AmountInputState();
}

class _AmountInputState extends State<AmountInput> with AutomaticKeepAliveClientMixin {
  FocusNode? _internalFocusNode;
  FocusNode get _effectiveFocusNode => widget.focusNode ?? _internalFocusNode!;
  bool _hasInitialAutoFocused = false;
  final GlobalKey<FormFieldState<String>> _formFieldKey = GlobalKey<FormFieldState<String>>();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _internalFocusNode = FocusNode();
    }
    _effectiveFocusNode.addListener(_onFocusChange);
    widget.controller.addListener(_onControllerTextChange);
    // If the controller initially has 0.00 or 0, clear it so hint shows cleanly
    final initialText = widget.controller.text.trim();
    if (initialText == '0.00' || initialText == '0' || initialText == '0.0') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final current = widget.controller.text.trim();
          if (current == '0.00' || current == '0' || current == '0.0') {
            widget.controller.clear();
          }
        }
      });
    }
  }

  void _onControllerTextChange() {
    _formFieldKey.currentState?.didChange(widget.controller.text);
  }

  @override
  void didUpdateWidget(covariant AmountInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_onControllerTextChange);
      widget.controller.addListener(_onControllerTextChange);
    }
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChange);
      _internalFocusNode?.removeListener(_onFocusChange);
      if (widget.focusNode == null) {
        _internalFocusNode ??= FocusNode();
      } else {
        _internalFocusNode?.dispose();
        _internalFocusNode = null;
      }
      _effectiveFocusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerTextChange);
    _effectiveFocusNode.removeListener(_onFocusChange);
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_effectiveFocusNode.hasFocus) {
      final text = widget.controller.text.trim();
      if (text == '0.00' || text == '0' || text == '0.0') {
        widget.controller.clear();
      }
    } else {
      final text = widget.controller.text.trim();
      if (text.isNotEmpty) {
        final value = double.tryParse(text);
        if (value != null && value > 0) {
          widget.controller.text = value.toStringAsFixed(2);
        }
      }
    }
  }

  void _clearIfZero() {
    final text = widget.controller.text.trim();
    if (text == '0.00' || text == '0' || text == '0.0') {
      widget.controller.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final symbol = widget.currencySymbol ?? context.currencyFormatter.currencySymbol;
    final shouldAutoFocus = widget.autoFocus && !_hasInitialAutoFocused;
    if (shouldAutoFocus) {
      _hasInitialAutoFocused = true;
    }

    return Center(
      child: FormField<String>(
        key: _formFieldKey,
        initialValue: widget.controller.text,
        validator: (val) {
          final text = widget.controller.text.trim();
          if (widget.isOptional && (text.isEmpty || text == '0' || text == '0.00' || text == '0.0')) {
            return null;
          }
          if (text.isEmpty) return 'Please enter an amount';
          final number = double.tryParse(text);
          if (number == null || number <= 0) return 'Price cannot be zero';
          if (number > 9999999) return 'Amount cannot exceed 9,999,999';
          return null;
        },
        builder: (formState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () {
                  _clearIfZero();
                  if (!_effectiveFocusNode.hasFocus) {
                    _effectiveFocusNode.requestFocus();
                  }
                },
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        symbol,
                        style: TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.primary,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      IntrinsicWidth(
                        child: TextField(
                          controller: widget.controller,
                          focusNode: _effectiveFocusNode,
                          enabled: widget.enabled,
                          autofocus: shouldAutoFocus,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.start,
                          style: const TextStyle(
                            fontSize: 54,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                            height: 1.1,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                            LengthLimitingTextInputFormatter(10),
                          ],
                          decoration: InputDecoration(
                            hintText: '0.00',
                            hintStyle: TextStyle(
                              fontSize: 54,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                              letterSpacing: -1,
                              height: 1.1,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (val) {
                            formState.didChange(val);
                          },
                          onTap: _clearIfZero,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (formState.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    formState.errorText!,
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
