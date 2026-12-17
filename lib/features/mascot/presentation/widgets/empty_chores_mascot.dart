import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/router/main_shell.dart';
import '../controllers/notey_animation_controller.dart';
import 'notey_mascot.dart';

/// Interactive Mascot empty state widget shown when a household has 0 chores.
/// Notey looks around silently while the Chores tab is visible.
class EmptyChoresMascot extends StatefulWidget {
  final double size;

  const EmptyChoresMascot({
    super.key,
    this.size = 110.0,
  });

  @override
  State<EmptyChoresMascot> createState() => _EmptyChoresMascotState();
}

class _EmptyChoresMascotState extends State<EmptyChoresMascot>
    with TickerProviderStateMixin {
  late final NoteyAnimationController _controller;
  Timer? _lookTimer;
  Timer? _initialLookTimer;
  bool _isVisibleTab = true;

  @override
  void initState() {
    super.initState();
    _controller = NoteyAnimationController(
      vsync: this,
      enableIdleAntics: false,
      enableAudio: false,
    );

    MainShell.activeTabNotifier.addListener(_syncVisibility);
    MainShell.isShellForegroundNotifier.addListener(_syncVisibility);
    _syncVisibility(initial: true);
  }

  void _syncVisibility({bool initial = false}) {
    final active = MainShell.isTabActive(2);
    if (!initial && active == _isVisibleTab) return;
    _isVisibleTab = active;
    _controller.setActive(active);
    if (!active) {
      _initialLookTimer?.cancel();
      _lookTimer?.cancel();
    } else {
      _initialLookTimer?.cancel();
      _initialLookTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted && _isVisibleTab && !_controller.isActing) {
          _controller.playLookAround();
        }
      });
      _lookTimer?.cancel();
      _lookTimer = Timer.periodic(const Duration(milliseconds: 4500), (_) {
        if (mounted && _isVisibleTab && !_controller.isActing) {
          _controller.playLookAround();
        }
      });
    }
  }

  @override
  void dispose() {
    MainShell.activeTabNotifier.removeListener(_syncVisibility);
    MainShell.isShellForegroundNotifier.removeListener(_syncVisibility);
    _initialLookTimer?.cancel();
    _lookTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: NoteyMascot(
        controller: _controller,
        size: widget.size,
        interactive: true,
        showSpeechBubble: false,
      ),
    );
  }
}
