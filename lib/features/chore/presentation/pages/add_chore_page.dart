import 'dart:async';
import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/core/widgets/demo_account_banner.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:homehq/core/theme/app_colors.dart';
import '../../domain/entities/chore.dart';
import '../../data/models/chore_model.dart';
import '../bloc/chore_form_bloc.dart';
import '../bloc/chore_list_bloc.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/core/constants/app_constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AddChorePage extends StatelessWidget {
  final String activeHouseholdId;
  final String currentUserId;
  final Chore? chore;
  final List<Map<String, String>>? householdMembers;
  final bool isReadOnly;

  const AddChorePage({
    super.key,
    required this.activeHouseholdId,
    required this.currentUserId,
    this.chore,
    required this.householdMembers,
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => sl<ChoreFormBloc>(),
      child: _AddChoreForm(
        activeHouseholdId: activeHouseholdId,
        currentUserId: currentUserId,
        chore: chore,
        householdMembers: householdMembers ?? [],
        isReadOnly: isReadOnly,
      ),
    );
  }
}

class _AddChoreForm extends StatefulWidget {
  final String activeHouseholdId;
  final String currentUserId;
  final Chore? chore;
  final List<Map<String, String>> householdMembers;
  final bool isReadOnly;

  const _AddChoreForm({
    required this.activeHouseholdId,
    required this.currentUserId,
    this.chore,
    required this.householdMembers,
    this.isReadOnly = false,
  });

  @override
  State<_AddChoreForm> createState() => _AddChoreFormState();
}

