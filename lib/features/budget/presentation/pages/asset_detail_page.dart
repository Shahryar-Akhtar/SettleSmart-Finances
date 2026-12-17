import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/currency_constants.dart';
import '../../../../core/utils/currency_extension.dart';
import '../../domain/entities/vault_asset.dart';
import '../../services/vault_asset_service.dart';
import 'add_asset_page.dart';

class AssetDetailPage extends StatefulWidget {
  final VaultAsset asset;
  const AssetDetailPage({super.key, required this.asset});

  @override
  State<AssetDetailPage> createState() => _AssetDetailPageState();
}

class _AssetDetailPageState extends State<AssetDetailPage> {
  final VaultAssetService _service = VaultAssetService();
  late VaultAsset _asset;

  @override
  void initState() {
    super.initState();
    _asset = widget.asset;
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _launchUrlOrPhone(String uriString) async {
    final uri = Uri.tryParse(uriString);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _deleteAsset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Asset?'),
        content: Text(
          'Are you sure you want to remove "${_asset.name}" and its warranty records from your vault?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _service.deleteAsset(_asset.id, _asset.householdId);
      if (mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  void _showAddServiceLogSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _AddServiceLogSheet(
        assetId: _asset.id,
        householdId: _asset.householdId,
        service: _service,
        onLogAdded: (updated) {
          if (mounted) setState(() => _asset = updated);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formatter = context.personalCurrencyFormatter;

    final hasReceiptImage =
        _asset.receiptImagePath != null && _asset.receiptImagePath!.isNotEmpty;
    final file = hasReceiptImage ? File(_asset.receiptImagePath!) : null;
    final fileExists = file != null && file.existsSync();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asset & Warranty Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            tooltip: 'Edit Asset',
            onPressed: () async {
              final result = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => AddAssetPage(existingAsset: _asset),
                ),
              );
              if (result == true) {
                final fresh = _service.getCachedAssets(_asset.householdId);
                final updated = fresh
                    .where((a) => a.id == _asset.id)
                    .firstOrNull;
                if (updated != null && mounted) {
                  setState(() => _asset = updated);
                }
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: 'Delete Asset',
            onPressed: _deleteAsset,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          // Certificate Hero Card
          _buildCertificateCard(theme, isDark, formatter),
          const SizedBox(height: 20),

          // Serial Number & Model Pill with One-Tap Copy
          _buildHardwareIdentCard(theme),
          const SizedBox(height: 20),

          // Receipt / Proof of Purchase Section
          if (fileExists) ...[
            _buildReceiptViewer(theme, file),
            const SizedBox(height: 20),
          ],

          // Care & Maintenance Reminders
          if (_asset.reminders.isNotEmpty) ...[
            _buildRemindersSection(theme),
            const SizedBox(height: 20),
          ],

          // Maintenance & Repair History Section
          _buildMaintenanceLogsSection(theme, formatter),
          const SizedBox(height: 20),

          // Customer Helpline Section
          if (_asset.supportPhone != null &&
              _asset.supportPhone!.isNotEmpty) ...[
            _buildSupportSection(theme),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }

  Widget _buildCertificateCard(
    ThemeData theme,
    bool isDark,
    NumberFormat formatter,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [const Color(0xFF1E3A8A), const Color(0xFF172554)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _asset.category.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _asset.statusColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _asset.statusColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _asset.warrantyStatus == WarrantyStatus.expired
                          ? Icons.highlight_off_rounded
                          : Icons.verified_rounded,
                      size: 14,
                      color: _asset.statusColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _asset.warrantyStatusLabel,
                      style: TextStyle(
                        color: _asset.statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _asset.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
            ),
          ),
          if (_asset.brand.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              _asset.brand,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
          const SizedBox(height: 20),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildCertDetail(
                'PURCHASE PRICE',
                '${getCurrencySymbol(_asset.currency)} ${_asset.purchasePrice.toStringAsFixed(_asset.purchasePrice.truncateToDouble() == _asset.purchasePrice ? 0 : 2)}',
              ),
              _buildCertDetail(
                'PURCHASE DATE',
                DateFormat('MMM d, yyyy').format(_asset.purchaseDate),
              ),
              _buildCertDetail(
                'EXPIRES',
                _asset.isLifetime
                    ? 'Lifetime'
                    : DateFormat('MMM d, yyyy')
                          .format(_asset.calculatedExpiryDate),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCertDetail(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildHardwareIdentCard(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.45,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.qr_code_2_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Product Identification',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_asset.serialNumber.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Serial Number',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  subtitle: Text(
                    _asset.serialNumber,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: IconButton.filledTonal(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    tooltip: 'Copy Serial Number',
                    onPressed: () =>
                        _copyToClipboard(_asset.serialNumber, 'Serial number'),
                  ),
                ),
              if (_asset.modelNumber.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Model Number',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  subtitle: Text(
                    _asset.modelNumber,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  trailing: IconButton.filledTonal(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    tooltip: 'Copy Model Number',
                    onPressed: () =>
                        _copyToClipboard(_asset.modelNumber, 'Model number'),
                  ),
                ),
              if (_asset.storeName != null && _asset.storeName!.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Retailer / Store',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  subtitle: Text(
                    _asset.storeName!,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (_asset.warrantyNotes != null &&
                  _asset.warrantyNotes!.isNotEmpty) ...[
                const Divider(height: 16),
                Text(
                  'Warranty Coverage Notes',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _asset.warrantyNotes!,
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptViewer(ThemeData theme, File file) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.45,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Icon(
                  Icons.receipt_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Proof of Purchase / Receipt',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: GestureDetector(
              onTap: () {
                // View full-screen image
                showDialog<void>(
                  context: context,
                  builder: (ctx) => Dialog.fullscreen(
                    child: Stack(
                      children: [
                        InteractiveViewer(
                          child: Center(child: Image.file(file)),
                        ),
                        Positioned(
                          top: 40,
                          right: 20,
                          child: IconButton.filled(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Image.file(
                    file,
                    width: double.infinity,
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                  Container(
                    margin: const EdgeInsets.all(12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.zoom_in_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Tap to inspect receipt',
                          style: TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemindersSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.45,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.alarm_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Care & Maintenance Schedule',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._asset.reminders.map((reminder) {
            final isDue = reminder.nextDueDate.isBefore(DateTime.now());
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDue
                      ? Colors.amber
                      : theme.colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      reminder.isCompleted
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: reminder.isCompleted ? Colors.green : Colors.grey,
                    ),
                    onPressed: () async {
                      await HapticFeedback.lightImpact();
                      final updated = await _service.toggleReminder(
                        _asset.id,
                        _asset.householdId,
                        reminder.id,
                      );
                      if (updated != null && mounted) {
                        setState(() => _asset = updated);
                      }
                    },
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reminder.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'Next due: ${DateFormat('MMMM d, yyyy').format(reminder.nextDueDate)} (Every ${reminder.frequencyMonths} mos)',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDue ? Colors.amber.shade800 : Colors.grey,
                            fontWeight: isDue
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMaintenanceLogsSection(ThemeData theme, NumberFormat formatter) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.45,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.history_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Maintenance & Service Log',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Log Service'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _showAddServiceLogSheet,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_asset.maintenanceLogs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'No service or repair history logged yet.\nTap "Log Service" whenever filters are replaced or servicing is done.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
              ),
            )
          else
            ..._asset.maintenanceLogs.map((log) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.handyman_rounded,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            log.serviceType,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          if (log.provider.isNotEmpty)
                            Text(
                              'By ${log.provider}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          if (log.notes.isNotEmpty)
                            Text(
                              log.notes,
                              style: const TextStyle(fontSize: 12, height: 1.3),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (log.cost > 0)
                          Text(
                            formatter.format(log.cost),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        Text(
                          DateFormat('MMM d, yyyy').format(log.date),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSupportSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.45,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.headset_mic_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Customer Care & Support',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
            label: Text('Call Helpline: ${_asset.supportPhone}'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => _launchUrlOrPhone('tel:${_asset.supportPhone}'),
          ),
        ],
      ),
    );
  }
}

class _AddServiceLogSheet extends StatefulWidget {
  final String assetId;
  final String householdId;
  final VaultAssetService service;
  final ValueChanged<VaultAsset> onLogAdded;

  const _AddServiceLogSheet({
    required this.assetId,
    required this.householdId,
    required this.service,
    required this.onLogAdded,
  });

  @override
  State<_AddServiceLogSheet> createState() => _AddServiceLogSheetState();
}

class _AddServiceLogSheetState extends State<_AddServiceLogSheet> {
  late final TextEditingController _serviceTypeController;
  late final TextEditingController _costController;
  late final TextEditingController _providerController;
  late final TextEditingController _notesController;
  DateTime _serviceDate = DateTime.now();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _serviceTypeController = TextEditingController();
    _costController = TextEditingController();
    _providerController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _serviceTypeController.dispose();
    _costController.dispose();
    _providerController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.handyman_rounded,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Log Service or Repair',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Track maintenance to protect warranty validity',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _serviceTypeController,
              decoration: InputDecoration(
                labelText: 'Service Type *',
                hintText: 'e.g. Oil change, Screen repair, Battery replacement',
                prefixIcon: const Icon(Icons.build_rounded),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _costController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Cost',
                      hintText: '0.00',
                      prefixIcon: const Icon(Icons.attach_money_rounded),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _serviceDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _serviceDate = picked);
                      }
                    },
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(
                      '${_serviceDate.day}/${_serviceDate.month}/${_serviceDate.year}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _providerController,
              decoration: InputDecoration(
                labelText: 'Service Provider / Shop',
                hintText: 'e.g. Apple Genius Bar, Local mechanic',
                prefixIcon: const Icon(Icons.store_rounded),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Notes',
                hintText: 'Any specific details about the repair or parts used',
                prefixIcon: const Icon(Icons.notes_rounded),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _isSubmitting
                  ? null
                  : () async {
                      if (_serviceTypeController.text.trim().isEmpty) return;
                      setState(() => _isSubmitting = true);
                      try {
                        final log = MaintenanceLog(
                          id: const Uuid().v4(),
                          date: _serviceDate,
                          serviceType: _serviceTypeController.text.trim(),
                          cost:
                              double.tryParse(_costController.text.trim()) ??
                              0.0,
                          provider: _providerController.text.trim(),
                          notes: _notesController.text.trim(),
                        );
                        final updated = await widget.service.addMaintenanceLog(
                          widget.assetId,
                          widget.householdId,
                          log,
                        );
                        if (updated != null && mounted) {
                          widget.onLogAdded(updated);
                          if (context.mounted) Navigator.pop(context);
                        }
                      } finally {
                        if (mounted) {
                          setState(() => _isSubmitting = false);
                        }
                      }
                    },
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_isSubmitting ? 'Saving...' : 'Save Service Record'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
