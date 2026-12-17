import 'package:flutter/material.dart';
import 'package:homehq/core/utils/image_utils.dart';
import 'package:flutter/services.dart';
import 'package:homehq/core/utils/currency_extension.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:intl/intl.dart';

class SplitSelector extends StatefulWidget {
  final SplitType splitType;
  final void Function(SplitType) onSplitTypeChanged;
  final Map<String, double> splits;
  final void Function(Map<String, double>) onSplitsChanged;
  final double totalAmount;
  final String currentUserId;
  final List<Map<String, String>> householdMembers;
  final String? currencySymbol;
  final NumberFormat? currencyFormatter;

  const SplitSelector({
    super.key,
    required this.splitType,
    required this.onSplitTypeChanged,
    required this.splits,
    required this.onSplitsChanged,
    required this.totalAmount,
    required this.currentUserId,
    required this.householdMembers,
    this.currencySymbol,
    this.currencyFormatter,
  });

  @override
  State<SplitSelector> createState() => _SplitSelectorState();
}

class _SplitSelectorState extends State<SplitSelector> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, double> _percentages = {};

  NumberFormat get _formatter => widget.currencyFormatter ?? context.currencyFormatter;
  String get _symbol => widget.currencySymbol ?? _formatter.currencySymbol;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  @override
  void didUpdateWidget(SplitSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.totalAmount != oldWidget.totalAmount && widget.splitType == SplitType.equal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.totalAmount != oldWidget.totalAmount && widget.splitType == SplitType.equal) {
          _recalculateEqual();
        }
      });
    } else if (widget.splitType == SplitType.percentage && oldWidget.splitType != SplitType.percentage) {
      _initPercentages();
    } else if (widget.splitType == SplitType.exact && oldWidget.splitType != SplitType.exact) {
      _initControllers();
    }
  }

  @override
  void dispose() {
    for (var controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _initControllers() {
    for (var member in widget.householdMembers) {
      final uid = member['uid']!;
      final amount = widget.splits[uid] ?? 0.0;
      _controllers[uid] ??= TextEditingController();
      if (widget.splitType == SplitType.exact || widget.splitType == SplitType.percentage) {
         _controllers[uid]!.text = amount > 0 ? amount.toStringAsFixed(2) : '';
      }
    }
  }
  
  void _initPercentages() {
     for (var member in widget.householdMembers) {
      final uid = member['uid']!;
      final amount = widget.splits[uid] ?? 0.0;
      _controllers[uid] ??= TextEditingController();
      if (widget.totalAmount > 0) {
        final pct = (amount / widget.totalAmount) * 100;
        _percentages[uid] = pct;
        _controllers[uid]!.text = pct > 0 ? pct.toStringAsFixed(1) : '';
      }
     }
  }

  void _recalculateEqual() {
    if (widget.householdMembers.isEmpty) return;
    
    final selectedCount = widget.splits.keys.length;
    if (selectedCount == 0) return;

    final amountPerPerson = widget.totalAmount / selectedCount;
    final newSplits = Map<String, double>.from(widget.splits);
    
    for (var key in newSplits.keys) {
      newSplits[key] = amountPerPerson;
    }
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onSplitsChanged(newSplits);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.householdMembers.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
        ),
        child: const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('Join a household to split expenses', style: TextStyle(color: Colors.grey)),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Split With',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildChip('No Split', SplitType.none),
                _buildChip('Equal', SplitType.equal),
                _buildChip('Exact', SplitType.exact),
                _buildChip('Percentage', SplitType.percentage),
              ],
            ),
            if (widget.splitType != SplitType.none) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 12),
              _buildSplitContent(),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildChip(String label, SplitType type) {
    final isSelected = widget.splitType == type;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onSplitTypeChanged(type);
        if (type == SplitType.equal) {
          final newSplits = <String, double>{};
          final amount = widget.householdMembers.isEmpty ? 0.0 : widget.totalAmount / widget.householdMembers.length;
          for (var member in widget.householdMembers) {
            newSplits[member['uid']!] = amount;
          }
          widget.onSplitsChanged(newSplits);
        } else if (type == SplitType.none) {
          widget.onSplitsChanged({});
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected
              ? (isDark
                  ? const LinearGradient(
                      colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : const LinearGradient(
                      colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ))
              : null,
          color: isSelected
              ? null
              : (isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? Colors.white.withValues(alpha: isDark ? 0.2 : 0.25)
                : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06)),
            width: 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected) ...[
              const Icon(
                Icons.check_rounded,
                size: 16,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? Colors.white
                    : (isDark ? Colors.white70 : const Color(0xFF475569)),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGradientAvatar(String name, String uid, [String? photoUrl]) {
    final colors = [
      Colors.blue, Colors.red, Colors.green, Colors.orange, Colors.purple, Colors.teal
    ];
    final color1 = colors[uid.hashCode % colors.length];
    
    return CircleAvatar(
      radius: 20,
      backgroundImage: getAvatarProvider(photoUrl),
      backgroundColor: photoUrl != null && photoUrl.isNotEmpty ? null : color1.shade300,
      child: photoUrl == null || photoUrl.isEmpty
          ? Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            )
          : null,
    );
  }

  Widget _buildSplitContent() {
    return Column(
      children: widget.householdMembers.map((member) {
        final uid = member['uid']!;
        final name = member['displayName'] ?? 'Unknown';
        final isMe = uid == widget.currentUserId;
        final displayName = isMe ? 'You' : name;

        final photoUrl = member['photoUrl'];
        final avatar = _buildGradientAvatar(displayName, uid, photoUrl);

        if (widget.splitType == SplitType.equal) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final luxuryColor = isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332);
          return Material(
            color: Colors.transparent,
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: luxuryColor,
              checkColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              secondary: avatar,
              title: Text(displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: widget.splits.containsKey(uid) 
                ? Text(_formatter.format(widget.splits[uid]!), style: TextStyle(color: luxuryColor, fontWeight: FontWeight.bold))
                : null,
              value: widget.splits.containsKey(uid),
              onChanged: (selected) {
                HapticFeedback.selectionClick();
                final newSplits = Map<String, double>.from(widget.splits);
                if (selected == true) {
                  newSplits[uid] = 0.0;
                } else {
                  newSplits.remove(uid);
                }

                // Immediately recalculate equal split among remaining active members
                final activeCount = newSplits.keys.length;
                if (activeCount > 0) {
                  final amountPerPerson = widget.totalAmount / activeCount;
                  for (final key in newSplits.keys) {
                    newSplits[key] = amountPerPerson;
                  }
                }
                widget.onSplitsChanged(newSplits);
              },
            ),
          );
        } else if (widget.splitType == SplitType.exact) {
          _controllers[uid] ??= TextEditingController();
          return Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: 12),
                Expanded(child: Text(displayName, style: const TextStyle(fontWeight: FontWeight.w600))),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _controllers[uid],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      prefixText: _symbol,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      isDense: true,
                    ),
                    onChanged: (val) {
                      final amount = double.tryParse(val) ?? 0.0;
                      final newSplits = Map<String, double>.from(widget.splits);
                      if (amount > 0) {
                         newSplits[uid] = amount;
                      } else {
                         newSplits.remove(uid);
                      }
                      widget.onSplitsChanged(newSplits);
                    },
                  ),
                )
              ],
            ),
          );
        } else if (widget.splitType == SplitType.percentage) {
          _controllers[uid] ??= TextEditingController();
          return Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: 12),
                Expanded(child: Text(displayName, style: const TextStyle(fontWeight: FontWeight.w600))),
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _controllers[uid],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      suffixText: '%',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      isDense: true,
                    ),
                    onChanged: (val) {
                      final pct = double.tryParse(val) ?? 0.0;
                      _percentages[uid] = pct;
                      
                      final newSplits = Map<String, double>.from(widget.splits);
                      if (pct > 0) {
                         newSplits[uid] = (pct / 100) * widget.totalAmount;
                      } else {
                         newSplits.remove(uid);
                      }
                      widget.onSplitsChanged(newSplits);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 70,
                  child: Text(
                    _formatter.format(widget.splits[uid] ?? 0.0),
                    style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.right,
                  ),
                )
              ],
            ),
          );
        }
        return const SizedBox.shrink();
      }).toList(),
    );
  }
}
