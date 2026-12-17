import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/constants/currency_constants.dart';
import '../../../../core/widgets/currency_picker_bottom_sheet.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../household/presentation/bloc/household_bloc.dart';
import '../../domain/entities/vault_asset.dart';
import '../../services/vault_asset_service.dart';

class AddAssetPage extends StatefulWidget {
  final VaultAsset? existingAsset;
  const AddAssetPage({super.key, this.existingAsset});

  @override
  State<AddAssetPage> createState() => _AddAssetPageState();
}

class _AddAssetPageState extends State<AddAssetPage> {
  final _formKey = GlobalKey<FormState>();
  final VaultAssetService _service = VaultAssetService();

  late TextEditingController _nameController;
  late TextEditingController _brandController;
  late TextEditingController _modelController;
  late TextEditingController _serialController;
  late TextEditingController _priceController;
  late TextEditingController _storeController;
  late TextEditingController _notesController;
  late TextEditingController _warrantyNotesController;
  late TextEditingController _supportPhoneController;

  String _selectedCategory = 'Appliances';
  String _selectedCurrency = 'PKR';
  DateTime _purchaseDate = DateTime.now();
  int _warrantyMonths = 12; // 0 = Lifetime
  bool _isLifetime = false;
  String? _receiptImagePath;
  bool _isAnalyzingAI = false;
  bool _enableReminder = false;
  String _reminderTitle = 'Replace Water Filter';
  int _reminderFrequencyMonths = 6;
  bool _isSaving = false;

  final List<String> _categories = [
    'Appliances',
    'Electronics',
    'Home Systems',
    'Vehicles',
    'Furniture',
    'Tools',
    'Other',
  ];

  final List<Map<String, dynamic>> _warrantyPresets = [
    {'label': '6 Months', 'months': 6},
    {'label': '1 Year', 'months': 12},
    {'label': '2 Years', 'months': 24},
    {'label': '3 Years', 'months': 36},
    {'label': '5 Years', 'months': 60},
    {'label': '10 Years', 'months': 120},
    {'label': 'Lifetime', 'months': 0},
  ];

  @override
  void initState() {
    super.initState();
    final asset = widget.existingAsset;
    _nameController = TextEditingController(text: asset?.name ?? '');
    _brandController = TextEditingController(text: asset?.brand ?? '');
    _modelController = TextEditingController(text: asset?.modelNumber ?? '');
    _serialController = TextEditingController(text: asset?.serialNumber ?? '');
    _priceController = TextEditingController(
      text: asset != null && asset.purchasePrice > 0
          ? asset.purchasePrice.toStringAsFixed(2)
          : '',
    );
    _storeController = TextEditingController(text: asset?.storeName ?? '');
    _notesController = TextEditingController(text: asset?.notes ?? '');
    _warrantyNotesController = TextEditingController(
      text: asset?.warrantyNotes ?? '',
    );
    _supportPhoneController = TextEditingController(
      text: asset?.supportPhone ?? '',
    );

    if (asset != null) {
      _selectedCategory = asset.category;
      _selectedCurrency = asset.currency;
      _purchaseDate = asset.purchaseDate;
      _warrantyMonths = asset.warrantyDurationMonths;
      _isLifetime = asset.isLifetime;
      _receiptImagePath = asset.receiptImagePath;
      if (asset.reminders.isNotEmpty) {
        _enableReminder = true;
        _reminderTitle = asset.reminders.first.title;
        _reminderFrequencyMonths = asset.reminders.first.frequencyMonths;
      }
    }
  }

