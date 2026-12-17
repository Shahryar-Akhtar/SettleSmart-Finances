import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/tour_chapters.dart';
import '../domain/models/tour_step.dart';
import '../domain/tour_registry.dart';
import '../services/tour_service.dart';
import 'fx/fx_layer.dart';
import 'mascots/mascot_stage.dart';
import 'widgets/morphing_spotlight.dart';
import 'widgets/tour_bubble.dart';
import 'widgets/tour_controls.dart';

/// The master full-screen overlay presenting the SettleSmart onboarding tour.
///
/// Features:
/// - Crystal-clear spotlight cutout (target content is 100% crisp and readable)
/// - Morphing liquid-gold dual-glow border
/// - Multi-tab coordination (switches between Dashboard, Expenses, Chores, Friends)
/// - Clean vector action buttons with zero unprofessional unicode arrows
/// - Vector mascot stage (Notey, Twins, Gemmy)
/// - Visual effects (confetti, sparkles, laser scan beam)
class OnboardingTourOverlay extends StatefulWidget {
  final VoidCallback onCompleted;
  final void Function(int tabIndex)? onSwitchTab;

  const OnboardingTourOverlay({
    super.key,
    required this.onCompleted,
    this.onSwitchTab,
  });

  @override
  State<OnboardingTourOverlay> createState() => _OnboardingTourOverlayState();
}

