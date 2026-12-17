import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/budget_tour_chapters.dart';
import '../domain/models/tour_step.dart';
import '../services/tour_service.dart';
import 'fx/fx_layer.dart';
import 'mascots/mascot_stage.dart';
import 'widgets/morphing_spotlight.dart';
import 'widgets/tour_bubble.dart';
import 'widgets/tour_controls.dart';

/// Full-screen interactive walkthrough overlay for the Smart Budget Hub.
///
/// Features:
/// - Liquid-gold morphing spotlight cutout
/// - Auto-scrolls scrollable content to bring offscreen targets smoothly into view
/// - Dynamic target anchoring with mathematical guarantee of zero overlap
/// - Visual effects (confetti, sparkles, gem twinkles)
/// - Scaled vector mascots (Notey, Gemmy, Twins)
/// - Clean bottom navigation controls with skip tour support
class BudgetTourOverlay extends StatefulWidget {
  final VoidCallback onCompleted;
  final ScrollController? scrollController;

  const BudgetTourOverlay({
    super.key,
    required this.onCompleted,
    this.scrollController,
  });

  @override
  State<BudgetTourOverlay> createState() => _BudgetTourOverlayState();
}

class _BudgetTourOverlayState extends State<BudgetTourOverlay>
    with SingleTickerProviderStateMixin {
  List<TourChapter> _chapters = const [];
  int _currentChapterIndex = 0;
  bool _initialized = false;
  late final AnimationController _stepFadeController;
  late final Animation<double> _stepFadeAnimation;

  @override
  void initState() {
    super.initState();
    widget.scrollController?.addListener(_onScroll);
    _stepFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _stepFadeAnimation = CurvedAnimation(
      parent: _stepFadeController,
      curve: Curves.easeOutCubic,
    );
    _stepFadeController.forward();
  }

  void _onScroll() {
    if (mounted) {
      setState(() {});
    }
  }

  Animation<double>? _routeAnimation;

  void _onRouteAnimation() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeAnimation = ModalRoute.of(context)?.animation;
    if (routeAnimation != _routeAnimation) {
      _routeAnimation?.removeListener(_onRouteAnimation);
      _routeAnimation = routeAnimation;
      _routeAnimation?.addListener(_onRouteAnimation);
    }
    if (!_initialized) {
      _initialized = true;
      _chapters = BudgetTourChapters.getChapters(context);
      _scrollToCurrentTarget();

      // Trigger settling remeasures so route transitions or initial layout settle properly
      for (final delay in [40, 100, 200, 350, 500]) {
        Future.delayed(Duration(milliseconds: delay), () {
          if (mounted) setState(() {});
        });
      }
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeListener(_onRouteAnimation);
    widget.scrollController?.removeListener(_onScroll);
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

  void _scrollToCurrentTarget() {
    final key = _currentChapter.targetWidgetKey;
    if (key == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = key.currentContext;
      if (ctx != null) {
        final renderBox = ctx.findRenderObject();
        if (renderBox is RenderBox && renderBox.hasSize) {
          final pos = renderBox.localToGlobal(Offset.zero);
          final size = renderBox.size;
          final screenHeight = MediaQuery.sizeOf(context).height;
          final topSafe = MediaQuery.paddingOf(context).top + 60;
          final bottomSafe = screenHeight - (MediaQuery.paddingOf(context).bottom + 110);

          final isPartiallyOffscreen = (pos.dy < topSafe) || (pos.dy + size.height > bottomSafe);
          if (isPartiallyOffscreen) {
            final double alignment = _currentChapterIndex <= 4 ? 0.08 : 0.76;
            Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: alignment,
            );
          }
        }
      }
    });
  }

  void _nextChapter() {
    if (_currentChapter.isFinal || _currentChapterIndex >= _chapters.length - 1) {
      _finishTour();
      return;
    }
    _goToChapter(_currentChapterIndex + 1);
  }

  void _previousChapter() {
    if (_currentChapterIndex <= 0) return;
    _goToChapter(_currentChapterIndex - 1);
  }

  void _goToChapter(int targetIndex) {
    if (targetIndex < 0 || targetIndex >= _chapters.length) return;

    // Immediately update chapter so spotlight starts morphing to the new card
    setState(() {
      _currentChapterIndex = targetIndex;
    });

    _stepFadeController.forward(from: 0.0);

    final nextChapter = _chapters[targetIndex];
    final key = nextChapter.targetWidgetKey;
    final ctx = key?.currentContext;

    if (ctx != null) {
      final renderBox = ctx.findRenderObject();
      if (renderBox is RenderBox && renderBox.hasSize) {
        final pos = renderBox.localToGlobal(Offset.zero);
        final size = renderBox.size;
        final screenHeight = MediaQuery.sizeOf(context).height;
        final topSafe = MediaQuery.paddingOf(context).top + 60;
        final bottomSafe = screenHeight - (MediaQuery.paddingOf(context).bottom + 110);

        final isPartiallyOffscreen = (pos.dy < topSafe) || (pos.dy + size.height > bottomSafe);
        if (isPartiallyOffscreen) {
          final double alignment = targetIndex <= 4 ? 0.08 : 0.76;
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: alignment,
          );
        }
      }
    }
  }

  void _finishTour() {
    HapticFeedback.heavyImpact().catchError((_) {});
    TourService.markBudgetTourComplete();
    widget.onCompleted();
  }

  void _skipTour() {
    HapticFeedback.lightImpact().catchError((_) {});
    TourService.markBudgetTourComplete();
    widget.onCompleted();
  }

  RRect? _resolveTargetRRect(BuildContext context, TourChapter chapter) {
    if (chapter.isBrandScreen) return null;

    Rect? targetRect;
    if (chapter.targetWidgetKey != null) {
      final currentCtx = chapter.targetWidgetKey!.currentContext;
      if (currentCtx != null) {
        final renderObject = currentCtx.findRenderObject();
        if (renderObject is RenderBox && renderObject.attached && renderObject.hasSize) {
          final offset = renderObject.localToGlobal(Offset.zero);
          final size = renderObject.size;
          targetRect = Rect.fromLTWH(
            offset.dx - 4,
            offset.dy - 4,
            size.width + 8,
            size.height + 8,
          );
        }
      }
    }

    targetRect ??= chapter.fallbackRect;
    if (targetRect == null) return null;

    return RRect.fromRectAndRadius(
      targetRect,
      Radius.circular(chapter.targetCornerRadius),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    final targetRRect = _resolveTargetRRect(context, _currentChapter);
    final targetRect = targetRRect?.outerRect;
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
            // 1. Liquid Gold Morphing Spotlight Cutout
            Positioned.fill(
              child: MorphingSpotlight(
                targetRRect: targetRRect,
                scrimOpacity: isBrandScreen ? 0.88 : 0.78,
              ),
            ),

            // 2. Visual Effects Layer
            Positioned.fill(
              child: FxLayer(
                fxType: _currentChapter.fx,
                targetRect: targetRect,
              ),
            ),

            // 3. Narrative Mascot & Bubble Content
            if (isBrandScreen || targetRect == null)
              _buildBrandContent(bottomPadding)
            else
              _buildTargetAnchoredContent(
                screenSize: screenSize,
                topPadding: topPadding,
                bottomPadding: bottomPadding,
                targetRect: targetRect,
              ),

            // 4. Bottom Navigation Controls
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomPadding + 16,
              child: TourControls(
                currentChapter: _currentChapterIndex,
                totalChapters: _chapters.isEmpty ? 1 : _chapters.length,
                isFinalStep: _currentChapter.isFinal,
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

  Widget _buildBrandContent(double bottomPadding) {
    return Positioned.fill(
      child: FadeTransition(
        opacity: _stepFadeAnimation,
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPadding + 90),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MascotStage(
                  layout: _currentChapter.mascotLayout,
                  noteyPose: _currentChapter.noteyPose,
                  twinsPose: _currentChapter.twinsPose,
                  gemmyPose: _currentChapter.gemmyPose,
                  size: 140,
                ),
                const SizedBox(height: 18),
                TourBubble(
                  badgeText: _currentChapter.badgeText,
                  title: _currentChapter.title,
                  description: _currentChapter.description,
                  isPointingDown: false,
                  tailXOffset: 120,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTargetAnchoredContent({
    required Size screenSize,
    required double topPadding,
    required double bottomPadding,
    required Rect targetRect,
  }) {
    // Height allocated to bottom controls + safety margin
    final double controlsSafetyHeight = bottomPadding + 84;
    final double safeTop = topPadding + 8;
    final double safeBottom = screenSize.height - controlsSafetyHeight;

    // Available vertical gaps above and below the target rect
    final double spaceBelow = safeBottom - (targetRect.bottom + 12);
    final double spaceAbove = (targetRect.top - 12) - safeTop;

    // Prioritize placing below if there is comfortable breathing room (>= 220dp)
    // or if space below is greater than space above
    final bool placeBelow = spaceBelow >= 220 || spaceBelow >= spaceAbove;

    // Local tail offset targeting the center of the spotlighted widget
    // Bubble spans left: 16 to right: 16 (width = screenSize.width - 32)
    final double bubbleWidth = screenSize.width - 32;
    final double targetCenterLocalX = targetRect.center.dx - 16;
    final double safeTailX = targetCenterLocalX.clamp(36.0, bubbleWidth - 36.0);

    // Mascot alignment: place mascot opposite to tail so they don't visually crowd each other
    final Alignment mascotAlign = safeTailX < (bubbleWidth * 0.45)
        ? Alignment.centerRight
        : Alignment.centerLeft;

    final Widget narrativeCard = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (placeBelow) ...[
          // Mascot stands above the bubble on its shoulder
          Align(
            alignment: mascotAlign,
            child: MascotStage(
              layout: _currentChapter.mascotLayout,
              noteyPose: _currentChapter.noteyPose,
              twinsPose: _currentChapter.twinsPose,
              gemmyPose: _currentChapter.gemmyPose,
              size: 78,
            ),
          ),
          const SizedBox(height: 4),
          TourBubble(
            badgeText: _currentChapter.badgeText,
            title: _currentChapter.title,
            description: _currentChapter.description,
            isPointingDown: false,
            tailXOffset: safeTailX,
          ),
        ] else ...[
          // Mascot stands on top of bubble, bubble points down towards target below
          Align(
            alignment: mascotAlign,
            child: MascotStage(
              layout: _currentChapter.mascotLayout,
              noteyPose: _currentChapter.noteyPose,
              twinsPose: _currentChapter.twinsPose,
              gemmyPose: _currentChapter.gemmyPose,
              size: 78,
            ),
          ),
          const SizedBox(height: 4),
          TourBubble(
            badgeText: _currentChapter.badgeText,
            title: _currentChapter.title,
            description: _currentChapter.description,
            isPointingDown: true,
            tailXOffset: safeTailX,
          ),
        ],
      ],
    );

    if (placeBelow) {
      return Positioned(
        top: targetRect.bottom + 12,
        left: 16,
        right: 16,
        bottom: controlsSafetyHeight,
        child: FadeTransition(
          opacity: _stepFadeAnimation,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: narrativeCard,
          ),
        ),
      );
    } else {
      return Positioned(
        bottom: (screenSize.height - targetRect.top) + 12,
        left: 16,
        right: 16,
        top: safeTop,
        child: FadeTransition(
          opacity: _stepFadeAnimation,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            reverse: true,
            child: narrativeCard,
          ),
        ),
      );
    }
  }
}
