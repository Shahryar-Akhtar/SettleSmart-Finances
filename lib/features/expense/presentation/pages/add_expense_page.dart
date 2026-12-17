import 'package:homehq/core/widgets/premium_primary_button.dart';
import 'package:homehq/features/mascot/presentation/widgets/mascot_celebration_dialog.dart';
import 'package:homehq/core/constants/currency_constants.dart';
import 'package:homehq/core/widgets/demo_account_banner.dart';
import 'package:homehq/core/utils/image_utils.dart';
import 'package:homehq/core/widgets/currency_converter_bottom_sheet.dart';
import 'package:homehq/core/widgets/settlesmart_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/receipt_scanner_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/features/expense/domain/entities/expense.dart';
import 'package:homehq/features/expense/presentation/bloc/expense_form_bloc.dart';
import 'package:homehq/features/expense/presentation/widgets/amount_input.dart';
import 'package:homehq/features/expense/presentation/widgets/category_picker.dart';
import 'package:homehq/core/widgets/loading_overlay.dart';
import 'package:homehq/features/expense/presentation/widgets/split_selector.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/household/domain/entities/household.dart';
import 'package:homehq/features/household/domain/usecases/get_household_members.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/core/widgets/premium_guard.dart';
import 'package:homehq/core/widgets/sign_up_bottom_sheet.dart';
import 'package:homehq/core/services/subscription_service.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/core/services/network_info_service.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/services/expense_reminder_service.dart';
import 'package:homehq/features/expense/domain/utils/expense_cache_manager.dart';
import 'package:homehq/features/expense/data/models/expense_model.dart';

class AddExpensePage extends StatelessWidget {
  final Expense? expense;
  final String activeHouseholdId;
  final String currentUserId;
  final List<Map<String, String>>? householdMembers;
  final String? initialTitle;
  final double? initialAmount;
  final DateTime? initialDate;
  final ReceiptData? initialReceiptData;
  final bool isReadOnly;

  const AddExpensePage({
    super.key,
    this.expense,
    required this.activeHouseholdId,
    required this.currentUserId,
    this.householdMembers,
    this.initialTitle,
    this.initialAmount,
    this.initialDate,
    this.initialReceiptData,
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => sl<ExpenseFormBloc>(),
      child: _AddExpenseView(
        expense: expense,
        activeHouseholdId: activeHouseholdId,
        currentUserId: currentUserId,
        householdMembers: householdMembers ?? [],
        initialTitle: initialTitle,
        initialAmount: initialAmount,
        initialDate: initialDate,
        initialReceiptData: initialReceiptData,
        isReadOnly: isReadOnly,
      ),
    );
  }
}

class _AddExpenseView extends StatefulWidget {
  final Expense? expense;
  final String activeHouseholdId;
  final String currentUserId;
  final List<Map<String, String>> householdMembers;
  final String? initialTitle;
  final double? initialAmount;
  final DateTime? initialDate;
  final ReceiptData? initialReceiptData;
  final bool isReadOnly;

  const _AddExpenseView({
    this.expense,
    required this.activeHouseholdId,
    required this.currentUserId,
    required this.householdMembers,
    this.initialTitle,
    this.initialAmount,
    this.initialDate,
    this.initialReceiptData,
    this.isReadOnly = false,
  });

  @override
  State<_AddExpenseView> createState() => _AddExpenseViewState();
}

class _AddExpenseViewState extends State<_AddExpenseView> {
  final _receiptScanner = ReceiptScannerService();
  bool _isScanning = false;

  void _showCurrencyConverter() {
    final toCurrency = _currentCurrencyCode;
    final fromCurrency = toCurrency == 'USD' ? 'EUR' : 'USD';
    CurrencyConverterBottomSheet.show(
      context,
      initialFromCurrency: fromCurrency,
      initialToCurrency: toCurrency,
      onAmountSelected: (convertedAmount) {
        if (convertedAmount > 0 && mounted) {
          setState(() {
            _amountController.text = convertedAmount.toStringAsFixed(2);
          });
        }
      },
    );
  }


  bool _isGuestDemoMode(BuildContext context) {
    if (widget.activeHouseholdId == 'demo' ||
        widget.currentUserId == 'guest_user') {
      return true;
    }
    try {
      return context.read<AuthBloc>().state is! Authenticated;
    } catch (_) {
      return false;
    }
  }