class _OnboardingTourOverlayState extends State<OnboardingTourOverlay>
    with SingleTickerProviderStateMixin {
  List<TourChapter> _chapters = const [];
  int _currentChapterIndex = 0;
  bool _initialized = false;
  int _lastChapterIndexForMeasure = -1;
  int _remeasureCount = 0;

  late final AnimationController _stepFadeController;
  late final Animation<double> _stepFadeAnimation;

  @override
  void initState() {
    super.initState();
    _stepFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _stepFadeAnimation = CurvedAnimation(
      parent: _stepFadeController,
      curve: Curves.easeOutCubic,
    );
    _stepFadeController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _chapters = TourChapters.getChapters(context);
      // Ensure initial tab matches first chapter safely after frame completes
      if (_chapters.isNotEmpty && _chapters[0].targetTabIndex != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onSwitchTab?.call(_chapters[0].targetTabIndex!);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _stepFadeController.dispose();
    super.dispose();
  }

  TourChapter get _currentChapter => _chapters.isNotEmpty
      ? _chapters[_currentChapterIndex]
      : const TourChapter(
          id: 0,
          badgeText: '',
          title: '',
          description: '',
          isBrandScreen: true,
        );

  void _nextChapter() {
    if (_currentChapter.isFinal || _currentChapterIndex >= _chapters.length - 1) {
      _finishTour();
      return;
    }

    _stepFadeController.reverse().then((_) {
      if (!mounted) return;
      setState(() {
        _currentChapterIndex++;
      });
      // Switch app tab if chapter targets another tab
      final nextTab = _currentChapter.targetTabIndex;
      if (nextTab != null) {
        widget.onSwitchTab?.call(nextTab);
        _remeasureCount = 0;
        for (final delay in [40, 120, 240, 400]) {
          Future.delayed(Duration(milliseconds: delay), () {
            if (mounted) setState(() {});
          });
        }
      }
      _stepFadeController.forward();
    });
  }

  void _previousChapter() {
    if (_currentChapterIndex <= 0) return;

    _stepFadeController.reverse().then((_) {
      if (!mounted) return;
      setState(() {
        _currentChapterIndex--;
      });
      final prevTab = _currentChapter.targetTabIndex;
      if (prevTab != null) {
        widget.onSwitchTab?.call(prevTab);
        _remeasureCount = 0;
        for (final delay in [40, 120, 240, 400]) {
          Future.delayed(Duration(milliseconds: delay), () {
            if (mounted) setState(() {});
          });
        }
      }
      _stepFadeController.forward();
    });
  }

  void _finishTour() {
    HapticFeedback.heavyImpact().catchError((_) {});
    TourService.markComplete();
    widget.onCompleted();
    // Return to Dashboard on completion
    widget.onSwitchTab?.call(0);
  }

  void _skipTour() {
    HapticFeedback.lightImpact().catchError((_) {});
    TourService.markComplete();
    widget.onCompleted();
    widget.onSwitchTab?.call(0);
  }

  RRect? _resolveTargetRRect(BuildContext context, TourChapter chapter) {
    if (chapter.isBrandScreen) return null;

    if (_lastChapterIndexForMeasure != _currentChapterIndex) {
      _lastChapterIndexForMeasure = _currentChapterIndex;
      _remeasureCount = 0;
    }

    Rect? targetRect;
    double cornerRadius = chapter.targetCornerRadius;

    final candidateKeys = <GlobalKey>[
      if (chapter.targetWidgetKey != null) chapter.targetWidgetKey!,
      if (chapter.candidateKeys != null) ...chapter.candidateKeys!,
    ];

    for (final key in candidateKeys) {
      final currentCtx = key.currentContext;
      if (currentCtx != null) {
        final renderObject = currentCtx.findRenderObject();
        if (renderObject is RenderBox && renderObject.attached && renderObject.hasSize) {
          final offset = renderObject.localToGlobal(Offset.zero);
          final size = renderObject.size;
          if (size.width > 0 && size.height > 0) {
            targetRect = Rect.fromLTWH(
              offset.dx - 4,
              offset.dy - 4,
              size.width + 8,
              size.height + 8,
            );
            // Match the exact button shape (16px squircle radius for both FAB and Add buttons)
            cornerRadius = chapter.targetCornerRadius;
            break;
          }
        }
      }
    }

    // Keep actively attempting to resolve live mounted target during transition window
    if (targetRect == null && _remeasureCount < 30) {
      _remeasureCount++;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }

    targetRect ??= chapter.fallbackRect;
    if (targetRect == null) return null;

    return RRect.fromRectAndRadius(
      targetRect,
      Radius.circular(cornerRadius),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    final targetRRect = _resolveTargetRRect(context, _currentChapter);
    final targetRect = targetRRect?.outerRect;

    // Determine bubble placement (above or below target)
    final bool isTargetInTopHalf = targetRect != null && targetRect.center.dy < (screenSize.height * 0.45);
    final bool isTargetBottomRight = targetRect != null &&
        targetRect.center.dy > (screenSize.height * 0.65) &&
        targetRect.center.dx > (screenSize.width * 0.55);
    final bool isBrandScreen = _currentChapter.isBrandScreen;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _skipTour();
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // 1. Liquid Gold Morphing Spotlight Cutout (Crystal-clear target, dark background)
            Positioned.fill(
              child: MorphingSpotlight(
                targetRRect: targetRRect,
                scrimOpacity: isBrandScreen ? 0.88 : 0.78,
              ),
            ),

            // 2. Active Visual Effects Layer (Sparkles, Laser Scan, Confetti)
            Positioned.fill(
              child: FxLayer(
                fxType: _currentChapter.fx,
                targetRect: targetRect,
              ),
            ),

            // 3. Main Narrative Content (Mascots + Luxury Speech Bubble)
            // Bottom padding guarantees 100% zero overlap with the TourControls
            Positioned.fill(
              child: FadeTransition(
                opacity: _stepFadeAnimation,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topPadding, 20, bottomPadding + 130),
                  child: _buildNarrativeContent(
                    isBrandScreen: isBrandScreen,
                    isTargetInTopHalf: isTargetInTopHalf,
                    screenHeight: screenSize.height,
                  ),
                ),
              ),
            ),

            // 4. Bottom Navigation Controls (Includes clean underlined Skip Tour button)
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomPadding + 16,
              child: TourControls(
                currentChapter: _currentChapterIndex,
                totalChapters: _chapters.isEmpty ? 1 : _chapters.length,
                isFinalStep: _currentChapter.isFinal,
                avoidBottomRightTarget: isTargetBottomRight,
                onNext: _nextChapter,
                onBack: _previousChapter,
                onSkip: _skipTour,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getEffectiveDescription(TourChapter chapter) {
    if (chapter.id == 3) {
      // Expenses chapter: detect if FAB or empty add button is present
      final isFabVisible = TourRegistry.expensesFabKey.currentContext != null;
      if (isFabVisible) {
        return 'All personal and household expenses live here. Filter by category, view monthly trends, or tap **+** to log an expense in seconds.';
      }
    } else if (chapter.id == 4) {
      // Chores chapter: detect if FAB or empty add button is present
      final isFabVisible = TourRegistry.choresFabKey.currentContext != null;
      if (isFabVisible) {
        return 'Assign chores, set rotating turns, and sync reminders with your household calendar. Tap **+** anytime to schedule tasks and track rotations!';
      }
    }
    return chapter.description;
  }

  Widget _buildNarrativeContent({
    required bool isBrandScreen,
    required bool isTargetInTopHalf,
    required double screenHeight,
  }) {
    final effectiveDescription = _getEffectiveDescription(_currentChapter);

    if (isBrandScreen) {
      // Welcome and Final Celebration layouts: Centered Mascots proudly above bubble
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          MascotStage(
            layout: _currentChapter.mascotLayout,
            noteyPose: _currentChapter.noteyPose,
            twinsPose: _currentChapter.twinsPose,
            gemmyPose: _currentChapter.gemmyPose,
          ),
          const SizedBox(height: 18),
          TourBubble(
            badgeText: _currentChapter.badgeText,
            title: _currentChapter.title,
            description: effectiveDescription,
            isPointingDown: false,
            tailXOffset: 120,
          ),
        ],
      );
    }

    if (isTargetInTopHalf) {
      // Spotlight is near top -> Mascot stands proudly above bubble, bubble points UP
      return Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              MascotStage(
                layout: _currentChapter.mascotLayout,
                noteyPose: _currentChapter.noteyPose,
                twinsPose: _currentChapter.twinsPose,
                gemmyPose: _currentChapter.gemmyPose,
              ),
            ],
          ),
          const SizedBox(height: 8),
          TourBubble(
            badgeText: _currentChapter.badgeText,
            title: _currentChapter.title,
            description: effectiveDescription,
            isPointingDown: false,
            tailXOffset: 80,
          ),
        ],
      );
    } else {
      // Spotlight is near bottom (e.g. FAB) -> Mascot & Bubble sit in upper half, bubble points DOWN
      return Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MascotStage(
                layout: _currentChapter.mascotLayout,
                noteyPose: _currentChapter.noteyPose,
                twinsPose: _currentChapter.twinsPose,
                gemmyPose: _currentChapter.gemmyPose,
              ),
            ],
          ),
          const SizedBox(height: 8),
          TourBubble(
            badgeText: _currentChapter.badgeText,
            title: _currentChapter.title,
            description: effectiveDescription,
            isPointingDown: true,
            tailXOffset: 240,
          ),
        ],
      );
    }
  }
}
