import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/theme/app_colors.dart';
import '../../domain/entities/chore.dart';

class ChoreCard extends StatelessWidget {
  final Chore chore;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final bool canDelete;

  const ChoreCard({
    super.key,
    required this.chore,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
    this.canDelete = true,
  });

  String _formatDueDate(DateTime dueDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final diff = dueDay.difference(today).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    if (diff < -1) return '${-diff}d overdue';
    if (diff > 1 && diff <= 6) return 'In $diff days';
    return DateFormat.MMMd().format(dueDate);
  }

  String _formatAssigneeName(String raw) {
    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return raw.trim();
    if (parts.length == 1) return parts.first;
    if (parts.length == 2) return '${parts[0]}, ${parts[1]}';
    final firstName = parts.first.split(' ').first;
    return '$firstName, +${parts.length - 1} others';
  }

  void _showAssigneesModal(BuildContext context, String rawNames, String title) {
    final theme = Theme.of(context);
    final members = rawNames
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.group_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Assigned Members',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...members.map(
                (name) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.2),
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Assigned',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompleted = chore.isCompleted;

    return Dismissible(
      key: ValueKey(chore.id),
      direction: canDelete ? DismissDirection.horizontal : DismissDirection.startToEnd,
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          if (canDelete) {
            onDelete();
          }
          return false;
        } else {
          onToggle();
          return false;
        }
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981),
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 24),
        child: Row(
          children: [
            Icon(
              isCompleted ? Icons.undo_rounded : Icons.check_circle_rounded,
              color: Colors.white,
              size: 26,
            ),
            const SizedBox(width: 8),
            Text(
              isCompleted ? 'Mark Active' : 'Complete',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: canDelete
          ? Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.error,
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Delete',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ],
              ),
            )
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isCompleted
              ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45)
              : chore.isOverdue
                  ? theme.colorScheme.errorContainer.withValues(alpha: 0.08)
                  : theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppColors.shadowLevel1(theme.brightness),
          border: Border.all(
            color: isCompleted
                ? const Color(0xFF10B981).withValues(alpha: 0.25)
                : chore.isOverdue
                    ? theme.colorScheme.error.withValues(alpha: 0.4)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
            width: chore.isOverdue && !isCompleted ? 1.2 : 1.0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Dedicated leading checkbox area with generous 58px hit zone
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      onToggle();
                    },
                    splashColor: (isCompleted
                            ? Colors.grey
                            : const Color(0xFF10B981))
                        .withValues(alpha: 0.15),
                    highlightColor: Colors.transparent,
                    child: Container(
                      width: 58,
                      alignment: Alignment.center,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutBack,
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: isCompleted
                              ? const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF10B981),
                                    Color(0xFF059669),
                                  ],
                                )
                              : null,
                          color: isCompleted
                              ? null
                              : theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.35),
                          border: Border.all(
                            color: isCompleted
                                ? const Color(0xFF10B981)
                                : chore.isOverdue
                                    ? theme.colorScheme.error
                                        .withValues(alpha: 0.6)
                                    : theme.colorScheme.outline
                                        .withValues(alpha: 0.5),
                            width: 2.2,
                          ),
                          boxShadow: isCompleted
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.4),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: isCompleted
                            ? const Center(
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 19,
                                  color: Colors.white,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
                // Subtle vertical divider separating checkbox from card body
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  color:
                      theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
                ),
                // Rest of card body: Tap to View / Edit
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      onLongPress: canDelete
                          ? () {
                              showModalBottomSheet<void>(
                                context: context,
                                builder: (ctx) => SafeArea(
                                  child: Wrap(
                                    children: [
                                      ListTile(
                                        leading: Icon(
                                          Icons.delete_outline_rounded,
                                          color: theme.colorScheme.error,
                                        ),
                                        title: Text(
                                          'Delete Chore',
                                          style: TextStyle(
                                            color: theme.colorScheme.error,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        onTap: () {
                                          Navigator.pop(ctx);
                                          onDelete();
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Title row
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          chore.title,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            decoration: isCompleted
                                                ? TextDecoration.lineThrough
                                                : null,
                                            color: isCompleted
                                                ? theme.colorScheme
                                                    .onSurfaceVariant
                                                    .withValues(alpha: 0.5)
                                                : theme.colorScheme.onSurface,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (chore.reminderTime != null)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(left: 6),
                                          child: Icon(
                                            Icons.notifications_active_rounded,
                                            size: 15,
                                            color: theme.colorScheme.primary
                                                .withValues(alpha: 0.8),
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (chore.description != null &&
                                      chore.description!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      chore.description!.trim(),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: theme
                                            .colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.65),
                                        fontSize: 12.5,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  // Badges row
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      // Frequency pill
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme
                                              .colorScheme.secondaryContainer
                                              .withValues(alpha: 0.6),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.repeat_rounded,
                                              size: 11,
                                              color: theme.colorScheme
                                                  .onSecondaryContainer,
                                            ),
                                            const SizedBox(width: 3.5),
                                            Text(
                                              chore.frequency.name[0]
                                                      .toUpperCase() +
                                                  chore.frequency.name
                                                      .substring(1),
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSecondaryContainer,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 10.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Due date pill
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: (chore.isOverdue &&
                                                  !isCompleted)
                                              ? theme.colorScheme.errorContainer
                                                  .withValues(alpha: 0.6)
                                              : (chore.isDueToday &&
                                                      !isCompleted)
                                                  ? theme.colorScheme
                                                      .primaryContainer
                                                      .withValues(alpha: 0.6)
                                                  : theme.colorScheme
                                                      .surfaceContainerHighest
                                                      .withValues(alpha: 0.5),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.schedule_rounded,
                                              size: 11,
                                              color: (chore.isOverdue &&
                                                      !isCompleted)
                                                  ? theme.colorScheme.error
                                                  : (chore.isDueToday &&
                                                          !isCompleted)
                                                      ? theme
                                                          .colorScheme.primary
                                                      : theme.colorScheme
                                                          .onSurfaceVariant
                                                          .withValues(
                                                              alpha: 0.7),
                                            ),
                                            const SizedBox(width: 3.5),
                                            Text(
                                              _formatDueDate(chore.dueDate),
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: (chore.isOverdue &&
                                                        !isCompleted)
                                                    ? theme.colorScheme.error
                                                    : (chore.isDueToday &&
                                                            !isCompleted)
                                                        ? theme
                                                            .colorScheme.primary
                                                        : theme
                                                            .colorScheme
                                                            .onSurfaceVariant
                                                            .withValues(
                                                                alpha: 0.75),
                                                fontWeight: (chore.isOverdue ||
                                                            chore.isDueToday) &&
                                                        !isCompleted
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                fontSize: 10.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Assignee pill
                                      if (chore.assignedToName != null &&
                                          chore.assignedToName!
                                              .trim()
                                              .isNotEmpty)
                                        InkWell(
                                          onTap: () => _showAssigneesModal(
                                            context,
                                            chore.assignedToName!,
                                            chore.title,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Tooltip(
                                            message: chore.assignedToName!.trim(),
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth: 240,
                                              ),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: theme.colorScheme
                                                      .surfaceContainerHighest
                                                      .withValues(alpha: 0.4),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.person_outline_rounded,
                                                      size: 11,
                                                      color: theme.colorScheme
                                                          .onSurfaceVariant
                                                          .withValues(alpha: 0.7),
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Flexible(
                                                      child: Text(
                                                        _formatAssigneeName(
                                                          chore.assignedToName!,
                                                        ),
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow.ellipsis,
                                                        style: theme
                                                            .textTheme.labelSmall
                                                            ?.copyWith(
                                                          color: theme.colorScheme
                                                              .onSurfaceVariant
                                                              .withValues(
                                                                  alpha: 0.75),
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 13,
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.35),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
