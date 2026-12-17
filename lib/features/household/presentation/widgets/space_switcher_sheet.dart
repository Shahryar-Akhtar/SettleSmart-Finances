import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:flutter_animate/flutter_animate.dart';

class SpaceSwitcherSheet {
  static void show(BuildContext context) {
    if (!GuestGuard.isAuthenticated(context)) {
      SignUpBottomSheet.show(context);
      return;
    }
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(28),
            ),
            clipBehavior: Clip.antiAlias,
            elevation: 8,
            child: BlocBuilder<HouseholdBloc, HouseholdState>(
              builder: (context, state) {
                if (state is! HouseholdsLoaded) {
                  return const SizedBox(
                    height: 100,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final isDark = Theme.of(context).brightness == Brightness.dark;
                final Color brandColor = isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332);
                final Color activeBg = isDark
                    ? const Color(0xFF047857).withValues(alpha: 0.15)
                    : const Color(0xFF1B4332).withValues(alpha: 0.08);

                return SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Text(
                          'Switch Space',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const Divider(height: 1),
                      ...(List.of(state.households)..sort((a, b) {
                            if (a.isPersonal && !b.isPersonal) return -1;
                            if (!a.isPersonal && b.isPersonal) return 1;
                            return a.name.toLowerCase().compareTo(
                              b.name.toLowerCase(),
                            );
                          }))
                          .map((h) {
                            final isSelected = h.id == state.activeHouseholdId;
                            return InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                if (!isSelected) {
                                  context.read<HouseholdBloc>().add(
                                    SetActiveHouseholdEvent(h.id),
                                  );
                                }
                                Navigator.pop(sheetContext);
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isSelected ? activeBg : Colors.transparent,
                                  border: isSelected
                                      ? Border(
                                          left: BorderSide(
                                            color: brandColor,
                                            width: 4,
                                          ),
                                        )
                                      : const Border(
                                          left: BorderSide(
                                            color: Colors.transparent,
                                            width: 4,
                                          ),
                                        ),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: ListTile(
                                    leading: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        gradient: isSelected
                                            ? LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: isDark
                                                    ? const [Color(0xFF064E3B), Color(0xFF047857)]
                                                    : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                                              )
                                            : null,
                                        color: isSelected
                                            ? null
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: isSelected
                                            ? [
                                                BoxShadow(
                                                  color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.2),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: Icon(
                                        h.isPersonal
                                            ? Icons.person
                                            : Icons.home_work_rounded,
                                        color: isSelected
                                            ? Colors.white
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                    ),
                                    title: Text(
                                      h.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isSelected
                                            ? brandColor
                                            : null,
                                      ),
                                    ),
                                    trailing: isSelected
                                        ? Icon(
                                            Icons.check_circle_rounded,
                                            color: brandColor,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            );
                          }),
                      const SizedBox(height: 24),
                    ],
                  ),
                );
              },
            ),
          ),
        ).animate().fadeIn(duration: 300.ms);
      },
    );
  }
}
