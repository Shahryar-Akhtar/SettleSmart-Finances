import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/currency_constants.dart';
import '../../../../core/utils/currency_extension.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../household/presentation/bloc/household_bloc.dart';
import '../../domain/entities/vault_asset.dart';
import '../../services/vault_asset_service.dart';

class AssetVaultPage extends StatefulWidget {
  const AssetVaultPage({super.key});

  @override
  State<AssetVaultPage> createState() => _AssetVaultPageState();
}

class _AssetVaultPageState extends State<AssetVaultPage> {
  final VaultAssetService _service = VaultAssetService();
  List<VaultAsset> _assets = [];
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _selectedWarrantyFilter = 'All';
  final TextEditingController _searchController = TextEditingController();

  final List<String> _categories = [
    'All',
    'Appliances',
    'Electronics',
    'Home Systems',
    'Vehicles',
    'Furniture',
    'Tools',
    'Other',
  ];

  final List<String> _warrantyFilters = [
    'All',
    'Active',
    'Expiring Soon',
    'Expired',
  ];

  @override
  void initState() {
    super.initState();
    final hid = _getHouseholdId();
    _assets = _service.getCachedAssets(hid);
    _syncRemoteAssets(hid);
  }

  @override
  void dispose() {
    _searchController.dispose();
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

  Future<void> _syncRemoteAssets(String hid) async {
    if (hid.isEmpty) return;
    try {
      final fresh = await _service.loadAssets(hid);
      if (mounted) {
        setState(() {
          _assets = fresh;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadAssets() async {
    final hid = _getHouseholdId();
    if (hid.isEmpty) return;

    final fresh = await _service.loadAssets(hid);
    if (mounted) {
      setState(() {
        _assets = fresh;
      });
    }
  }

  List<VaultAsset> get _filteredAssets {
    return _assets.where((asset) {
      // Category filter
      if (_selectedCategory != 'All' &&
          asset.category.toLowerCase() != _selectedCategory.toLowerCase()) {
        return false;
      }

      // Warranty filter
      if (_selectedWarrantyFilter == 'Active' &&
          asset.warrantyStatus != WarrantyStatus.active &&
          asset.warrantyStatus != WarrantyStatus.lifetime) {
        return false;
      }
      if (_selectedWarrantyFilter == 'Expiring Soon' &&
          asset.warrantyStatus != WarrantyStatus.expiringSoon) {
        return false;
      }
      if (_selectedWarrantyFilter == 'Expired' &&
          asset.warrantyStatus != WarrantyStatus.expired) {
        return false;
      }

      // Search query
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesName = asset.name.toLowerCase().contains(q);
        final matchesBrand = asset.brand.toLowerCase().contains(q);
        final matchesModel = asset.modelNumber.toLowerCase().contains(q);
        final matchesSerial = asset.serialNumber.toLowerCase().contains(q);
        final matchesStore = (asset.storeName ?? '').toLowerCase().contains(q);
        if (!matchesName &&
            !matchesBrand &&
            !matchesModel &&
            !matchesSerial &&
            !matchesStore) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formatter = context.personalCurrencyFormatter;

    final totalProtectedValue = _assets.fold<double>(
      0.0,
      (sum, a) => sum + a.purchasePrice,
    );
    final activeCount = _assets.where(
      (a) => a.warrantyStatus == WarrantyStatus.active || a.isLifetime,
    ).length;
    final expiringCount = _assets.where(
      (a) => a.warrantyStatus == WarrantyStatus.expiringSoon,
    ).length;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  Icons.shield_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                const Text(
                  'SettleSmart Vault',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Text(
              'Appliance & Warranty Hub',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _assets.isEmpty
          ? null
          : Container(
              height: 48,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: FloatingActionButton.extended(
                heroTag: 'fab_asset_vault',
                backgroundColor: Colors.transparent,
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add_a_photo_rounded, color: Colors.white, size: 20),
                label: const Text(
                  'Record Asset',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                ),
                onPressed: () async {
                  unawaited(HapticFeedback.lightImpact());
                  final result = await context.push<bool>('/budget/vault/add');
                  if (result == true) {
                    unawaited(_loadAssets());
                  }
                },
              ),
            ),
      body: _assets.isEmpty
          ? _buildInitialEmptyState(theme, isDark)
          : RefreshIndicator(
              onRefresh: _loadAssets,
              child: CustomScrollView(
                slivers: [
                  // Hero Metric Banner
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: _buildHeroCard(
                        theme,
                        isDark,
                        formatter,
                        totalProtectedValue,
                        activeCount,
                        expiringCount,
                      ),
                    ),
                  ),

                  // Search Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() => _searchQuery = val.trim()),
                        decoration: InputDecoration(
                          hintText: 'Search refrigerator, serial #, brand...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 22),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.5,
                          ),
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Category Filter Pills
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 4),
                      child: SizedBox(
                        height: 38,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: _categories.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final cat = _categories[index];
                            final isSelected = _selectedCategory == cat;
                            return ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onSurface,
                              ),
                              selectedColor: theme.colorScheme.primary,
                              backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide.none,
                              ),
                              showCheckmark: false,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedCategory = cat);
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // Warranty Status Filter Pills
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 12),
                      child: SizedBox(
                        height: 32,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: _warrantyFilters.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final filter = _warrantyFilters[index];
                            final isSelected = _selectedWarrantyFilter == filter;
                            Color chipColor = theme.colorScheme.primary;
                            if (filter == 'Active') chipColor = const Color(0xFF10B981);
                            if (filter == 'Expiring Soon') chipColor = const Color(0xFFF59E0B);
                            if (filter == 'Expired') chipColor = const Color(0xFF94A3B8);

                            return FilterChip(
                              label: Text(filter),
                              selected: isSelected,
                              labelStyle: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              selectedColor: chipColor,
                              backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide.none,
                              ),
                              showCheckmark: false,
                              padding: EdgeInsets.zero,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedWarrantyFilter = filter);
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // Asset Cards List or Search Empty State
                  if (_filteredAssets.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildSearchEmptyState(theme, isDark),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final asset = _filteredAssets[index];
                            return _buildAssetCard(theme, isDark, formatter, asset);
                          },
                          childCount: _filteredAssets.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildHeroCard(
    ThemeData theme,
    bool isDark,
    NumberFormat formatter,
    double totalValue,
    int activeCount,
    int expiringCount,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
              : [const Color(0xFF1B4332), const Color(0xFF2D6A4F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF047857)).withValues(
              alpha: 0.25,
            ),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.verified_user_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_assets.length} Assets Protected',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (expiringCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 14,
                        color: Color(0xFFFDE68A),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$expiringCount Expiring Soon',
                        style: const TextStyle(
                          color: Color(0xFFFDE68A),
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
          const Text(
            'TOTAL PROTECTED ASSET VALUE',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatter.format(totalValue),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildHeroBadge(
                Icons.check_circle_rounded,
                '$activeCount Active Warranties',
                const Color(0xFF34D399),
              ),
              const SizedBox(width: 14),
              _buildHeroBadge(
                Icons.event_note_rounded,
                '${_assets.fold<int>(0, (sum, a) => sum + a.reminders.length)} Care Tasks',
                Colors.white70,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBadge(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildAssetCard(
    ThemeData theme,
    bool isDark,
    dynamic formatter,
    VaultAsset asset,
  ) {
    final hasReceiptImage =
        asset.receiptImagePath != null && asset.receiptImagePath!.isNotEmpty;
    final file = hasReceiptImage ? File(asset.receiptImagePath!) : null;
    final fileExists = file != null && file.existsSync();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () async {
            unawaited(HapticFeedback.lightImpact());
            final result = await context.push<bool>(
              '/budget/vault/detail',
              extra: asset,
            );
            if (result == true) {
              unawaited(_loadAssets());
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Thumbnail or Category Icon
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: asset.statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: asset.statusColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: fileExists
                        ? Image.file(
                            file,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              asset.categoryIcon,
                              color: asset.statusColor,
                              size: 26,
                            ),
                          )
                        : Icon(
                            asset.categoryIcon,
                            color: asset.statusColor,
                            size: 26,
                          ),
                  ),
                ),
                const SizedBox(width: 14),

                // Asset Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (asset.brand.isNotEmpty) ...[
                            Text(
                              asset.brand,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const Text(' • ', style: TextStyle(color: Colors.grey)),
                          ],
                          Flexible(
                            child: Text(
                              asset.modelNumber.isNotEmpty
                                  ? 'Mod: ${asset.modelNumber}'
                                  : asset.category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Warranty Badge Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: asset.statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: asset.statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              asset.warrantyStatusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: asset.statusColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),

                // Price & Arrow
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${getCurrencySymbol(asset.currency)} ${asset.purchasePrice.toStringAsFixed(asset.purchasePrice.truncateToDouble() == asset.purchasePrice ? 0 : 2)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('MMM yyyy').format(asset.purchaseDate),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInitialEmptyState(ThemeData theme, bool isDark) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.22),
                    blurRadius: 24,
                    spreadRadius: 3,
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.1),
                  width: 1,
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.shield_outlined,
                  size: 40,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Your Asset & Warranty Vault is Empty',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.3,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Imagine buying a \$1,500 refrigerator or new laptop. Snap a photo of the receipt to store warranty dates, serial numbers, proof of purchase, and maintenance schedules — all in SettleSmart.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 32),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 320),
              height: 52,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                      : const [Color(0xFF1B4332), Color(0xFF2D6A4F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF047857).withValues(alpha: isDark ? 0.35 : 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.15 : 0.1),
                  width: 1,
                ),
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.add_a_photo_rounded, color: Colors.white, size: 20),
                label: const Text(
                  'Record Your First Asset',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                onPressed: () async {
                  unawaited(HapticFeedback.lightImpact());
                  final result = await context.push<bool>('/budget/vault/add');
                  if (result == true) {
                    unawaited(_loadAssets());
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchEmptyState(ThemeData theme, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.search_off_rounded,
                size: 44,
                color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No matching appliances found',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try searching for a different keyword or category.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
