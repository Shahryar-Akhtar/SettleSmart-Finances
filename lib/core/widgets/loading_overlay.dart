import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/app_loading.dart';
import 'package:flutter_animate/flutter_animate.dart';

class LoadingOverlay {
  static BuildContext? _dialogContext;
  static bool _isActive = false;

  static void show(BuildContext context) {
    if (_isActive) return;
    _isActive = true;
    
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useSafeArea: false,
      barrierColor: Colors.transparent, // We use BackdropFilter instead
      builder: (ctx) {
        _dialogContext = ctx;
        if (!_isActive) {
          // If hide was called before builder completed, pop on next frame
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (ctx.mounted) {
              try {
                if (Navigator.of(ctx, rootNavigator: true).canPop()) {
                  Navigator.of(ctx, rootNavigator: true).pop();
                }
              } catch (_) {}
            }
          });
        }
        return PopScope(
          canPop: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                  child: Container(
                    color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.2),
                  ),
                ),
              ),
              Center(
                child: const CustomLoadingIndicator(size: 140)
                    .animate()
                    .fadeIn(duration: 350.ms)
                    .scale(begin: const Offset(0.9, 0.9), duration: 350.ms, curve: Curves.easeOutBack),
              ),
            ],
          ),
        );
      },
    ).then((_) {
      _dialogContext = null;
      _isActive = false;
    });
  }

  static void hide() {
    _isActive = false;
    if (_dialogContext != null) {
      final ctx = _dialogContext!;
      _dialogContext = null;
      try {
        if (ctx.mounted && Navigator.of(ctx, rootNavigator: true).canPop()) {
          Navigator.of(ctx, rootNavigator: true).pop();
        }
      } catch (_) {}
    }
  }
}