  bool _initializedCurrency = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedCurrency) {
      _initializedCurrency = true;
      if (widget.existingAsset == null) {
        _selectedCurrency = _getSpaceCurrency();
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _serialController.dispose();
    _priceController.dispose();
    _storeController.dispose();
    _notesController.dispose();
    _warrantyNotesController.dispose();
    _supportPhoneController.dispose();
    super.dispose();
  }

  String _getHouseholdId() {
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded && hState.activeHouseholdId != null) {
      return hState.activeHouseholdId!;
    }
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      return authState.user.activeHouseholdId ??
          authState.user.personalHouseholdId ??
          '';
    }
    return '';
  }

  String _getUserId() {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      return authState.user.uid;
    }
    return '';
  }

  String _getSpaceCurrency() {
    final hState = context.read<HouseholdBloc>().state;
    if (hState is HouseholdsLoaded && hState.activeHouseholdId != null) {
      final active = hState.households.where(
        (h) => h.id == hState.activeHouseholdId,
      ).firstOrNull;
      if (active != null) return active.currency;
    }
    return 'USD';
  }

  DateTime get _calculatedExpiryDate {
    if (_isLifetime) return DateTime(2099, 12, 31);
    return DateTime(
      _purchaseDate.year,
      _purchaseDate.month + _warrantyMonths,
      _purchaseDate.day,
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 2000,
      );
      if (file != null) {
        setState(() {
          _receiptImagePath = file.path;
        });

        // Prompt user if they want AI Auto-fill
        if (mounted) {
          _showAiScanDialog(file);
        }
      }
    } on PlatformException catch (e) {
      if (mounted) {
        if (e.code == 'camera_access_denied' || e.code.contains('denied')) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Access was denied. Please allow permission in device settings.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Photo error: ${e.message}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick photo: $e')),
        );
      }
    }
  }

  void _showAiScanDialog(XFile file) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Smart Extraction',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Powered by SettleSmart AI',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Would you like SettleSmart to automatically extract the appliance name, brand, model, purchase price, and warranty details from your receipt?',
              style: TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Enter Manually'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Scan & Auto-Fill'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _runAiAutoFill(file);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runAiAutoFill(XFile file) async {
    setState(() => _isAnalyzingAI = true);
    final data = await _service.parseReceiptWithAI(file);
    setState(() => _isAnalyzingAI = false);

    if (data == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not auto-extract details. Please fill manually.'),
          ),
        );
      }
      return;
    }

    setState(() {
      if (data['name'] is String && (data['name'] as String).isNotEmpty) {
        _nameController.text = data['name'] as String;
      }
      if (data['brand'] is String && (data['brand'] as String).isNotEmpty) {
        _brandController.text = data['brand'] as String;
      }
      if (data['modelNumber'] is String && (data['modelNumber'] as String).isNotEmpty) {
        _modelController.text = data['modelNumber'] as String;
      }
      if (data['serialNumber'] is String && (data['serialNumber'] as String).isNotEmpty) {
        _serialController.text = data['serialNumber'] as String;
      }
      if (data['totalPrice'] is num && (data['totalPrice'] as num) > 0) {
        _priceController.text = (data['totalPrice'] as num).toStringAsFixed(2);
      }
      if (data['storeName'] is String && (data['storeName'] as String).isNotEmpty) {
        _storeController.text = data['storeName'] as String;
      }
      if (data['category'] is String) {
        final cat = data['category'] as String;
        final match = _categories.firstWhere(
          (c) => c.toLowerCase() == cat.toLowerCase(),
          orElse: () => _selectedCategory,
        );
        _selectedCategory = match;
      }
      if (data['date'] is String) {
        final parsedDate = DateTime.tryParse(data['date'].toString());
        if (parsedDate != null) {
          _purchaseDate = parsedDate;
        }
      }
      if (data['warrantyMonths'] is num) {
        final m = (data['warrantyMonths'] as num).toInt();
        if (m > 0) {
          _warrantyMonths = m;
          _isLifetime = false;
        }
      }
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Appliance details extracted successfully!'),
            ],
          ),
          backgroundColor: Colors.teal.shade700,
        ),
      );
    }
  }

  Future<void> _saveAsset() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final hid = _getHouseholdId();
      final uid = _getUserId();
      final currency = _selectedCurrency;

      final price = double.tryParse(_priceController.text.trim()) ?? 0.0;

      List<MaintenanceReminder> reminders = [];
      if (_enableReminder && _reminderTitle.isNotEmpty) {
        final nextDate = DateTime(
          _purchaseDate.year,
          _purchaseDate.month + _reminderFrequencyMonths,
          _purchaseDate.day,
        );
        reminders.add(
          MaintenanceReminder(
            id: const Uuid().v4(),
            title: _reminderTitle,
            frequencyMonths: _reminderFrequencyMonths,
            nextDueDate: nextDate,
          ),
        );
      }

      final asset = VaultAsset(
        id: widget.existingAsset?.id ?? const Uuid().v4(),
        householdId: hid,
        userId: uid,
        name: _nameController.text.trim(),
        category: _selectedCategory,
        brand: _brandController.text.trim(),
        modelNumber: _modelController.text.trim(),
        serialNumber: _serialController.text.trim(),
        purchasePrice: price,
        currency: currency,
        purchaseDate: _purchaseDate,
        warrantyDurationMonths: _isLifetime ? 0 : _warrantyMonths,
        warrantyExpiryDate: _calculatedExpiryDate,
        receiptImagePath: _receiptImagePath,
        storeName: _storeController.text.trim().isEmpty ? null : _storeController.text.trim(),
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        warrantyNotes: _warrantyNotesController.text.trim().isEmpty ? null : _warrantyNotesController.text.trim(),
        supportPhone: _supportPhoneController.text.trim().isEmpty ? null : _supportPhoneController.text.trim(),
        supportUrl: null,
        reminders: reminders.isNotEmpty ? reminders : (widget.existingAsset?.reminders ?? const []),
        maintenanceLogs: widget.existingAsset?.maintenanceLogs ?? const [],
        createdAt: widget.existingAsset?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await _service.saveAsset(asset);

      if (mounted) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.shield_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(
                  widget.existingAsset != null
                      ? 'Asset updated in SettleSmart Vault'
                      : 'Asset recorded in SettleSmart Vault!',
                ),
              ],
            ),
            backgroundColor: Colors.teal.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save asset: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingAsset != null ? 'Edit Asset' : 'Record New Asset',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveAsset,
            child: _isSaving
                ? const CustomLoadingIndicator.button(size: 28)
                : const Text(
                    'Save',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                // Receipt Photo Banner
                _buildReceiptPicker(theme, isDark),
                const SizedBox(height: 24),

                // Section 1: Appliance & Asset Details
                _buildSectionHeader(theme, 'Asset Information', Icons.kitchen_rounded),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Asset / Appliance Name *',
                    hintText: 'e.g. French Door Refrigerator, 65" OLED TV',
                    prefixIcon: Icon(Icons.badge_rounded),
                  ),
                  validator: (val) =>
                      (val == null || val.trim().isEmpty) ? 'Please enter a name' : null,
                ),
                const SizedBox(height: 14),

                // Category Chips
                Text(
                  'Category',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((cat) {
                    final isSelected = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _brandController,
                        decoration: const InputDecoration(
                          labelText: 'Brand / Make',
                          hintText: 'Samsung, LG, Sony',
                          prefixIcon: Icon(Icons.business_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _modelController,
                        decoration: const InputDecoration(
                          labelText: 'Model Number',
                          hintText: 'RF28R7351SR',
                          prefixIcon: Icon(Icons.qr_code_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _serialController,
                  decoration: const InputDecoration(
                    labelText: 'Serial Number',
                    hintText: 'Crucial for warranty claims (e.g. SN-89214)',
                    prefixIcon: Icon(Icons.numbers_rounded),
                  ),
                ),
                const SizedBox(height: 28),

                // Section 2: Financial & Purchase Info
                _buildSectionHeader(theme, 'Purchase & Proof', Icons.receipt_long_rounded),
                const SizedBox(height: 12),

                // Currency Selector Tile
                InkWell(
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    final picked = await CurrencyPickerBottomSheet.show(
                      context,
                      _selectedCurrency,
                    );
                    if (picked != null) {
                      setState(() => _selectedCurrency = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                      border: Border.all(color: theme.colorScheme.outlineVariant),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isDark
                                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.10),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.20),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                getCurrencySymbol(_selectedCurrency),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Purchase Currency',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  '$_selectedCurrency (${getCurrencySymbol(_selectedCurrency)})',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Change',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Purchase Price',
                          hintText: '0.00',
                          prefixIcon: Container(
                            width: 48,
                            alignment: Alignment.center,
                            child: Text(
                              getCurrencySymbol(_selectedCurrency),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _storeController,
                        decoration: const InputDecoration(
                          labelText: 'Store / Seller',
                          hintText: 'Best Buy, Costco',
                          prefixIcon: Icon(Icons.storefront_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _purchaseDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setState(() => _purchaseDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.colorScheme.outlineVariant),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.calendar_today_rounded, size: 20, color: theme.colorScheme.primary),
                            const SizedBox(width: 12),
                            Text(
                              'Purchase Date: ${DateFormat('MMMM d, yyyy').format(_purchaseDate)}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const Icon(Icons.edit_calendar_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // Section 3: Warranty Details
                _buildSectionHeader(theme, 'Warranty & Protection', Icons.verified_user_rounded),
                const SizedBox(height: 12),
                Text(
                  'Warranty Period',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _warrantyPresets.map((preset) {
                    final months = preset['months'] as int;
                    final isLifetime = months == 0;
                    final isSelected = isLifetime ? _isLifetime : (!_isLifetime && _warrantyMonths == months);
                    return ChoiceChip(
                      label: Text(preset['label'] as String),
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() {
                          if (isLifetime) {
                            _isLifetime = true;
                            _warrantyMonths = 0;
                          } else {
                            _isLifetime = false;
                            _warrantyMonths = months;
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                // Expiry Preview Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: (_isLifetime ? const Color(0xFF6366F1) : const Color(0xFF10B981)).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (_isLifetime ? const Color(0xFF6366F1) : const Color(0xFF10B981)).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        color: _isLifetime ? const Color(0xFF6366F1) : const Color(0xFF10B981),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _isLifetime
                              ? 'Protected for Life'
                              : 'Warranty Active until ${DateFormat('MMMM d, yyyy').format(_calculatedExpiryDate)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _isLifetime ? const Color(0xFF6366F1) : const Color(0xFF10B981),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _warrantyNotesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Coverage Notes',
                    hintText: 'e.g. 10-year compressor warranty, 1-year parts & labor',
                    prefixIcon: Icon(Icons.description_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _supportPhoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Customer Helpline / Support Phone',
                    hintText: 'e.g. 0333-4399934 or 1-800-PEL-CARE',
                    prefixIcon: Icon(Icons.support_agent_rounded),
                  ),
                ),
                const SizedBox(height: 28),

                // Section 4: Routine Service Care
                _buildSectionHeader(theme, 'Care & Maintenance Reminder', Icons.build_circle_rounded),
                const SizedBox(height: 8),
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Schedule Maintenance Reminder',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      'Remind to replace water filter, clean coils, or do routine servicing',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _enableReminder,
                    onChanged: (val) => setState(() => _enableReminder = val),
                  ),
                ),
                if (_enableReminder) ...[
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: _reminderTitle,
                    onChanged: (val) => _reminderTitle = val.trim(),
                    decoration: const InputDecoration(
                      labelText: 'Task Title',
                      hintText: 'e.g. Replace Water Filter',
                      prefixIcon: Icon(Icons.alarm_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: _reminderFrequencyMonths,
                    decoration: const InputDecoration(
                      labelText: 'Repeat Interval',
                      prefixIcon: Icon(Icons.repeat_rounded),
                    ),
                    items: const [
                      DropdownMenuItem(value: 3, child: Text('Every 3 Months')),
                      DropdownMenuItem(value: 6, child: Text('Every 6 Months (Recommended)')),
                      DropdownMenuItem(value: 12, child: Text('Every 12 Months (Annual)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _reminderFrequencyMonths = val);
                    },
                  ),
                ],
                const SizedBox(height: 36),

                // Big Save Button
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 54),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? const [
                              Color(0xFF064E3B),
                              Color(0xFF047857),
                              Color(0xFF065F46),
                            ]
                          : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.10),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF047857).withValues(
                          alpha: isDark ? 0.35 : 0.25,
                        ),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveAsset,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      padding: EdgeInsets.zero,
                    ),
                    child: _isSaving
                        ? const CustomLoadingIndicator.button(size: 38)
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.shield_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.existingAsset != null
                                        ? 'Update Asset'
                                        : 'Secure Asset in SettleSmart Vault',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.white,
                                      letterSpacing: 0.2,
                                    ),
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

          // Loading overlay during AI extraction
          if (_isAnalyzingAI)
            Container(
              color: Colors.black54,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(
                        'Analyzing Receipt with AI...',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Extracting serials, dates & warranty...',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(ThemeData theme, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _buildReceiptPicker(ThemeData theme, bool isDark) {
    final file = _receiptImagePath != null ? File(_receiptImagePath!) : null;
    final fileExists = file != null && file.existsSync();

    if (fileExists) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
              child: Image.file(
                file,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.receipt_rounded, size: 18, color: Colors.green),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Proof of Purchase Attached',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('Auto-Fill'),
                    onPressed: () => _runAiAutoFill(XFile(_receiptImagePath!)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    onPressed: () => setState(() => _receiptImagePath = null),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.document_scanner_rounded,
            size: 44,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 10),
          const Text(
            'Attach Proof of Purchase / Receipt',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            'Take a photo of your receipt or product sticker to auto-extract warranty info with SettleSmart AI.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                label: const Text('Camera'),
                onPressed: () => _pickImage(ImageSource.camera),
              ),
              const SizedBox(width: 12),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: const Text('Gallery'),
                onPressed: () => _pickImage(ImageSource.gallery),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
