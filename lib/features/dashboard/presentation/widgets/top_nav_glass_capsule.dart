import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:homehq/core/widgets/app_avatar.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/household/presentation/widgets/space_switcher_sheet.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';

/// Floating Glass Capsule top navigation bar.
///
/// Houses 4 core functionalities in a unified luxury capsule:
/// 1. Profile Avatar (left, with fine gold ring)
/// 2. Centred Space Switcher (middle, with tiny SPACE label & safe overflow truncation)
/// 3. Notification Bell (right-middle, with gold counter badge)
/// 4. Settings Gear (far right)
class TopNavGlassCapsule extends StatelessWidget {
  final String? userPhotoUrl;
  final String userName;
  final String spaceName;
  final bool isPersonalSpace;
  final Future<int>? choreCountFuture;
  final VoidCallback? onNotificationTapped;
  final VoidCallback? onSettingsTapped;
  final VoidCallback? onProfileTapped;
  final VoidCallback? onSpaceTapped;

  const TopNavGlassCapsule({
    super.key,
    required this.userPhotoUrl,
    required this.userName,
    required this.spaceName,
    this.isPersonalSpace = false,
    this.choreCountFuture,
    this.onNotificationTapped,
    this.onSettingsTapped,
    this.onProfileTapped,
    this.onSpaceTapped,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final effectiveSpaceName =
        spaceName.trim().isEmpty ? 'Personal' : spaceName.trim();

    // Palette tuned to match the screenshot's luxury glass capsule with fine gold highlight
    final capsuleBgColor = isDark
        ? const Color(0xFF141E1B).withValues(alpha: 0.88)
        : Colors.white.withValues(alpha: 0.92);

    final capsuleBorderColor = isDark
        ? const Color(0xFFE5B869).withValues(alpha: 0.32)
        : const Color(0xFFD97706).withValues(alpha: 0.30);

    final actionBtnBg = isDark
        ? const Color(0xFF1E2825)
        : const Color(0xFFF3F4F6);

    final actionBtnBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    final iconColor = isDark
        ? const Color(0xFFE5E7EB)
        : const Color(0xFF374151);

    const goldAccent = Color(0xFFE5B869);

    return ClipRRect(
      borderRadius: BorderRadius.circular(42),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: capsuleBgColor,
            borderRadius: BorderRadius.circular(42),
            border: Border.all(
              color: capsuleBorderColor,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.08),
                blurRadius: 18,
                offset: const Offset(0, 4),
              ),
              if (isDark)
                BoxShadow(
                  color: goldAccent.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, -1),
                ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Profile Avatar (Left)
              GestureDetector(
                key: TourRegistry.profileAvatarKey,
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (onProfileTapped != null) {
                    onProfileTapped!();
                  } else {
                    context.push('/profile');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: goldAccent,
                      width: 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: goldAccent.withValues(alpha: 0.35),
                        blurRadius: 8,
                        spreadRadius: 0.5,
                      ),
                    ],
                  ),
                  child: AppAvatar(
                    photoUrl: userPhotoUrl,
                    name: userName,
                    radius: 23,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // 2. Centred Space Switcher (Middle)
              Expanded(
                child: Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      if (onSpaceTapped != null) {
                        onSpaceTapped!();
                        return;
                      }
                      if (!GuestGuard.isAuthenticated(context)) {
                        SignUpBottomSheet.show(context);
                        return;
                      }
                      SpaceSwitcherSheet.show(context);
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'SPACE',
                          style: TextStyle(
                            fontSize: 10.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                            color: isDark
                                ? const Color(0xFF9CA3AF)
                                : const Color(0xFF6B7280),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isPersonalSpace
                                  ? Icons.lock_outline_rounded
                                  : Icons.home_outlined,
                              size: 15,
                              color: goldAccent,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                effectiveSpaceName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFFF5EFE0)
                                      : const Color(0xFF1F2937),
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 17,
                              color: goldAccent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // 3. Notification Bell Icon with Badge (Right-middle)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  if (onNotificationTapped != null) {
                    onNotificationTapped!();
                  } else {
                    await context.push('/notifications');
                  }
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: actionBtnBg,
                    border: Border.all(
                      color: actionBtnBorder,
                      width: 1.0,
                    ),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.notifications_outlined,
                        size: 21,
                        color: iconColor,
                      ),
                      if (choreCountFuture != null)
                        FutureBuilder<int>(
                          future: choreCountFuture,
                          builder: (context, snapshot) {
                            final count = snapshot.data ?? 0;
                            if (count <= 0) return const SizedBox.shrink();
                            return Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 17,
                                  minHeight: 17,
                                ),
                                decoration: BoxDecoration(
                                  color: goldAccent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF141E1B)
                                        : Colors.white,
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: goldAccent.withValues(alpha: 0.35),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  count > 99 ? '99+' : '$count',
                                  style: const TextStyle(
                                    color: Color(0xFF111827),
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // 4. Settings Gear Icon (Far Right)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (onSettingsTapped != null) {
                    onSettingsTapped!();
                  } else {
                    context.push('/settings');
                  }
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: actionBtnBg,
                    border: Border.all(
                      color: actionBtnBorder,
                      width: 1.0,
                    ),
                  ),
                  child: Icon(
                    Icons.settings_outlined,
                    size: 21,
                    color: iconColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A luxury pinned sliver header delegate for [TopNavGlassCapsule].
///
/// Keeps the floating glass capsule permanently fixed at the top of the dashboard
/// while scrollable cards glide underneath it with soft background dimming.
class PinnedTopNavHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  PinnedTopNavHeaderDelegate({
    required this.child,
    this.height = 86.0,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF070B0D) : const Color(0xFFF9FAFB);

    return Container(
      height: height,
      color: overlapsContent
          ? bgColor.withValues(alpha: 0.92)
          : Colors.transparent,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant PinnedTopNavHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}