class _AddChoreFormState extends State<_AddChoreForm> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late ChoreFrequency _frequency;
  late DateTime _dueDate;
  TimeOfDay? _reminderTime;
  late String _selectedHouseholdId;

  // Assignment state
  bool _isAnyone = true;
  Set<String> _selectedMemberIds = {};
  List<Map<String, String>> _spaceMembers = [];
  bool _isLoadingMembers = false;

  @override
  void initState() {
    super.initState();
    _selectedHouseholdId = widget.chore?.householdId ?? widget.activeHouseholdId;
    _titleController = TextEditingController(text: widget.chore?.title ?? '');
    _descController = TextEditingController(text: widget.chore?.description ?? '');
    _frequency = widget.chore?.frequency ?? ChoreFrequency.once;
    _dueDate = widget.chore?.dueDate ?? DateTime.now();
    _reminderTime = widget.chore?.reminderTime;

    // Seed initial members from passed list
    _spaceMembers = List<Map<String, String>>.from(widget.householdMembers);

    // Initialize assignment state from chore or defaults
    if (widget.chore != null) {
      final aName = (widget.chore!.assignedToName ?? '').trim().toLowerCase();
      final aTo = widget.chore!.assignedTo.trim().toLowerCase();
      if (aName == 'anyone' || aTo == 'anyone' || (aTo.isEmpty && widget.chore!.rotationList.isEmpty)) {
        _isAnyone = true;
        _selectedMemberIds = {};
      } else {
        _isAnyone = false;
        if (widget.chore!.rotationList.isNotEmpty) {
          _selectedMemberIds = widget.chore!.rotationList.toSet();
        } else if (widget.chore!.assignedTo.isNotEmpty) {
          _selectedMemberIds = {widget.chore!.assignedTo};
        }
      }
    } else {
      _isAnyone = true;
      _selectedMemberIds = widget.currentUserId.isNotEmpty ? {widget.currentUserId} : {};
    }

    _loadMembersForSelectedSpace();
  }

  Future<void> _loadMembersForSelectedSpace() async {
    if (_selectedHouseholdId.isEmpty) return;
    if (_selectedHouseholdId == 'demo') {
      if (mounted) {
        setState(() {
          _spaceMembers = [
            {
              'uid': 'guest_user',
              'displayName': 'Guest User',
              'email': '',
              'photoUrl': '',
            }
          ];
          _isLoadingMembers = false;
        });
      }
      return;
    }
    setState(() => _isLoadingMembers = true);
    try {
      final supabase = Supabase.instance.client;
      final res = await supabase
          .from('household_members')
          .select('user_id, role, profiles(id, display_name, email, photo_url)')
          .eq('household_id', _selectedHouseholdId);

      final List<Map<String, String>> loaded = [];
      for (final item in (res as List)) {
        final profile = item['profiles'] as Map<String, dynamic>?;
        final uid = (item['user_id'] as String?) ?? '';
        final name = (profile?['display_name'] as String?) ?? (uid == widget.currentUserId ? 'You' : 'Member');
        final email = (profile?['email'] as String?) ?? '';
        final photoUrl = (profile?['photo_url'] as String?) ?? '';
        if (uid.isNotEmpty) {
          loaded.add({
            'uid': uid,
            'displayName': name,
            'email': email,
            'photoUrl': photoUrl,
          });
        }
      }

      // If loaded is empty or doesn't have current user, ensure at least the current user is added
      if (loaded.isEmpty && widget.currentUserId.isNotEmpty) {
        final user = supabase.auth.currentUser;
        final myName = (user?.userMetadata?['display_name'] as String?) ?? 'You';
        final photoUrl = (user?.userMetadata?['avatar_url'] as String?) ?? '';
        loaded.add({
          'uid': widget.currentUserId,
          'displayName': myName,
          'email': user?.email ?? '',
          'photoUrl': photoUrl,
        });
      }

      if (mounted) {
        setState(() {
          _spaceMembers = loaded;
          _isLoadingMembers = false;
          // Sanitize _selectedMemberIds: ensure only members belonging to this space remain selected
          final validUids = loaded.map((m) => m['uid']!).toSet();
          _selectedMemberIds.removeWhere((id) => !validUids.contains(id));
          // If in specific mode and no member selected, default to current user (or first member)
          if (!_isAnyone && _selectedMemberIds.isEmpty) {
            if (validUids.contains(widget.currentUserId)) {
              _selectedMemberIds.add(widget.currentUserId);
            } else if (validUids.isNotEmpty) {
              _selectedMemberIds.add(validUids.first);
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingMembers = false);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_selectedHouseholdId.isEmpty) {
      final hState = context.read<HouseholdBloc>().state;
      if (hState is HouseholdsLoaded && hState.activeHouseholdId != null) {
        _selectedHouseholdId = hState.activeHouseholdId!;
        _loadMembersForSelectedSpace();
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    unawaited(HapticFeedback.selectionClick());
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (!mounted) return;
    if (picked != null && picked != _dueDate) {
      unawaited(HapticFeedback.selectionClick());
      setState(() {
        _dueDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    unawaited(HapticFeedback.selectionClick());
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (!mounted) return;
    if (picked != null) {
      unawaited(HapticFeedback.selectionClick());
      setState(() {
        _reminderTime = picked;
      });
    }
  }

  Future<void> _submit() async {
    try {
      if (!(_formKey.currentState?.validate() ?? false)) return;

      final canProceed = await OfflineGuard.check(context, featureName: 'Create or edit chores');
      if (!canProceed) return;
      if (!mounted) return;
      final hState = context.read<HouseholdBloc>().state;
      final effectiveHouseholdId = (hState is HouseholdsLoaded && hState.households.isNotEmpty)
          ? (hState.households.any((item) => item.id == _selectedHouseholdId)
              ? _selectedHouseholdId
              : hState.households.first.id)
          : _selectedHouseholdId;
      final h = (hState is HouseholdsLoaded)
          ? hState.households.where((item) => item.id == effectiveHouseholdId).firstOrNull
          : null;
      final isPersonal = h != null
          ? (h.isPersonal || h.name.trim().toLowerCase() == 'personal')
          : false;

      if (!isPersonal && !_isAnyone && _selectedMemberIds.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Please select at least one person to assign this chore to.'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        return;
      }

      unawaited(HapticFeedback.lightImpact());
      final now = DateTime.now();
      String? assignedName;
      List<String> rotation = [];
      String actualAssignedTo = '';

      if (isPersonal) {
        actualAssignedTo = widget.currentUserId;
        assignedName = 'You';
        rotation = [widget.currentUserId];
      } else if (_isAnyone) {
        assignedName = 'Anyone';
        actualAssignedTo = widget.currentUserId.isNotEmpty
            ? widget.currentUserId
            : (_spaceMembers.isNotEmpty ? _spaceMembers.first['uid']! : '');
        rotation = _spaceMembers.isNotEmpty
            ? _spaceMembers.map((m) => m['uid']!).toList()
            : (widget.currentUserId.isNotEmpty ? [widget.currentUserId] : []);
      } else if (_selectedMemberIds.length == 1) {
        final uid = _selectedMemberIds.first;
        final member = _spaceMembers.firstWhere(
          (m) => m['uid'] == uid,
          orElse: () => {'uid': uid, 'displayName': uid == widget.currentUserId ? 'You' : 'Member'},
        );
        actualAssignedTo = uid;
        assignedName = member['displayName'];
        rotation = [uid];
      } else {
        // Multiple selected members
        final names = _selectedMemberIds.map((uid) {
          final m = _spaceMembers.firstWhere(
            (m) => m['uid'] == uid,
            orElse: () => {'uid': uid, 'displayName': uid == widget.currentUserId ? 'You' : 'Member'},
          );
          return m['displayName'] ?? (uid == widget.currentUserId ? 'You' : 'Member');
        }).toList();
        actualAssignedTo = _selectedMemberIds.first;
        assignedName = names.join(', ');
        rotation = _selectedMemberIds.toList();
      }

      if (actualAssignedTo.isEmpty && widget.currentUserId.isNotEmpty) {
        actualAssignedTo = widget.currentUserId;
        assignedName ??= 'You';
      }

      if (!isPersonal && assignedName != null) {
        final currentUserName = Supabase.instance.client.auth.currentUser?.userMetadata?['display_name'] as String? ??
            Supabase.instance.client.auth.currentUser?.userMetadata?['full_name'] as String?;
        if (currentUserName != null && currentUserName.trim().isNotEmpty) {
          assignedName = assignedName
              .split(',')
              .map((n) => n.trim() == 'You' ? currentUserName.trim() : n.trim())
              .join(', ');
        }
      }

      final newChore = ChoreModel(
        id: widget.chore?.id ?? const Uuid().v4(),
        householdId: _selectedHouseholdId,
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        assignedTo: actualAssignedTo,
        assignedToName: assignedName,
        rotationList: rotation,
        frequency: _frequency,
        isCompleted: widget.chore?.isCompleted ?? false,
        lastCompletedAt: widget.chore?.lastCompletedAt,
        dueDate: _dueDate,
        reminderTime: _reminderTime,
        createdBy: widget.chore?.createdBy ?? widget.currentUserId,
        createdAt: widget.chore?.createdAt ?? now,
        updatedAt: now,
      );

      if (widget.chore != null) {
        final oldHouseholdId = widget.chore!.householdId;
        final newHouseholdId = _selectedHouseholdId;
        if (oldHouseholdId != newHouseholdId) {
          ChoreListBloc.handleChoreSpaceMoved(oldHouseholdId, newHouseholdId, newChore);
        }
        context.read<ChoreFormBloc>().add(UpdateChoreSubmitted(newChore));
      } else {
        context.read<ChoreFormBloc>().add(SubmitChore(newChore));
      }
    } catch (e, stack) {
      debugPrint('Error saving chore: $e\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save chore: ${e.toString()}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Widget _buildSectionCard({required BuildContext context, required List<Widget> children, EdgeInsetsGeometry? padding}) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.shadowLevel1(theme.brightness),
      ),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.05, end: 0);
  }

  bool get _isEffectivelyReadOnly {
    if (widget.isReadOnly) return true;
    if (widget.chore == null) return false;
    final currentUserId = widget.currentUserId;
    final hState = context.read<HouseholdBloc>().state;
    if (currentUserId.isNotEmpty && hState is HouseholdsLoaded) {
      final household = hState.households.where((h) => h.id == widget.chore!.householdId).firstOrNull;
      if (household != null) {
        final isAdmin = household.createdBy == currentUserId ||
            household.roles[currentUserId] == 'admin';
        final isCreator = widget.chore!.createdBy == currentUserId;
        return !(isAdmin || isCreator);
      }
    }
    return false;
  }

  Widget _buildPremiumTextField({
    required BuildContext context,
    required TextEditingController controller,
    required String labelText,
    String? hintText,
    int maxLines = 1,
    String? Function(String?)? validator,
    bool readOnly = false,
    int? maxLength,
    bool showCounter = false,
  }) {
    final theme = Theme.of(context);
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      readOnly: readOnly,
      maxLength: maxLength,
      maxLengthEnforcement: maxLength != null ? MaxLengthEnforcement.enforced : MaxLengthEnforcement.none,
      inputFormatters: maxLength != null ? [LengthLimitingTextInputFormatter(maxLength)] : null,
      buildCounter: maxLength != null && showCounter
          ? (
              context, {
              required currentLength,
              required isFocused,
              maxLength,
            }) {
              final limit = maxLength ?? 0;
              final isNearLimit = currentLength >= limit - 5;
              final isAtLimit = currentLength >= limit;
              return Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  '$currentLength/$limit',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: isNearLimit ? FontWeight.bold : FontWeight.w500,
                    color: isAtLimit
                        ? theme.colorScheme.error
                        : (isNearLimit
                            ? Colors.amber.shade700
                            : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
                  ),
                ),
              );
            }
          : (context, {required currentLength, required isFocused, maxLength}) => null,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.colorScheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.colorScheme.error, width: 2),
        ),
        filled: true,
        fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      ),
      validator: validator,
    );
  }

  Widget _buildAvatar(BuildContext context, String name, String id) {
    final theme = Theme.of(context);
    final colors = [
      Colors.teal,
      Colors.indigo,
      Colors.deepOrange,
      Colors.pink,
      Colors.purple,
    ];
    final color = colors[id.hashCode.abs() % colors.length];
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.shade400, color.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: AppColors.shadowLevel1(theme.brightness),
      ),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildAssigneeSection(BuildContext context) {
    final hState = context.watch<HouseholdBloc>().state;
    final effectiveHouseholdId = (hState is HouseholdsLoaded && hState.households.isNotEmpty)
        ? (hState.households.any((item) => item.id == _selectedHouseholdId)
            ? _selectedHouseholdId
            : hState.households.first.id)
        : _selectedHouseholdId;
    final h = (hState is HouseholdsLoaded)
        ? hState.households.where((item) => item.id == effectiveHouseholdId).firstOrNull
        : null;
    final isPersonal = h != null
        ? (h.isPersonal || h.name.trim().toLowerCase() == 'personal')
        : false;

    if (isPersonal) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return _buildSectionCard(
      context: context,
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.assignment_ind_outlined,
                size: 20,
                color: isDark ? const Color(0xFF34D399) : const Color(0xFF1B4332),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Assign To',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Who needs to complete this chore?',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Segmented options: Anyone vs Specific People
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161F28) : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
            ),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    setState(() => _isAnyone = true);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      gradient: _isAnyone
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
                      color: _isAnyone ? null : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: _isAnyone
                          ? Border.all(
                              color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.22),
                              width: 1.0,
                            )
                          : null,
                      boxShadow: _isAnyone
                          ? [
                              BoxShadow(
                                color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              )
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.groups_rounded,
                          size: 18,
                          color: _isAnyone
                              ? Colors.white
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Anyone',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _isAnyone
                                ? Colors.white
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    setState(() {
                      _isAnyone = false;
                      if (_selectedMemberIds.isEmpty && widget.currentUserId.isNotEmpty) {
                        _selectedMemberIds.add(widget.currentUserId);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      gradient: !_isAnyone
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
                      color: !_isAnyone ? null : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: !_isAnyone
                          ? Border.all(
                              color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.22),
                              width: 1.0,
                            )
                          : null,
                      boxShadow: !_isAnyone
                          ? [
                              BoxShadow(
                                color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              )
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_pin_rounded,
                          size: 18,
                          color: !_isAnyone
                              ? Colors.white
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Specific People',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: !_isAnyone
                                ? Colors.white
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        if (_isAnyone) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF161F28) : const Color(0xFFF8FAF9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: 0.18),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: isDark ? const Color(0xFF34D399) : const Color(0xFF1B4332),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Open to everyone in this space. Any member can complete it.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          if (_isLoadingMembers && _spaceMembers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select assignee(s):',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_spaceMembers.length > 1)
                    Text(
                      '${_selectedMemberIds.length} of ${_spaceMembers.length} selected',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _spaceMembers.map((member) {
                final uid = member['uid'] ?? '';
                final isSelected = _selectedMemberIds.contains(uid);
                final isMe = uid == widget.currentUserId;
                final name = isMe ? 'You' : (member['displayName'] ?? 'Member');

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      unawaited(HapticFeedback.selectionClick());
                      setState(() {
                        if (isSelected) {
                          _selectedMemberIds.remove(uid);
                        } else {
                          _selectedMemberIds.add(uid);
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? theme.colorScheme.primaryContainer
                            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline.withValues(alpha: 0.2),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildAvatar(context, name, uid),
                          const SizedBox(width: 8),
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected
                                  ? theme.colorScheme.onPrimaryContainer
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 16,
                            color: isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outline.withValues(alpha: 0.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_selectedMemberIds.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '⚠️ Please select at least one member',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isReadOnly = _isEffectivelyReadOnly;
    final isEditing = widget.chore != null;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hState = context.watch<HouseholdBloc>().state;
    final effectiveHouseholdId = (hState is HouseholdsLoaded && hState.households.isNotEmpty)
        ? (hState.households.any((item) => item.id == _selectedHouseholdId)
            ? _selectedHouseholdId
            : hState.households.first.id)
        : _selectedHouseholdId;
    final h = (hState is HouseholdsLoaded)
        ? hState.households.where((item) => item.id == effectiveHouseholdId).firstOrNull
        : null;
    final isPersonal = h != null
        ? (h.isPersonal || h.name.trim().toLowerCase() == 'personal')
        : false;

    return Scaffold(
      appBar: AppBar(
        title: Text(isReadOnly ? 'Chore Details' : (isEditing ? 'Edit Chore' : 'Add Chore')),
        centerTitle: true,
      ),
      body: BlocListener<ChoreFormBloc, ChoreFormState>(
        listener: (context, state) {
          if (state is ChoreFormSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
            Navigator.of(context).pop();
          } else if (state is ChoreFormError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: theme.colorScheme.error,
              ),
            );
          }
        },
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
            children: [
              if (widget.activeHouseholdId == 'demo' || _selectedHouseholdId == 'demo') ...[
                const DemoAccountBanner(type: DemoBannerType.chore),
              ],
              if (isReadOnly) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.visibility_outlined, size: 18, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'View-only mode • Only space admins or creator can edit this chore.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              _buildSectionCard(
                context: context,
                children: [
                  Builder(
                    builder: (context) {
                      final hState = context.watch<HouseholdBloc>().state;
                      final List<Household> households = hState is HouseholdsLoaded ? hState.households : const <Household>[];
                      if (households.length <= 1) return const SizedBox.shrink();
                      final currentId = households.any((h) => h.id == _selectedHouseholdId)
                          ? _selectedHouseholdId
                          : households.first.id;
                      final currentHousehold = households.firstWhere(
                        (h) => h.id == currentId,
                        orElse: () => households.first,
                      );
                      final isCurrentPersonal = currentHousehold.isPersonal ||
                          currentHousehold.name.trim().toLowerCase() == 'personal';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Theme(
                          data: Theme.of(context).copyWith(
                            hoverColor: Colors.transparent,
                            splashColor: Colors.transparent,
                            highlightColor: Colors.transparent,
                          ),
                          child: PopupMenuButton<String>(
                            tooltip: 'Select Space',
                            enabled: !isReadOnly,
                            position: PopupMenuPosition.under,
                            offset: const Offset(0, 6),
                            elevation: 6,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.1),
                                width: 1,
                              ),
                            ),
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            onSelected: (val) {
                              HapticFeedback.lightImpact().catchError((_) {});
                              if (val != _selectedHouseholdId) {
                                setState(() {
                                  _selectedHouseholdId = val;
                                });
                                _loadMembersForSelectedSpace();
                              }
                            },
                            itemBuilder: (context) {
                              return households.map((h) {
                                final isSelected = h.id == currentId;
                                final isPersonal = h.isPersonal || h.name.trim().toLowerCase() == 'personal';
                                return PopupMenuItem<String>(
                                  value: h.id,
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? theme.colorScheme.primary.withValues(alpha: 0.12)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: isPersonal
                                                ? const Color(0xFF059669).withValues(alpha: 0.15)
                                                : const Color(0xFF0F766E).withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            isPersonal ? Icons.person_rounded : Icons.home_work_rounded,
                                            size: 19,
                                            color: isPersonal ? const Color(0xFF059669) : const Color(0xFF0F766E),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            h.name,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                              color: isSelected
                                                  ? theme.colorScheme.primary
                                                  : (isDark ? Colors.white : const Color(0xFF1E293B)),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isSelected)
                                          Icon(
                                            Icons.check_circle_rounded,
                                            size: 18,
                                            color: theme.colorScheme.primary,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList();
                            },
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Space',
                                floatingLabelBehavior: FloatingLabelBehavior.always,
                                labelStyle: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: (isDark ? Colors.white70 : const Color(0xFF475569)),
                                ),
                                prefixIcon: Icon(
                                  isCurrentPersonal ? Icons.person_rounded : Icons.home_work_rounded,
                                  color: isCurrentPersonal ? const Color(0xFF059669) : const Color(0xFF0F766E),
                                  size: 22,
                                ),
                                suffixIcon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: Color(0xFF64748B),
                                  size: 24,
                                ),
                                filled: true,
                                fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outline.withValues(alpha: 0.2),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide(
                                    color: theme.colorScheme.outline.withValues(alpha: 0.2),
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                              child: Text(
                                currentHousehold.name,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  _buildPremiumTextField(
                    context: context,
                    controller: _titleController,
                    labelText: 'Title',
                    hintText: 'e.g., Take out trash',
                    readOnly: isReadOnly,
                    maxLength: AppConstants.maxChoreTitleLength,
                    showCounter: true,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Title is required';
                      }
                      if (value.trim().length > AppConstants.maxChoreTitleLength) {
                        return 'Title cannot exceed ${AppConstants.maxChoreTitleLength} characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildPremiumTextField(
                    context: context,
                    controller: _descController,
                    labelText: 'Description (Optional)',
                    maxLines: 3,
                    readOnly: isReadOnly,
                    maxLength: AppConstants.maxChoreDescriptionLength,
                    showCounter: true,
                    validator: (value) {
                      if (value != null && value.trim().length > AppConstants.maxChoreDescriptionLength) {
                        return 'Description cannot exceed ${AppConstants.maxChoreDescriptionLength} characters';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),

              if (!isPersonal) ...[
                IgnorePointer(
                  ignoring: isReadOnly,
                  child: _buildAssigneeSection(context),
                ),
                const SizedBox(height: 24),
              ],
              
              const Padding(
                padding: EdgeInsets.only(left: 8.0, bottom: 8.0),
                child: Text('Frequency', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              IgnorePointer(
                ignoring: isReadOnly,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: ChoreFrequency.values.map((freq) {
                      final isSelected = _frequency == freq;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: GestureDetector(
                          onTap: () {
                            unawaited(HapticFeedback.selectionClick());
                            setState(() => _frequency = freq);
                          },
                          child: AnimatedContainer(
                            duration: 200.ms,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              gradient: isSelected
                                  ? (isDark
                                      ? const LinearGradient(
                                          colors: [Color(0xFF064E3B), Color(0xFF047857)],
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
                            child: Text(
                              freq.name[0].toUpperCase() + freq.name.substring(1),
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : (isDark ? Colors.white70 : const Color(0xFF475569)),
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ).animate().fadeIn(duration: 400.ms, delay: 100.ms).slideX(begin: 0.05, end: 0),
                ),
              ),
              
              const SizedBox(height: 24),
              _buildSectionCard(
                context: context,
                padding: EdgeInsets.zero,
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    title: const Text('Due Date', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(DateFormat.yMMMd().format(_dueDate)),
                    trailing: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: isDark
                            ? const LinearGradient(colors: [Color(0xFF064E3B), Color(0xFF047857)])
                            : const LinearGradient(colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)]),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.calendar_today_rounded, color: Colors.white, size: 18),
                    ),
                    onTap: isReadOnly
                        ? null
                        : () {
                            unawaited(_selectDate(context));
                          },
                  ),
                  Divider(height: 1, color: theme.colorScheme.outline.withValues(alpha: 0.1)),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    title: const Text('Designated Hour Alarm', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(_reminderTime != null ? 'Sounds alarm at ${_reminderTime!.format(context)} (Local Time)' : 'Set designated alarm time (optional)'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_reminderTime != null && !isReadOnly)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () {
                              unawaited(HapticFeedback.selectionClick());
                              setState(() => _reminderTime = null);
                            },
                          ),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: isDark
                                ? const LinearGradient(colors: [Color(0xFF78350F), Color(0xFFB45309)])
                                : const LinearGradient(colors: [Color(0xFFE5B869), Color(0xFFD4A353)]),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFD4A353).withValues(alpha: 0.25),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.alarm_rounded,
                            color: isDark ? Colors.white : const Color(0xFF18181B),
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                    onTap: isReadOnly
                        ? null
                        : () {
                            unawaited(_selectTime(context));
                          },
                  ),
                ],
              ),
              if (!isReadOnly) ...[
                const SizedBox(height: 32),
                BlocBuilder<ChoreFormBloc, ChoreFormState>(
                  builder: (context, state) {
                    final isLoading = state is ChoreFormSubmitting;
                    return PremiumPrimaryButton(
                      width: double.infinity,
                      height: 52,
                      isLoading: isLoading,
                      onPressed: isLoading ? null : _submit,
                      label: isEditing ? 'Save Changes' : 'Create Chore',
                    );
                  },
                ),
              ],
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}





