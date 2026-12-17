import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:homehq/core/router/route_names.dart';
import 'package:homehq/core/theme/app_colors.dart';
import 'package:homehq/core/widgets/app_avatar.dart';
import 'package:homehq/core/widgets/currency_picker_bottom_sheet.dart';
import 'package:homehq/core/widgets/guest_guard.dart';
import 'package:homehq/core/widgets/loading_overlay.dart';
import 'package:homehq/core/widgets/offline_guard.dart';
import 'package:homehq/core/widgets/offline_notice_bottom_sheet.dart';
import 'package:homehq/features/auth/domain/entities/app_user.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';
import 'package:homehq/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:homehq/features/mascot/mascot.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  void _showEditNameDialog(BuildContext context, String currentName) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return _EditDisplayNameDialog(
          currentName: currentName,
          onSave: (newName) {
            context.read<AuthBloc>().add(
              UpdateProfileRequested(displayName: newName),
            );
            context.read<HouseholdBloc>().add(RefreshHouseholdEvent());
          },
        );
      },
    );
  }

  void _pickAndUploadPhoto(BuildContext context) {
    _showProfilePhotoPickerSheet(context);
  }

  void _showProfilePhotoPickerSheet(BuildContext context) {
    HapticFeedback.mediumImpact();
    GuestGuard.execute(context, () {
      final theme = Theme.of(context);
      final isDark = theme.brightness == Brightness.dark;

      showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (bottomSheetContext) {
          return Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(
                top: BorderSide(
                  color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08),
                  width: 1,
                ),
              ),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Profile Photo',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF10B981), size: 22),
                    ),
                    title: const Text('Take Photo', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Use your device camera'),
                    onTap: () {
                      Navigator.of(bottomSheetContext).pop();
                      _pickImage(context, ImageSource.camera);
                    },
                  ),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.photo_library_rounded, color: Colors.blue, size: 22),
                    ),
                    title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Select an image from your library'),
                    onTap: () {
                      Navigator.of(bottomSheetContext).pop();
                      _pickImage(context, ImageSource.gallery);
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      );
    });
  }

  Future<void> _pickImage(BuildContext context, ImageSource source) async {
    HapticFeedback.lightImpact();
    if (!OfflineGuard.isOnlineFast) {
      if (context.mounted) {
        OfflineNoticeBottomSheet.show(context, featureName: 'Updating profile photo');
      }
      return;
    }
    try {
      final picker = ImagePicker();
      final xFile = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      final photoFile = xFile != null ? File(xFile.path) : null;
      if (photoFile != null && context.mounted) {
        context.read<AuthBloc>().add(
          UpdateProfileRequested(photoFile: photoFile),
        );
      }
    } on PlatformException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.code.contains('denied')
                ? 'Camera or photo library permission was denied. Please allow permission in settings.'
                : 'Error selecting photo: ${e.message}'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to select photo: $e')),
        );
      }
    }
  }

  void _copyEmail(BuildContext context, String email) {
    if (email.isEmpty || email == 'Not signed in') return;
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: email));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Email copied to clipboard'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showSignOutDialog(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          title: const Row(
            children: [
              Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 22),
              SizedBox(width: 10),
              Text('Sign Out', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: const Text(
            'Are you sure you want to sign out of SettleSmart?',
            style: TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: isDark ? Colors.white70 : const Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                HapticFeedback.mediumImpact().catchError((_) {});
                LoadingOverlay.show(context);
                context.read<AuthBloc>().add(const SignOutRequested());
              },
              child: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSectionHeader({
    required BuildContext context,
    required String title,
    Widget? trailingBadge,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
          if (trailingBadge != null) trailingBadge,
        ],
      ),
    );
  }

  Widget _buildGroupCard({
    required BuildContext context,
    required List<Widget> children,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
          width: 0.9,
        ),
        boxShadow: AppColors.shadowLevel1(Theme.of(context).brightness),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _buildActionTile({
    required BuildContext context,
    required Widget leadingIcon,
    required String title,
    String? subtitle,
    Widget? trailingWidget,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              leadingIcon,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: isDestructive
                            ? const Color(0xFFEF4444)
                            : (isDark ? Colors.white : const Color(0xFF0F172A)),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: isDestructive
                              ? const Color(0xFFEF4444).withValues(alpha: 0.8)
                              : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailingWidget ??
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: isDestructive
                        ? const Color(0xFFEF4444).withValues(alpha: 0.7)
                        : (isDark ? Colors.white38 : Colors.black26),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroProfileCard({
    required BuildContext context,
    required bool isDark,
    required bool isGuest,
    required String displayName,
    required String email,
    required String? photoUrl,
    required int totalSpaces,
    required String householdName,
    required String currencyCode,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF0A2218),
                  const Color(0xFF113225),
                  const Color(0xFF184232),
                ]
              : [
                  const Color(0xFF113D2D),
                  const Color(0xFF194D3A),
                  const Color(0xFF23654E),
                ],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.22),
          width: 1.2,
        ),
        boxShadow: AppColors.shadowLevel3(
          const Color(0xFF10B981),
          Theme.of(context).brightness,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              // Top Identity Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF34D399),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'SETTLESMART ID',
                    style: TextStyle(
                      color: Color(0xFF34D399),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isGuest ? Icons.person_outline_rounded : Icons.check_circle_rounded,
                      size: 12,
                      color: isGuest ? Colors.white70 : const Color(0xFF34D399),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isGuest ? 'Guest' : 'Verified Member',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Double Ring Avatar with Camera Action
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              GestureDetector(
                onTap: () => _pickAndUploadPhoto(context),
                child: Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF6EE7B7),
                        Color(0xFF10B981),
                        Color(0xFF047857),
                      ],
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? const Color(0xFF0A2218) : const Color(0xFF113D2D),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AppAvatar(
                          photoUrl: (!isGuest) ? photoUrl : null,
                          name: isGuest ? '' : displayName,
                          radius: 46,
                          fontSize: 34,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          foregroundColor: Colors.white,
                        ),
                        if (context.watch<AuthBloc>().state is AuthLoading)
                          Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black.withValues(alpha: 0.5),
                            ),
                            child: const Center(
                              child: SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _pickAndUploadPhoto(context),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF10B981), Color(0xFF059669)],
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white,
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.camera_alt_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Display Name + Sleek Edit Pencil
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  displayName,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    GuestGuard.execute(context, () async {
                      final canProceed = await OfflineGuard.check(
                        context,
                        featureName: 'Editing display name',
                      );
                      if (!canProceed) return;
                      if (context.mounted) {
                        _showEditNameDialog(context, displayName);
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                        width: 0.8,
                      ),
                    ),
                    child: const Icon(
                      Icons.edit_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Frosted Email Pill with 1-Tap Copy
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _copyEmail(context, email),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.alternate_email_rounded,
                      size: 13,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      email,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.copy_rounded,
                      size: 11.5,
                      color: Colors.white60,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom Stats Row inside Card
          Container(
            margin: const EdgeInsets.only(top: 20),
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.13),
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildHeroStatItem(
                    icon: Icons.roofing_rounded,
                    value: '$totalSpaces Spaces',
                    label: householdName,
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: _buildHeroStatItem(
                    icon: Icons.payments_rounded,
                    value: currencyCode,
                    label: 'Currency',
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: _buildHeroStatItem(
                    icon: Icons.cloud_done_rounded,
                    value: 'Sync',
                    label: 'Connected',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      if (!isGuest)
        Positioned(
          left: 4,
          top: 52,
          child: _buildProfileMascotButton(context),
        ),
    ],
  ),
);
  }

  Widget _buildProfileMascotButton(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        MascotSettingsBottomSheet.show(context);
      },
      child: Tooltip(
        message: 'Mascot Settings & Wardrobe',
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF10B981).withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            const SizedBox(
              width: 68,
              height: 77,
              child: NoteyMascot(
                size: 68,
                interactive: false,
                animate: false,
                showSpeechBubble: false,
              ),
            ),
            Positioned(
              right: -1,
              top: 2,
              child: Container(
                padding: const EdgeInsets.all(4.0),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF34D399), Color(0xFF059669)],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 5,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.settings_rounded,
                  size: 11,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroStatItem({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: const Color(0xFF34D399)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 11,
            fontWeight: FontWeight.w400,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0B131E) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Profile',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is Unauthenticated) {
            LoadingOverlay.hide();
            context.go('/dashboard');
          } else if (state is AuthError) {
            LoadingOverlay.hide();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
          }
        },
        child: BlocBuilder<AuthBloc, AuthState>(
          builder: (context, authState) {
            final isGuest = authState is Unauthenticated;
            AppUser? user;
            if (authState is Authenticated) {
              user = authState.user;
            } else if (authState is AuthLoading) {
              user = authState.user;
            }
            final displayName = isGuest ? 'Guest User' : (user?.displayName ?? 'User');
            final email = isGuest ? 'Not signed in' : (user?.email ?? '');
            final authHouseholdId = user?.activeHouseholdId;

            return BlocBuilder<HouseholdBloc, HouseholdState>(
              builder: (context, hhState) {
                int totalSpaces = 1;
                String householdName = 'Personal';
                if (hhState is HouseholdsLoaded) {
                  totalSpaces = hhState.households.length;
                  try {
                    final activeId = hhState.activeHouseholdId ?? authHouseholdId;
                    final activeHh = hhState.households.firstWhere(
                      (h) => h.id == activeId,
                    );
                    householdName = activeHh.name;
                  } catch (_) {}
                }

                return BlocBuilder<SettingsBloc, SettingsState>(
                  builder: (context, settingsState) {
                    final currencyCode = settingsState.currencyCode;

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                      children: [
                        // 1. Signature Hero Identity Card
                        _buildHeroProfileCard(
                          context: context,
                          isDark: isDark,
                          isGuest: isGuest,
                          displayName: displayName,
                          email: email,
                          photoUrl: user?.photoUrl,
                          totalSpaces: totalSpaces,
                          householdName: householdName,
                          currencyCode: currencyCode,
                        ),

                        // Guest Upgrade Card
                        if (isGuest) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFFD97706).withValues(alpha: 0.12),
                                  const Color(0xFFF59E0B).withValues(alpha: 0.06),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: const Color(0xFFD97706).withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: Color(0xFFF59E0B),
                                  size: 38,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Unlock All SettleSmart Features',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Sign up to track group expenses, sync bank statements, and collaborate in shared spaces.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark ? Colors.white70 : Colors.black54,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF10B981),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: () => context.pushNamed(RouteNames.register),
                                    child: const Text('Sign Up Free', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: () => context.pushNamed(RouteNames.login),
                                    child: const Text('Log In'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // 2. Spaces & Households Section
                        _buildSectionHeader(
                          context: context,
                          title: 'SPACES & HOUSEHOLDS',
                        ),
                        _buildGroupCard(
                          context: context,
                          children: [
                            _buildActionTile(
                              context: context,
                              leadingIcon: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF059669), Color(0xFF10B981)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.groups_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: 'Manage Active Space',
                              subtitle: isGuest ? 'Current: None' : 'Current: $householdName',
                              trailingWidget: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      isGuest ? 'None' : householdName,
                                      style: const TextStyle(
                                        color: Color(0xFF10B981),
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: isDark ? Colors.white38 : Colors.black26,
                                  ),
                                ],
                              ),
                              onTap: () {
                                GuestGuard.execute(context, () async {
                                  final canProceed = await OfflineGuard.check(
                                    context,
                                    featureName: 'Managing space',
                                  );
                                  if (!canProceed) return;
                                  if (context.mounted) {
                                    unawaited(context.push('/household/settings'));
                                  }
                                });
                              },
                            ),
                            Divider(
                              height: 1,
                              indent: 70,
                              endIndent: 16,
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                            ),
                            _buildActionTile(
                              context: context,
                              leadingIcon: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.add_home_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: 'Create New Space',
                              subtitle: 'Start a shared household or budget space',
                              onTap: () {
                                GuestGuard.execute(context, () async {
                                  final canProceed = await OfflineGuard.check(
                                    context,
                                    featureName: 'Creating a new space',
                                  );
                                  if (!canProceed) return;
                                  if (context.mounted) {
                                    await context.push('/household/create');
                                    if (context.mounted) {
                                      context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                                    }
                                  }
                                });
                              },
                            ),
                            Divider(
                              height: 1,
                              indent: 70,
                              endIndent: 16,
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                            ),
                            _buildActionTile(
                              context: context,
                              leadingIcon: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF7C3AED), Color(0xFF8B5CF6)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.vpn_key_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: 'Join Space with Code',
                              subtitle: 'Enter an invite code to join existing space',
                              onTap: () {
                                GuestGuard.execute(context, () async {
                                  final canProceed = await OfflineGuard.check(
                                    context,
                                    featureName: 'Joining a space',
                                  );
                                  if (!canProceed) return;
                                  if (context.mounted) {
                                    await context.push('/household/join');
                                    if (context.mounted) {
                                      context.read<HouseholdBloc>().add(LoadHouseholdsEvent());
                                    }
                                  }
                                });
                              },
                            ),
                          ],
                        ),

                        // 3. Financial Tools Section
                        _buildSectionHeader(
                          context: context,
                          title: 'FINANCIAL TOOLS',
                          trailingBadge: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '✦ AI POWERED',
                              style: TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                        _buildGroupCard(
                          context: context,
                          children: [
                            _buildActionTile(
                              context: context,
                              leadingIcon: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF14B8A6).withValues(alpha: 0.28),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.receipt_long_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                              ),
                              title: 'Import Bank Statement',
                              subtitle: 'Upload PDF or CSV to auto-extract expenses',
                              trailingWidget: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Auto Extract',
                                      style: TextStyle(
                                        color: Color(0xFF0F766E),
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: isDark ? Colors.white38 : Colors.black26,
                                  ),
                                ],
                              ),
                              onTap: () {
                                GuestGuard.execute(context, () async {
                                  final canProceed = await OfflineGuard.check(
                                    context,
                                    featureName: 'Importing bank statements',
                                  );
                                  if (!canProceed) return;
                                  if (context.mounted) {
                                    unawaited(context.push('/statement/import'));
                                  }
                                });
                              },
                            ),
                          ],
                        ),

                        // 4. Preferences & Configuration Section
                        _buildSectionHeader(
                          context: context,
                          title: 'PREFERENCES',
                        ),
                        _buildGroupCard(
                          context: context,
                          children: [
                            _buildActionTile(
                              context: context,
                              leadingIcon: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFD97706), Color(0xFFF59E0B)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.currency_exchange_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: 'Default Currency',
                              subtitle: 'Active display currency for transactions',
                              trailingWidget: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD97706).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      currencyCode,
                                      style: const TextStyle(
                                        color: Color(0xFFD97706),
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: isDark ? Colors.white38 : Colors.black26,
                                  ),
                                ],
                              ),
                              onTap: () async {
                                final result = await CurrencyPickerBottomSheet.show(
                                  context,
                                  currencyCode,
                                );
                                if (result != null && context.mounted) {
                                  unawaited(HapticFeedback.selectionClick());
                                  context.read<SettingsBloc>().add(UpdateCurrency(result));
                                }
                              },
                            ),
                            Divider(
                              height: 1,
                              indent: 70,
                              endIndent: 16,
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                            ),
                            _buildActionTile(
                              context: context,
                              leadingIcon: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF475569), Color(0xFF64748B)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.tune_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: 'App Settings & Security',
                              subtitle: 'Theme mode, notifications, security & data',
                              onTap: () {
                                context.push('/settings');
                              },
                            ),
                          ],
                        ),

                        // 5. Account Actions (Sign Out)
                        if (!isGuest) ...[
                          const SizedBox(height: 24),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.08 : 0.05),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.18 : 0.22),
                                width: 0.9,
                              ),
                            ),
                            child: _buildActionTile(
                              context: context,
                              isDestructive: true,
                              leadingIcon: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.logout_rounded,
                                  color: Color(0xFFEF4444),
                                  size: 19,
                                ),
                              ),
                              title: 'Sign Out of SettleSmart',
                              subtitle: 'Log out of this account on this device',
                              trailingWidget: const Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: Color(0xFFEF4444),
                              ),
                              onTap: () => _showSignOutDialog(context),
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _EditDisplayNameDialog extends StatefulWidget {
  final String currentName;
  final ValueChanged<String> onSave;

  const _EditDisplayNameDialog({
    required this.currentName,
    required this.onSave,
  });

  @override
  State<_EditDisplayNameDialog> createState() => _EditDisplayNameDialogState();
}

class _EditDisplayNameDialogState extends State<_EditDisplayNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      title: const Row(
        children: [
          Icon(Icons.badge_rounded, color: Color(0xFF10B981), size: 22),
          SizedBox(width: 10),
          Text(
            'Edit Display Name',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ],
      ),
      content: TextField(
        controller: _controller,
        maxLength: 25,
        decoration: InputDecoration(
          hintText: 'Enter new name (max 25 chars)',
          filled: true,
          fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        autofocus: true,
        textCapitalization: TextCapitalization.words,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: isDark ? Colors.white70 : const Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () {
            HapticFeedback.lightImpact();
            final newName = _controller.text.trim();
            if (newName.isNotEmpty && newName.length <= 25 && newName != widget.currentName) {
              widget.onSave(newName);
            }
            Navigator.pop(context);
          },
          child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}