  Future<void> _scanReceipt() async {
    if (_isGuestDemoMode(context)) {
      await SignUpBottomSheet.show(context);
      return;
    }
    if (!await SubscriptionService.isPremium()) {
      if (!mounted) return;
      final unlocked = await PremiumGuard.showPaywall(context: context);
      if (!unlocked && !await SubscriptionService.isPremium()) return;
    }
    if (!mounted) return;
    final canProceed = await OfflineGuard.check(context, featureName: 'AI Receipt Scanning');
    if (!canProceed) return;

    try {
      final image = await _receiptScanner.pickImageOnly();
      if (image == null) return;
      if (!mounted) return;

      setState(() { _isScanning = true; });
      LoadingOverlay.show(context);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      
      final receiptData = await _receiptScanner.processImageOnly(image);
      if (receiptData != null && mounted) {
        await MascotCelebrationDialog.showReceiptScanReaction(context, merchantName: receiptData.merchantName, amount: receiptData.totalAmount);
        if (!mounted) return;
        LoadingOverlay.hide();
        ReceiptData finalData = receiptData;
        if (receiptData.items.length > 1) {
          final updated = await context.push<ReceiptData>(
            '/expenses/review-receipt',
            extra: receiptData,
          );
          if (updated != null) {
            finalData = updated;
          }
        }
        setState(() {
          _titleController.text = finalData.merchantName;
          final amt = finalData.totalAmount;
          _amountController.text = amt > 0 ? (amt % 1 == 0 ? amt.toInt() : amt.toStringAsFixed(2)).toString() : '';
          if (finalData.date.isNotEmpty) {
            final parsedDate = DateTime.tryParse(finalData.date);
            if (parsedDate != null) {
              _selectedDate = parsedDate;
            }
          }
          if (finalData.items.isNotEmpty) {
            _itemizedItems = List.from(finalData.items);
          }
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Receipt parsed successfully!')),
          );
        }
      }
    } on PlatformException catch (e) {
      if (mounted) {
        if (e.code == 'camera_access_denied' || e.code.contains('denied')) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Camera access was denied. Please allow camera permission in settings.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Camera error: ${e.message}'), duration: const Duration(seconds: 4)),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), duration: const Duration(seconds: 5)),
        );
      }
    } finally {
      LoadingOverlay.hide();
      if (mounted) {
        setState(() { _isScanning = false; });
      }
    }
  }

  bool _isSubmitting = false;
  bool _autoValidate = false;
  final _formKey = GlobalKey<FormState>();
  final FocusNode _amountFocusNode = FocusNode();
  final FocusNode _titleFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _hasInitialAutoFocused = false;
  late TextEditingController _titleController;
  late TextEditingController _amountController;
  late TextEditingController _notesController;
  List<ReceiptItem> _itemizedItems = [];
  
  String _selectedCategory = 'Groceries';
  DateTime _selectedDate = DateTime.now();
  bool _setBillAlarm = false;
  TimeOfDay _billAlarmTime = const TimeOfDay(hour: 10, minute: 0);
  String _selectedHouseholdId = '';
  late List<Map<String, String>> _currentMembers;
  
  SplitType _splitType = SplitType.none;
  Map<String, double> _splits = {};
  
  late String _payerSelection;
  Map<String, double> _paidByAmounts = {};

  bool get _isEffectivelyReadOnly {
    if (widget.isReadOnly) return true;
    if (widget.expense == null) return false;
    final currentUserId = widget.currentUserId;
    final hState = context.read<HouseholdBloc>().state;
    if (currentUserId.isNotEmpty && hState is HouseholdsLoaded) {
      final household = hState.households.where((h) => h.id == widget.expense!.householdId).firstOrNull;
      if (household != null) {
        final isAdmin = household.createdBy == currentUserId ||
            household.roles[currentUserId] == 'admin';
        final isPayer = widget.expense!.paidBy.containsKey(currentUserId);
        return !(isAdmin || isPayer);
      }
    }
    return false;
  }

  Household? get _currentHousehold {
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded) {
      return hState.households.where((h) => h.id == _selectedHouseholdId).firstOrNull;
    }
    return null;
  }

  bool get _isPersonalSpace {
    final h = _currentHousehold;
    if (h != null) {
      return h.isPersonal;
    }
    return false;
  }

  String get _currentCurrencyCode {
    final h = _currentHousehold;
    if (h != null) {
      if (h.isPersonal || h.name.toLowerCase() == 'personal' || h.id == 'demo') {
        final settingsState = context.read<SettingsBloc>().state;
        return settingsState.currencyCode;
      }
      if (h.currency.isNotEmpty) {
        return h.currency;
      }
    }
    final settingsState = context.read<SettingsBloc>().state;
    return settingsState.currencyCode;
  }

  String get _currentCurrencySymbol {
    final code = _currentCurrencyCode;
    final match = globalCurrencies.where((c) => c.code.toUpperCase() == code.toUpperCase()).firstOrNull;
    if (match != null) return match.symbol;
    try {
      return NumberFormat.simpleCurrency(name: code).currencySymbol;
    } catch (_) {
      return code;
    }
  }

  NumberFormat get _currentCurrencyFormatter {
    final code = _currentCurrencyCode;
    final format = NumberFormat.simpleCurrency(name: code);
    format.maximumFractionDigits = 2;
    format.minimumFractionDigits = 0;
    return format;
  }

  void _syncEqualSplitsWithMembers(List<Map<String, String>> members) {
    if (_splitType != SplitType.equal || members.isEmpty) return;
    double totalAmount = 0.0;
    try {
      totalAmount = double.tryParse(_amountController.text) ?? 0.0;
    } catch (_) {}
    final memberUids = members.map((m) => m['uid']!).toSet();
    final existingSelected = _splits.keys.where((uid) => memberUids.contains(uid)).toSet();
    final activeUids = existingSelected.isNotEmpty ? existingSelected : memberUids;
    final count = activeUids.length;
    final share = (totalAmount > 0 && count > 0) ? totalAmount / count : 0.0;
    _splits = {
      for (final uid in activeUids) uid: share,
    };
  }

  void _onAmountChanged() {
    if (_splitType == SplitType.equal && _currentMembers.length > 1) {
      double amt = 0.0;
      try {
        amt = double.tryParse(_amountController.text) ?? 0.0;
      } catch (_) {}
      final activeUids = _splits.isNotEmpty
          ? _splits.keys.toSet()
          : _currentMembers.map((m) => m['uid']!).toSet();
      final count = activeUids.length;
      final share = (amt > 0 && count > 0) ? amt / count : 0.0;
      _splits = {
        for (final uid in activeUids) uid: share,
      };
    }
  }

  Future<void> _loadMembersForSpace(String householdId) async {
    if (householdId == 'demo') {
      if (mounted && _selectedHouseholdId == householdId) {
        setState(() {
          _currentMembers = [
            {
              'uid': 'guest_user',
              'displayName': 'Guest User',
              'photoUrl': '',
            }
          ];
          _syncEqualSplitsWithMembers(_currentMembers);
        });
      }
      return;
    }
    // 1. Immediately populate from existing state for instantaneous 0ms display
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded &&
        hState.activeHouseholdId == householdId &&
        hState.members.isNotEmpty) {
      if (mounted && _selectedHouseholdId == householdId) {
        setState(() {
          _currentMembers = hState.members.map((m) => {
            'uid': m.uid,
            'displayName': m.displayName,
            'photoUrl': m.photoUrl ?? '',
          }).toList();
          _syncEqualSplitsWithMembers(_currentMembers);
        });
      }
    } else {
      try {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_members_$householdId');
        if (raw is List && raw.isNotEmpty) {
          final list = raw.map((item) {
            final map = Map<String, dynamic>.from(item as Map);
            return {
              'uid': (map['uid'] ?? map['id'] ?? '') as String,
              'displayName': (map['displayName'] ?? map['display_name'] ?? 'Member') as String,
              'photoUrl': (map['photoUrl'] ?? map['photo_url'] ?? '') as String,
            };
          }).toList();
          if (widget.currentUserId.isNotEmpty && !list.any((m) => m['uid'] == widget.currentUserId)) {
            list.insert(0, {
              'uid': widget.currentUserId,
              'displayName': 'You',
              'photoUrl': '',
            });
          }
          if (mounted && _selectedHouseholdId == householdId && list.isNotEmpty) {
            setState(() {
              _currentMembers = list;
              _syncEqualSplitsWithMembers(_currentMembers);
            });
          }
        }
      } catch (_) {}
    }

    // 2. ALWAYS fetch fresh members from network to guarantee newly accepted friends appear!
    try {
      final result = await sl<GetHouseholdMembers>()(householdId);
      result.fold(
        (_) {},
        (members) {
          if (mounted && _selectedHouseholdId == householdId && members.isNotEmpty) {
            final freshList = members.map((m) => {
              'uid': m.uid,
              'displayName': m.displayName,
              'photoUrl': m.photoUrl ?? '',
            }).toList();
            if (widget.currentUserId.isNotEmpty && !freshList.any((m) => m['uid'] == widget.currentUserId)) {
              freshList.insert(0, {
                'uid': widget.currentUserId,
                'displayName': 'You',
                'photoUrl': '',
              });
            }
            setState(() {
              _currentMembers = freshList;
              _syncEqualSplitsWithMembers(_currentMembers);
            });
            // Keep HouseholdBloc updated
            context.read<HouseholdBloc>().add(LoadMembersEvent(householdId));
          }
        },
      );
    } catch (_) {}
  }

  void _onSpaceChanged(String val) {
    if (val == _selectedHouseholdId) return;

    final hState = context.read<HouseholdBloc>().state;
    Household? selectedH;
    if (hState is HouseholdsLoaded) {
      selectedH = hState.households.where((h) => h.id == val).firstOrNull;
    }

    final isPersonal = selectedH?.isPersonal ?? false;

    setState(() {
      _selectedHouseholdId = val;
      _payerSelection = widget.currentUserId;
      _paidByAmounts = {};
      _splitType = isPersonal ? SplitType.none : SplitType.equal;
      _splits = {};
      _currentMembers = [
        {'uid': widget.currentUserId, 'displayName': 'You'}
      ];
    });

    if (!isPersonal) {
      _loadMembersForSpace(val);
    }
  }

  bool get _isPayerMe => _payerSelection == widget.currentUserId;

  String get _payerDisplayLabel {
    if (_payerSelection == 'multiple') {
      return 'Multiple People...';
    } else if (_payerSelection == 'all') {
      return 'Everyone (Paid own share)';
    } else if (_isPayerMe) {
      return 'You';
    } else {
      final member = _currentMembers.where((m) => m['uid'] == _payerSelection).firstOrNull;
      return member?['displayName'] ?? 'You';
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedHouseholdId = widget.expense?.householdId ?? widget.activeHouseholdId;
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded && hState.households.isNotEmpty) {
      if (!hState.households.any((h) => h.id == _selectedHouseholdId)) {
        final activeH = hState.households.where((h) => h.id == hState.activeHouseholdId).firstOrNull;
        _selectedHouseholdId = activeH?.id ?? hState.households.first.id;
      }
    }

    // 1. Initialize text controllers first before any member or split logic
    _titleController = TextEditingController(text: widget.expense?.title ?? widget.initialTitle ?? '');
    final initialAmtStr = widget.expense?.amount.toString() ?? (widget.initialAmount != null && widget.initialAmount! > 0 ? widget.initialAmount.toString() : '');
    _amountController = TextEditingController(text: initialAmtStr);
    _amountController.addListener(_onAmountChanged);
    if (initialAmtStr.isNotEmpty && initialAmtStr != '0.00' && initialAmtStr != '0') {
      _hasInitialAutoFocused = true;
    }
    final rawNotes = widget.expense?.notes ?? '';
    final defaultCat = widget.expense?.category ?? _selectedCategory;
    _itemizedItems = ReceiptItem.parseListFromNotes(rawNotes, defaultCategory: defaultCat);
    if (widget.initialReceiptData != null && widget.initialReceiptData!.items.isNotEmpty) {
      _itemizedItems = List.from(widget.initialReceiptData!.items);
    }
    final initialNotes = ReceiptItem.extractFreeformNotes(rawNotes);
    _notesController = TextEditingController(text: initialNotes);

    // 2. Initialize members and splits synchronously without calling setState inside initState
    final initialH = _currentHousehold;
    final isPersonalSpace = initialH != null && initialH.isPersonal;
    if (isPersonalSpace) {
      _currentMembers = [
        {'uid': widget.currentUserId, 'displayName': 'You'}
      ];
      _splitType = SplitType.none;
      _splits = {};
    } else if (widget.householdMembers.isNotEmpty &&
        (hState is HouseholdsLoaded && hState.activeHouseholdId == _selectedHouseholdId)) {
      _currentMembers = List.from(widget.householdMembers);
      if (widget.currentUserId.isNotEmpty && !_currentMembers.any((m) => m['uid'] == widget.currentUserId)) {
        _currentMembers.insert(0, {
          'uid': widget.currentUserId,
          'displayName': 'You',
          'photoUrl': '',
        });
      }
      if (widget.expense == null) {
        _splitType = _currentMembers.length > 1 ? SplitType.equal : SplitType.none;
      }
      _syncEqualSplitsWithMembers(_currentMembers);
    } else {
      _currentMembers = [
        {'uid': widget.currentUserId, 'displayName': 'You'}
      ];
      if (widget.expense == null) {
        _splitType = SplitType.equal;
      }

      // Populate synchronously from hState or Hive cache directly without calling setState
      if (hState is HouseholdsLoaded &&
          hState.activeHouseholdId == _selectedHouseholdId &&
          hState.members.isNotEmpty) {
        _currentMembers = hState.members.map((m) => {
          'uid': m.uid,
          'displayName': m.displayName,
          'photoUrl': m.photoUrl ?? '',
        }).toList();
        if (widget.currentUserId.isNotEmpty && !_currentMembers.any((m) => m['uid'] == widget.currentUserId)) {
          _currentMembers.insert(0, {
            'uid': widget.currentUserId,
            'displayName': 'You',
            'photoUrl': '',
          });
        }
      } else {
        try {
          if (Hive.isBoxOpen('settings_box')) {
            final box = Hive.box<dynamic>('settings_box');
            final raw = box.get('cached_members_$_selectedHouseholdId');
            if (raw is List && raw.isNotEmpty) {
              final list = raw.map((item) {
                final map = Map<String, dynamic>.from(item as Map);
                return {
                  'uid': (map['uid'] ?? map['id'] ?? '') as String,
                  'displayName': (map['displayName'] ?? map['display_name'] ?? 'Member') as String,
                  'photoUrl': (map['photoUrl'] ?? map['photo_url'] ?? '') as String,
                };
              }).toList();
              if (widget.currentUserId.isNotEmpty && !list.any((m) => m['uid'] == widget.currentUserId)) {
                list.insert(0, {
                  'uid': widget.currentUserId,
                  'displayName': 'You',
                  'photoUrl': '',
                });
              }
              if (list.isNotEmpty) _currentMembers = list;
            }
          }
        } catch (_) {}
      }
      _syncEqualSplitsWithMembers(_currentMembers);

      if (initialH != null && !initialH.isPersonal) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _loadMembersForSpace(_selectedHouseholdId);
          }
        });
      }
    }
    
    if (widget.expense != null) {
      _selectedCategory = widget.expense!.category;
      _selectedDate = widget.expense!.date;
      _splitType = widget.expense!.splitType;
      _splits = Map.from(widget.expense!.splits);
      
      final paidBy = widget.expense!.paidBy;
      if (paidBy.length == 1) {
        _payerSelection = paidBy.keys.first;
        _paidByAmounts = {};
      } else if (paidBy.isEmpty) {
        _payerSelection = widget.currentUserId;
        _paidByAmounts = {};
      } else {
        _payerSelection = 'multiple';
        _paidByAmounts = Map.from(paidBy);
      }
    } else {
      _payerSelection = widget.currentUserId;
      _paidByAmounts = {};
      if (widget.initialDate != null) {
        _selectedDate = widget.initialDate!;
      }
    }
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _scrollController.dispose();
    _titleFocusNode.dispose();
    _amountFocusNode.dispose();
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_isSubmitting) return;

    final amountText = _amountController.text.trim();
    final amount = double.tryParse(amountText) ?? 0.0;
    final isAmountZeroOrEmpty = amountText.isEmpty || amount <= 0;
    final isTitleEmpty = _titleController.text.trim().isEmpty;

    if (isAmountZeroOrEmpty || isTitleEmpty) {
      HapticFeedback.mediumImpact();
      setState(() => _autoValidate = true);

      // Smoothly scroll to top so the missing fields are immediately visible
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }

      // Trigger form validation to display inline error indicators
      _formKey.currentState?.validate();

      if (isAmountZeroOrEmpty && isTitleEmpty) {
        _amountFocusNode.requestFocus();
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Please enter an expense amount and title.',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 3),
          ),
        );
      } else if (isAmountZeroOrEmpty) {
        _amountFocusNode.requestFocus();
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Expense amount must be greater than 0.',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 3),
          ),
        );
      } else {
        _titleFocusNode.requestFocus();
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.title_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Please enter an expense title.',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    if (amount > 9999999) {
      HapticFeedback.mediumImpact();
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0.0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
      }
      _amountFocusNode.requestFocus();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Amount cannot exceed 9,999,999.'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      HapticFeedback.mediumImpact();
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0.0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
      }
      return;
    }

    setState(() => _isSubmitting = true);
      
      Map<String, double> finalPaidBy = {};
      final Map<String, String> finalPaidByNames = {};

      if (_payerSelection == 'multiple') {
        final sum = _paidByAmounts.values.fold(0.0, (a, b) => a + b);
        if ((sum - amount).abs() > 0.01) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Paid amounts must sum exactly to total amount.'), backgroundColor: Colors.red),
          );
          setState(() => _isSubmitting = false);
          return;
        }
        finalPaidBy = Map.from(_paidByAmounts);
      } else if (_payerSelection == 'all') {
        // Everyone paid their own share!
        if (_splits.isNotEmpty) {
          finalPaidBy = Map.from(_splits);
        } else {
          final share = amount / _currentMembers.length;
          for (final m in _currentMembers) {
            finalPaidBy[m['uid'] as String] = share;
          }
        }
      } else {
        final selectedUid = _payerSelection.isNotEmpty ? _payerSelection : widget.currentUserId;
        finalPaidBy = { selectedUid: amount };
      }

      if (finalPaidBy.isEmpty) {
        final fallbackUid = widget.currentUserId.isNotEmpty
            ? widget.currentUserId
            : (_currentMembers.isNotEmpty ? _currentMembers.first['uid']! : '');
        finalPaidBy = { fallbackUid: amount };
      }

      final finalSplitType = _splitType;
      var finalSplits = Map<String, double>.from(_splits);

      if (!_isPersonalSpace && _currentMembers.length > 1) {
        if (finalSplitType == SplitType.equal && amount > 0) {
          final activeUids = finalSplits.isNotEmpty
              ? finalSplits.keys.toSet()
              : _currentMembers.map((m) => m['uid']!).toSet();
          final count = activeUids.length;
          final share = count > 0 ? amount / count : 0.0;
          finalSplits = {
            for (final uid in activeUids) uid: share,
          };
        }
      }

      // Populate names for both payers and split participants
      final allInvolvedUids = {...finalPaidBy.keys, ...finalSplits.keys};
      for (final uid in allInvolvedUids) {
        final member = _currentMembers.firstWhere(
          (m) => m['uid'] == uid, 
          orElse: () => {'uid': uid, 'displayName': uid == widget.currentUserId ? 'You' : uid}
        );
        final displayName = (member['displayName'] != null && member['displayName']!.trim().isNotEmpty)
            ? (member['uid'] == widget.currentUserId ? 'You' : member['displayName']!)
            : (uid == widget.currentUserId ? 'You' : 'Member');
        finalPaidByNames[uid] = displayName;
      }

      var targetHouseholdId = _selectedHouseholdId;
      if (targetHouseholdId.isEmpty) {
        targetHouseholdId = widget.expense?.householdId ?? widget.activeHouseholdId;
      }
      if (targetHouseholdId.isEmpty) {
        final hState = context.read<HouseholdBloc>().state;
        if (hState is HouseholdsLoaded) {
          final personal = hState.households.where((h) => h.isPersonal).firstOrNull;
          targetHouseholdId = hState.activeHouseholdId ?? personal?.id ?? (hState.households.isNotEmpty ? hState.households.first.id : '');
        }
      }
      if (targetHouseholdId.isEmpty) {
        try {
          final box = Hive.box<dynamic>('settings_box');
          final raw = box.get('cached_households');
          if (raw is List && raw.isNotEmpty) {
            final first = raw.first as Map;
            targetHouseholdId = first['id'] as String? ?? '';
          }
        } catch (_) {}
      }

      final newExpense = Expense(
        id: widget.expense?.id ?? const Uuid().v4(),
        householdId: targetHouseholdId,
        title: _titleController.text.trim(),
        amount: amount,
        category: _selectedCategory,
        paidBy: finalPaidBy,
        paidByNames: finalPaidByNames,
        date: _selectedDate,
        splitType: finalSplitType,
        splits: finalSplits,
        notes: _buildFinalNotes(),
        createdAt: widget.expense?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // 1. Immediately cache in unified central ExpenseCacheManager (<0.1ms)
      ExpenseCacheManager.saveExpenses([ExpenseModel.fromEntity(newExpense)]);

      if (widget.expense == null) {
        context.read<ExpenseFormBloc>().add(SubmitExpense(newExpense));
      } else {
        context.read<ExpenseFormBloc>().add(UpdateExpenseSubmitted(newExpense));
      }

      // 2. Optimistically emit ExpenseCreatedEvent immediately so Dashboard and Balances update in 0ms!
      AppEventBus.emit(ExpenseCreatedEvent(
        householdId: targetHouseholdId,
        amount: amount,
        category: _selectedCategory,
        expense: newExpense,
      ));


      final spaceName = _isPersonalSpace ? 'Personal' : (_currentHousehold?.name ?? 'Current Space');
      if (_setBillAlarm) {
        final reminderDateTime = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
          _billAlarmTime.hour,
          _billAlarmTime.minute,
        );
        ExpenseReminderService.scheduleExpenseAlarm(
          expenseId: newExpense.id,
          title: newExpense.title,
          amount: newExpense.amount,
          currencySymbol: _currentCurrencySymbol,
          reminderDateTime: reminderDateTime,
          spaceName: spaceName,
        );
      }
      ExpenseReminderService.checkAndNotifyBudgetThreshold(
        householdId: targetHouseholdId,
        currencySymbol: _currentCurrencySymbol,
        spaceName: spaceName,
      );
      ExpenseReminderService.notifyExpenseSplit(
        expense: newExpense,
        currentUserId: widget.currentUserId,
        currencySymbol: _currentCurrencySymbol,
        spaceName: spaceName,
      );



      final messenger = ScaffoldMessenger.of(context);
      final isOnline = NetworkInfoService.lastKnownOnline;
      if (!isOnline) {
        messenger.showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.cloud_off_rounded, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Expense saved offline. It will be added once you are online again.',
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.expense != null
                        ? 'Expense updated successfully.'
                        : 'Expense created successfully.',
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.teal.shade700,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }

      if (context.mounted) {
        context.pop({
          'amount': amount,
          'category': _selectedCategory,
          'householdId': targetHouseholdId,
        });
      }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _pickBillAlarmTime() async {
    await HapticFeedback.selectionClick();
    if (!mounted) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: _billAlarmTime,
    );
    if (picked != null) {
      await HapticFeedback.selectionClick();
      if (!mounted) return;
      setState(() {
        _billAlarmTime = picked;
      });
    }
  }

  String _buildFinalNotes() {
    final customNotes = _notesController.text.trim();
    if (_itemizedItems.isEmpty) {
      return customNotes;
    }
    final itemsBreakdown = _itemizedItems.map((i) {
      final sym = i.currencySymbol ?? getCurrencySymbol(_currentCurrencyCode);
      final orig = '$sym${i.amount.toStringAsFixed(2)}';
      final sec = (i.secondaryText != null && i.secondaryText!.isNotEmpty) ? ' (${i.secondaryText})' : '';
      return '• ${i.name} (x${i.quantity}) - $orig$sec [${i.category}]';
    }).join('\n');

    if (customNotes.isNotEmpty) {
      return '$itemsBreakdown\n\n$customNotes';
    }
    return itemsBreakdown;
  }

  Future<void> _openItemizedBreakdown() async {
    if (_isEffectivelyReadOnly) return;
    final title = _titleController.text.trim();
    final amount = double.tryParse(_amountController.text) ?? 0.0;

    final itemsToUse = _itemizedItems.isNotEmpty
        ? _itemizedItems
        : ReceiptItem.parseListFromNotes(
            _notesController.text,
            defaultCategory: _selectedCategory,
          );

    final finalItems = itemsToUse.isNotEmpty
        ? itemsToUse
        : [
            ReceiptItem(name: '', amount: 0.0, category: _selectedCategory),
          ];

    final totalToUse = amount > 0
        ? amount
        : (finalItems.isNotEmpty
            ? finalItems.fold<double>(0.0, (sum, i) => sum + (i.amount * i.quantity))
            : 0.0);

    final receiptData = ReceiptData(
      merchantName: title.isNotEmpty ? title : 'Store Purchase',
      date: _selectedDate.toIso8601String(),
      totalAmount: totalToUse,
      currency: _currentCurrencyCode,
      items: finalItems,
    );

    final isEditing = widget.expense != null;
    final queryParams = <String, String>{
      'manual': 'true',
      'category': _selectedCategory,
    };
    if (_selectedHouseholdId.isNotEmpty) {
      queryParams['householdId'] = _selectedHouseholdId;
    }
    if (isEditing && widget.expense?.id != null) {
      queryParams['existingId'] = widget.expense!.id;
    }

    final uri = Uri(path: '/expenses/review-receipt', queryParameters: queryParams);

    final updatedData = await context.push<ReceiptData>(
      uri.toString(),
      extra: receiptData,
    );
    if (mounted) {
      FocusScope.of(context).unfocus();
      _amountFocusNode.unfocus();
      _hasInitialAutoFocused = true;
    }
    if (updatedData != null && mounted) {
      setState(() {
        _itemizedItems = List.from(updatedData.items);
        final sum = updatedData.items.fold<double>(0.0, (s, i) => s + (i.amount * i.quantity));
        if (sum > 0) {
          _amountController.text = (sum % 1 == 0 ? sum.toInt() : sum.toStringAsFixed(2)).toString();
        }
        if (updatedData.merchantName.isNotEmpty &&
            (_titleController.text.trim().isEmpty || _titleController.text.trim() == 'Store Purchase')) {
          _titleController.text = updatedData.merchantName;
        }
      });
    }
  }

  Widget _buildItemizedBreakdownSection(bool isDark) {
    if (_itemizedItems.isEmpty) {
      return InkWell(
        onTap: _openItemizedBreakdown,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: isDark ? 0.08 : 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Itemize Expense Items',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Add individual items, prices & categories',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
          ),
        ),
      );
    }

    final totalItemsSum = _itemizedItems.fold<double>(
      0.0,
      (sum, item) => sum + (item.amount * item.quantity),
    );
    final displaySymbol = _itemizedItems.firstOrNull?.currencySymbol ?? _currentCurrencySymbol;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F28) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: isDark ? 0.3 : 0.2),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: isDark ? 0.05 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: _openItemizedBreakdown,
          borderRadius: BorderRadius.circular(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.receipt_long_rounded, color: Color(0xFF10B981), size: 18),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Itemized Expenses',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_itemizedItems.length} items',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                    ),
                  ],
                ),
              ),

          const Divider(height: 1, thickness: 0.8),

          // Items List
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: _itemizedItems.length,
            separatorBuilder: (context, index) => Divider(
              height: 12,
              thickness: 0.5,
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
            ),
            itemBuilder: (context, index) {
              final item = _itemizedItems[index];
              final catColor = AppColors.getCategoryColor(item.category);
              final catIcon = AppColors.getCategoryIcon(item.category);
              final sym = item.currencySymbol ?? displaySymbol;

              return InkWell(
                onTap: _openItemizedBreakdown,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: catColor.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Icon(catIcon, color: catColor, size: 16),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.name.isNotEmpty ? item.name : 'Item ${index + 1}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (item.quantity > 1) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'x${item.quantity}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.category,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: catColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '$sym${item.amount.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          if (item.secondaryText != null && item.secondaryText!.isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(
                              item.secondaryText!,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Summary Footer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Items Subtotal',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  '$displaySymbol${totalItemsSum.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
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
    final isReadOnly = _isEffectivelyReadOnly;
    final isEditing = widget.expense != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocListener<ExpenseFormBloc, ExpenseFormState>(
      listener: (context, state) {
        if (state is ExpenseFormSuccess) {
          // Success is handled by optimistic pop
        } else if (state is ExpenseFormError) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message), backgroundColor: Colors.red),
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isReadOnly ? 'Expense Details' : (isEditing ? 'Edit Expense' : 'Add Expense')),
          actions: [
            IconButton(
              icon: const Icon(Icons.currency_exchange_rounded),
              tooltip: 'Live Currency Converter',
              onPressed: _showCurrencyConverter,
            ),
            if (!isReadOnly) ...[
              if (_isScanning)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Center(child: SizedBox(width: 20, height: 20, child: SettleSmartLoader(size: 20, background: Theme.of(context).brightness == Brightness.dark ? SettleSmartLoaderBackground.dark : SettleSmartLoaderBackground.light))),
                )
              else
                IconButton(
                  icon: const Icon(Icons.document_scanner_outlined),
                  tooltip: 'Scan Receipt',
                  onPressed: _scanReceipt,
                ),
            ],
          ],
        ),
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: Form(
            key: _formKey,
            autovalidateMode: _autoValidate ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            child: ListView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.activeHouseholdId == 'demo' || _selectedHouseholdId == 'demo') ...[
                  const DemoAccountBanner(type: DemoBannerType.expense),
                ],
                if (isReadOnly) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.visibility_outlined, size: 18, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'View-only mode • Only space admins or payer can edit this expense.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                AmountInput(
                  controller: _amountController,
                  focusNode: _amountFocusNode,
                  enabled: !isReadOnly,
                  autoFocus: !_hasInitialAutoFocused && !isEditing && !isReadOnly && _amountController.text.trim().isEmpty,
                  currencySymbol: _currentCurrencySymbol,
                  isOptional: false,
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                focusNode: _titleFocusNode,
                readOnly: isReadOnly,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Expense Title *',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  labelStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  floatingLabelStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  hintText: 'e.g., Grocery shopping, Dinner, Uber',
                  hintStyle: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                  prefixIcon: Icon(
                    Icons.receipt_long_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 22,
                  ),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF161F28) : Theme.of(context).cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 1.5,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 1.5,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 1.8,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                validator: (val) => (val == null || val.trim().isEmpty) ? 'Expense title is required' : null,
              ),
              const SizedBox(height: 20),
              
              // Details Card
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF161F28) : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: isDark
                      ? Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1,
                        )
                      : null,
                  boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BlocBuilder<HouseholdBloc, HouseholdState>(
                      builder: (context, hState) {
                        if (hState is HouseholdsLoaded && hState.households.length > 1) {
                          final currentSelectedId = hState.households.any((h) => h.id == _selectedHouseholdId)
                              ? _selectedHouseholdId
                              : hState.households.first.id;
                          final currentHousehold = hState.households.firstWhere(
                            (h) => h.id == currentSelectedId,
                            orElse: () => hState.households.first,
                          );
                          final isCurrentPersonal = currentHousehold.isPersonal ||
                              currentHousehold.name.trim().toLowerCase() == 'personal';

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 20.0),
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
                                  _onSpaceChanged(val);
                                },
                                itemBuilder: (context) {
                                  return hState.households.map((h) {
                                    final isSelected = h.id == currentSelectedId;
                                    final isPersonal = h.isPersonal || h.name.trim().toLowerCase() == 'personal';
                                    return PopupMenuItem<String>(
                                      value: h.id,
                                      height: 52,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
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
                                                      ? Theme.of(context).colorScheme.primary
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
                                                color: Theme.of(context).colorScheme.primary,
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
                                    fillColor: isDark ? const Color(0xFF161F28) : Theme.of(context).cardColor,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide(
                                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                                        width: 1,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide(
                                        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                                        width: 1,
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
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    const Text('Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),
                    IgnorePointer(
                      ignoring: isReadOnly,
                      child: CategoryPicker(
                        selectedCategory: _selectedCategory,
                        onSelected: (cat) => setState(() => _selectedCategory = cat),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Itemize Contents / Breakdown Section
                    _buildItemizedBreakdownSection(isDark),
                    const SizedBox(height: 20),
                    if (!_isPersonalSpace && _currentMembers.length > 1) ...[
                      Theme(
                        data: Theme.of(context).copyWith(
                          splashColor: Colors.transparent,
                          highlightColor: Colors.transparent,
                        ),
                        child: PopupMenuButton<String>(
                          tooltip: 'Select Paid By',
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
                            setState(() {
                              _payerSelection = val;
                              if (val != 'multiple') {
                                _paidByAmounts.clear();
                              }
                            });
                          },
                          itemBuilder: (context) {
                            final List<PopupMenuEntry<String>> menuItems = [];

                            for (final member in _currentMembers) {
                              final uid = member['uid'] ?? '';
                              final isSelected = _payerSelection == uid;
                              final isMe = uid == widget.currentUserId;
                              final name = isMe ? 'You' : (member['displayName'] ?? 'Unknown');
                              final photoUrl = member['photoUrl'];
                              final avatar = getAvatarProvider(photoUrl);

                              menuItems.add(
                                PopupMenuItem<String>(
                                  value: uid,
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: isMe
                                                ? const Color(0xFF059669).withValues(alpha: 0.15)
                                                : Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: (photoUrl != null && photoUrl.isNotEmpty && avatar != null)
                                              ? ClipRRect(
                                                  borderRadius: BorderRadius.circular(10),
                                                  child: Image(
                                                    image: avatar,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (_, __, ___) => Icon(
                                                      isMe ? Icons.person_rounded : Icons.person_outline_rounded,
                                                      size: 19,
                                                      color: isMe ? const Color(0xFF059669) : Theme.of(context).colorScheme.primary,
                                                    ),
                                                  ),
                                                )
                                              : Icon(
                                                  isMe ? Icons.person_rounded : Icons.person_outline_rounded,
                                                  size: 19,
                                                  color: isMe ? const Color(0xFF059669) : Theme.of(context).colorScheme.primary,
                                                ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            name,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                              color: isSelected
                                                  ? Theme.of(context).colorScheme.primary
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
                                            color: Theme.of(context).colorScheme.primary,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }

                            menuItems.add(const PopupMenuDivider(height: 8));

                            final isAllSelected = _payerSelection == 'all';
                            menuItems.add(
                              PopupMenuItem<String>(
                                value: 'all',
                                height: 52,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isAllSelected
                                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0284C7).withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.groups_rounded,
                                          size: 19,
                                          color: Color(0xFF0284C7),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          'Everyone (Paid own share)',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: isAllSelected ? FontWeight.w700 : FontWeight.w500,
                                            color: isAllSelected
                                                ? Theme.of(context).colorScheme.primary
                                                : (isDark ? Colors.white : const Color(0xFF1E293B)),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (isAllSelected)
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 18,
                                          color: Theme.of(context).colorScheme.primary,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );

                            final isMultipleSelected = _payerSelection == 'multiple';
                            menuItems.add(
                              PopupMenuItem<String>(
                                value: 'multiple',
                                height: 52,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isMultipleSelected
                                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.call_split_rounded,
                                          size: 19,
                                          color: Color(0xFF8B5CF6),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          'Multiple People...',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: isMultipleSelected ? FontWeight.w700 : FontWeight.w500,
                                            color: isMultipleSelected
                                                ? Theme.of(context).colorScheme.primary
                                                : (isDark ? Colors.white : const Color(0xFF1E293B)),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (isMultipleSelected)
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 18,
                                          color: Theme.of(context).colorScheme.primary,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );

                            return menuItems;
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Paid By',
                              floatingLabelBehavior: FloatingLabelBehavior.always,
                              labelStyle: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: (isDark ? Colors.white70 : const Color(0xFF475569)),
                              ),
                              prefixIcon: Icon(
                                _isPayerMe
                                    ? Icons.person_rounded
                                    : (_payerSelection == 'all'
                                        ? Icons.groups_rounded
                                        : (_payerSelection == 'multiple'
                                            ? Icons.call_split_rounded
                                            : Icons.person_outline_rounded)),
                                color: _isPayerMe
                                    ? const Color(0xFF059669)
                                    : (_payerSelection == 'all'
                                        ? const Color(0xFF0284C7)
                                        : (_payerSelection == 'multiple'
                                            ? const Color(0xFF8B5CF6)
                                            : Theme.of(context).colorScheme.primary)),
                                size: 22,
                              ),
                              suffixIcon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF64748B),
                                size: 24,
                              ),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF161F28) : Theme.of(context).cardColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                                  width: 1,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                                  width: 1,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            ),
                            child: Text(
                              _payerDisplayLabel,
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
                      if (_payerSelection == 'multiple') ...[
                        const SizedBox(height: 16),
                        const Text('Enter amount paid by each person:', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        ..._currentMembers.map((member) {
                          final isMe = member['uid'] == widget.currentUserId;
                          final label = isMe ? 'You' : (member['displayName'] ?? 'Unknown');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontWeight: isMe ? FontWeight.w700 : FontWeight.w500,
                                      color: isMe ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669)) : null,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 120,
                                  child: TextFormField(
                                    readOnly: isReadOnly,
                                    initialValue: _paidByAmounts[member['uid']]?.toString() ?? '',
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: isDark ? const Color(0xFF161F28) : Theme.of(context).cardColor,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                                        ),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                      prefixText: _currentCurrencySymbol,
                                      isDense: true,
                                    ),
                                    onChanged: (val) {
                                      final amount = double.tryParse(val) ?? 0.0;
                                      setState(() {
                                        if (amount > 0) {
                                          _paidByAmounts[member['uid']!] = amount;
                                        } else {
                                          _paidByAmounts.remove(member['uid']);
                                        }
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 24),
                    ],
                    Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Date', style: TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(DateFormat.yMMMd().format(_selectedDate)),
                        trailing: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: (isDark ? const Color(0xFF10B981) : const Color(0xFF1B4332)).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                            color: isDark ? const Color(0xFF34D399) : const Color(0xFF1B4332),
                          ),
                        ),
                        onTap: isReadOnly ? null : _pickDate,
                      ),
                    ),
                    const Divider(),
                    Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.alarm_rounded,
                            size: 20,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        title: const Text(
                          'Bill Due Alarm',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        subtitle: Text(
                          _setBillAlarm
                              ? 'Alarm scheduled for ${_billAlarmTime.format(context)}'
                              : 'Set a designated-hour alarm for this bill',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                        trailing: Switch(
                          value: _setBillAlarm,
                          activeThumbColor: const Color(0xFF10B981),
                          onChanged: isReadOnly
                              ? null
                              : (val) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _setBillAlarm = val);
                                },
                        ),
                      ),
                    ),
                    if (_setBillAlarm) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 48, top: 2, bottom: 8),
                        child: Row(
                          children: [
                            Text(
                              'Designated Alarm Hour: ',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.schedule_rounded, size: 15),
                              label: Text(_billAlarmTime.format(context)),
                              onPressed: isReadOnly ? null : _pickBillAlarmTime,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Divider(),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.notes_rounded,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Notes (optional)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _notesController,
                      readOnly: isReadOnly,
                      decoration: InputDecoration(
                        hintText: 'Add remarks, receipt details, or personal notes...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF1E293B).withValues(alpha: 0.5)
                            : const Color(0xFFF3F4F6),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                            width: 1,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                            width: 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: Theme.of(context).colorScheme.primary,
                            width: 1.3,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      style: const TextStyle(fontSize: 13.5),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (!_isPersonalSpace && _currentMembers.length > 1)
                IgnorePointer(
                  ignoring: isReadOnly,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _amountController,
                    builder: (context, value, child) {
                      final currentAmount = double.tryParse(value.text) ?? 0.0;
                      return SplitSelector(
                        splitType: _splitType,
                        onSplitTypeChanged: (type) {
                          _splitType = type;
                          if (mounted) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) setState(() {});
                            });
                          }
                        },
                        splits: _splits,
                        onSplitsChanged: (newSplits) {
                          _splits = newSplits;
                          if (mounted) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) setState(() {});
                            });
                          }
                        },
                        totalAmount: currentAmount,
                        currentUserId: widget.currentUserId,
                        householdMembers: _currentMembers,
                        currencySymbol: _currentCurrencySymbol,
                        currencyFormatter: _currentCurrencyFormatter,
                      );
                    },
                  ),
                ),
              
              if (!isReadOnly) ...[
                const SizedBox(height: 32),
                PremiumPrimaryButton(
                  width: double.infinity,
                  height: 52,
                  isLoading: _isSubmitting,
                  onPressed: _isSubmitting ? null : _submit,
                  label: isEditing ? 'Save Changes' : 'Add Expense',
                ),
              ],
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    ),
  );
}
}
