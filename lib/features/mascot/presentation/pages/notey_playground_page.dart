import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/router/route_observer.dart';
import '../../domain/models/mascot_enums.dart';
import '../../domain/models/mascot_outfit.dart';
import '../../core/mascot_audio_haptic.dart';
import '../../core/mascot_settings_service.dart';
import '../../core/mascot_streak_service.dart';
import '../../core/mascot_game_service.dart';
import '../../core/mascot_shake_detector.dart';
import '../controllers/notey_animation_controller.dart';
import '../widgets/notey_mascot.dart';
import '../widgets/games/coin_catch_game.dart';
import '../widgets/games/pad_memory_game.dart';
import '../widgets/games/daily_streak_card.dart';
import '../../../friends/data/services/friend_mascot_stats_service.dart';

class NoteyPlaygroundPage extends StatefulWidget {
  const NoteyPlaygroundPage({super.key});

  @override
  State<NoteyPlaygroundPage> createState() => _NoteyPlaygroundPageState();
}

class _NoteyPlaygroundPageState extends State<NoteyPlaygroundPage>
    with TickerProviderStateMixin, WidgetsBindingObserver, RouteAware {
  late final NoteyAnimationController _mainController;

  int _selectedTabIndex = 0; // 0 = Wardrobe, 1 = Games
  int _wardrobeCategoryIndex = 0; // 0 = Hats, 1 = Face, 2 = Outfits
  late MascotOutfit _currentOutfit;

  // Floating readable lock toast in center of bottom half
  late final AnimationController _lockToastController;
  late final Animation<double> _lockToastFade;
  late final Animation<double> _lockToastScale;
  String? _lockToastItemName;
  int? _lockToastRequiredStreak;
  Timer? _lockToastTimer;
  Timer? _greetingTimer;
  ModalRoute<dynamic>? _subscribedRoute;
  bool _isTopRoute = true;
  bool _isAppResumed = true;
  bool _isSurfaceActive = false;

  void _syncPlaygroundActiveState() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final shouldBeActive = _isTopRoute && _isAppResumed && tickerEnabled;
    if (shouldBeActive == _isSurfaceActive) return;
    _isSurfaceActive = shouldBeActive;

    if (shouldBeActive) {
      MascotAudioHaptic.registerActiveSurface(this);
      _mainController.setActive(true);
      MascotShakeService.startListening(
        owner: this,
        onShake: () {
          if (mounted && _isSurfaceActive) {
            _mainController.playDizzy(fromShake: true);
          }
        },
      );
    } else {
      MascotAudioHaptic.unregisterActiveSurface(this);
      _greetingTimer?.cancel();
      _mainController.setActive(false);
      MascotShakeService.stopListening(owner: this);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _isAppResumed =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;

    _currentOutfit = MascotSettingsService.outfit;
    _mainController = NoteyAnimationController(vsync: this);
    _mainController.setOutfit(_currentOutfit);
    _syncMood();
    MascotGameService.initialize();
    MascotGameService.checkAndAwardStreakCoins(MascotStreakService.streak);

    _lockToastController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _lockToastFade = CurvedAnimation(
      parent: _lockToastController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _lockToastScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _lockToastController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _greetingTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted && _isSurfaceActive) {
        _mainController.say("Hi, I'm ${MascotSettingsService.name}! Check out my wardrobe.");
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        appRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      if (route != null) {
        appRouteObserver.subscribe(this, route);
        _isTopRoute = route.isCurrent;
      }
    }
    _syncPlaygroundActiveState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    _syncPlaygroundActiveState();
  }

  @override
  void didPush() {
    _isTopRoute = true;
    _syncPlaygroundActiveState();
  }

  @override
  void didPushNext() {
    _isTopRoute = false;
    _syncPlaygroundActiveState();
  }

  @override
  void didPopNext() {
    _isTopRoute = true;
    _syncPlaygroundActiveState();
  }

  @override
  void didPop() {
    _isTopRoute = false;
    _syncPlaygroundActiveState();
  }

  @override
  void dispose() {
    MascotAudioHaptic.unregisterActiveSurface(this);
    if (_subscribedRoute != null) {
      appRouteObserver.unsubscribe(this);
      _subscribedRoute = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    _greetingTimer?.cancel();
    _lockToastTimer?.cancel();
    _lockToastController.dispose();
    MascotShakeService.stopListening(owner: this);
    _mainController.dispose();
    super.dispose();
  }

  void _syncMood() {
    final hour = DateTime.now().hour;
    final isNight = hour >= 21 || hour < 5;

    final calculatedMood = isNight ? MascotMood.sleepy : MascotMood.happy;
    _mainController.setMood(calculatedMood);
    if (mounted) setState(() {});
  }

  String _getCaptionText() {
    final name = MascotSettingsService.name;
    final mood = _mainController.mood;

    if (mood == MascotMood.sleepy) {
      return '$name is relaxing for the night. Rest well!';
    } else {
      return '$name is cheerful and ready! Customize outfits below or play mini-games to earn coins.';
    }
  }

  void _unlockItem(String id, String reason) {
    MascotGameService.unlockItem(id);
    if (mounted) setState(() {});
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          '✨ Unlocked: ${id.toUpperCase()} ($reason)',
          style: const TextStyle(
            color: Color(0xFFF5EFE0),
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: const Color(0xFF0F3B33),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF06231F),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981),
          surface: Color(0xFF0B2E29),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B2E29),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: RichText(
            text: const TextSpan(
              text: 'Settle',
              style: TextStyle(
                fontFamily: 'Baloo 2',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFFF5EFE0),
              ),
              children: [
                TextSpan(
                  text: 'Smart',
                  style: TextStyle(color: Color(0xFF6EE7B7)),
                ),
              ],
            ),
          ),
          actions: [
            ValueListenableBuilder<int>(
              valueListenable: MascotGameService.coinsNotifier,
              builder: (context, coins, _) {
                return Center(
                  child: Container(
                    margin: const EdgeInsets.only(right: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFF34D399).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '🪙 ',
                          style: TextStyle(fontSize: 12),
                        ),
                        Text(
                          '$coins Coins',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFF6DFA4),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Hero Showcase Stage with Notey & Mood
                  _buildHeroStage(),
                  const SizedBox(height: 12),

                  // Wearing Summary & Clear All Row
                  _buildWearingSummaryRow(),
                  const SizedBox(height: 14),

                  // 2. Daily Streak Card (Placed directly between mascot and tabs)
                  DailyStreakCard(
                    noteyController: _mainController,
                    onUnlock: (id, why) => _unlockItem(id, why),
                  ),
                  const SizedBox(height: 16),

                  // 3. Navigation Tabs (Wardrobe & Games only)
                  _buildTwoTabsNav(),
                  const SizedBox(height: 16),

                  // 4. Tab Content
                  if (_selectedTabIndex == 0) _buildWardrobeTab(),
                  if (_selectedTabIndex == 1) _buildGamesTab(),
                  const SizedBox(height: 36),
                ],
              ),
            ),
            // Floating readable lock toast in the center of the bottom half of the screen
            _buildLockedToastOverlay(),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HERO SHOWCASE STAGE
  // =========================================================
  Widget _buildHeroStage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 280,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const RadialGradient(
              center: Alignment(0.0, -0.6),
              radius: 1.1,
              colors: [Color(0xFF065F46), Color(0xFF063A28), Color(0xFF031E15)],
            ),
            border: Border.all(
              color: const Color(0xFF10B981).withValues(alpha: 0.25),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Mood Badge Top-Left
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFF34D399).withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF34D399),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _mainController.mood.displayName.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Color(0xFF6EE7B7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Interactive Showcase Notey
              Center(
                child: NoteyMascot(
                  controller: _mainController,
                  size: 190,
                  outfit: _currentOutfit,
                  interactive: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Caption
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            _getCaptionText(),
            style: const TextStyle(
              color: Color(0xFFA9C0B8),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // 2-TAB SWITCH: WARDROBE & GAMES
  // =========================================================
  Widget _buildTwoTabsNav() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF0B2E29),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF10B981).withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          _buildTabButton(0, 'Wardrobe', Icons.checkroom_rounded),
          _buildTabButton(1, 'Games', Icons.sports_esports_rounded),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, String label, IconData icon) {
    final isSelected = _selectedTabIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selectedTabIndex = index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF047857) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF047857).withValues(alpha: 0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : const Color(0xFFA9C0B8),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: isSelected ? Colors.white : const Color(0xFFA9C0B8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // WEARING SUMMARY & CLEAR ALL
  // =========================================================
  String _getWearingSummary() {
    final names = <String>[];
    if (_currentOutfit.head != HeadAccessory.none) {
      names.add(_currentOutfit.head.label);
    }
    if (_currentOutfit.face != FaceAccessory.none) {
      names.add(_currentOutfit.face.label);
    }
    if (_currentOutfit.outfit != BodyOutfit.none) {
      names.add(_currentOutfit.outfit.label);
    }
    if (names.isEmpty) {
      return 'Notey is in his birthday suit. Pick something to wear!';
    }
    return 'Wearing: ${names.join(' · ')}';
  }

  void _clearAllWardrobe() {
    HapticFeedback.mediumImpact();
    setState(() {
      _currentOutfit = const MascotOutfit();
      _mainController.setOutfit(_currentOutfit);
      _mainController.playHop();
    });
    MascotSettingsService.setOutfit(_currentOutfit);
    unawaited(FriendMascotStatsService.broadcastMyStats());
  }

  Widget _buildWearingSummaryRow() {
    final hasAnyEquipped = _currentOutfit.head != HeadAccessory.none ||
        _currentOutfit.face != FaceAccessory.none ||
        _currentOutfit.outfit != BodyOutfit.none;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0B2E29),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF10B981).withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _getWearingSummary(),
                  style: const TextStyle(
                    color: Color(0xFFF5EFE0),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
              if (hasAnyEquipped) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _clearAllWardrobe,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F3B33),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFF34D399).withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Text(
                      'Clear all',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFF6DFA4),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          // Rarity Legend
          Row(
            children: [
              _buildLegendDot(const Color(0xFF7A8A84), 'Common'),
              const SizedBox(width: 14),
              _buildLegendDot(const Color(0xFF5AB0FF), 'Rare'),
              const SizedBox(width: 14),
              _buildLegendDot(
                const Color(0xFFCFA44E),
                'Legendary',
                isGoldGradient: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label, {bool isGoldGradient = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isGoldGradient ? null : color,
            gradient: isGoldGradient
                ? const LinearGradient(
                    colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E)],
                  )
                : null,
            boxShadow: isGoldGradient
                ? [
                    BoxShadow(
                      color: const Color(0xFFCFA44E).withValues(alpha: 0.8),
                      blurRadius: 6,
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFFA9C0B8),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // TAB 1: WARDROBE (HATS, FACE, OUTFITS)
  // =========================================================
  Widget _buildWardrobeTab() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0B2E29),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF10B981).withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 3 category tabs: Hats, Face, Outfits
          _buildWardrobeCategoryTabs(),
          const SizedBox(height: 14),

          // Items grid for active category
          if (_wardrobeCategoryIndex == 0) _buildHatsGrid(),
          if (_wardrobeCategoryIndex == 1) _buildFaceGrid(),
          if (_wardrobeCategoryIndex == 2) _buildOutfitsGrid(),
        ],
      ),
    );
  }

  Widget _buildWardrobeCategoryTabs() {
    return Row(
      children: [
        _buildCategoryPill(0, 'Hats', HeadAccessory.wardrobeHats.length),
        const SizedBox(width: 8),
        _buildCategoryPill(1, 'Face', FaceAccessory.wardrobeFace.length),
        const SizedBox(width: 8),
        _buildCategoryPill(2, 'Outfits', BodyOutfit.wardrobeOutfits.length),
      ],
    );
  }

  Widget _buildCategoryPill(int index, String label, int count) {
    final isSelected = _wardrobeCategoryIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _wardrobeCategoryIndex = index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: isSelected
                ? const LinearGradient(
                    colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E)],
                  )
                : null,
            color: isSelected ? null : const Color(0xFF07241F),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFCFA44E)
                  : const Color(0xFF10B981).withValues(alpha: 0.25),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isSelected ? const Color(0xFF0B2A24) : const Color(0xFFA9C0B8),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHatsGrid() {
    final streak = MascotStreakService.streak;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: HeadAccessory.wardrobeHats.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.74,
      ),
      itemBuilder: (context, index) {
        final head = HeadAccessory.wardrobeHats[index];
        final isEquipped = _currentOutfit.head.canonical == head.canonical;
        final isLocked = head.isLockedByDefault &&
            !MascotGameService.isItemUnlocked(head.id, currentStreak: streak);

        return _buildItemCard(
          title: head.label,
          rarity: head.rarity,
          isEquipped: isEquipped,
          isLocked: isLocked,
          requiredStreak: head.requiredStreak,
          previewOutfit: MascotOutfit(head: head),
          onTap: () {
            if (isLocked) {
              _showLockedSnackBar(head.label, head.requiredStreak);
              return;
            }
            HapticFeedback.lightImpact();
            final nextHead = isEquipped ? HeadAccessory.none : head;
            setState(() {
              _currentOutfit = _currentOutfit.copyWith(head: nextHead);
              _mainController.setOutfit(_currentOutfit);
              if (!isEquipped) {
                _mainController.playEquipBounce();
              } else {
                _mainController.playHop();
              }
            });
            MascotSettingsService.setOutfit(_currentOutfit);
            unawaited(FriendMascotStatsService.broadcastMyStats());
          },
        );
      },
    );
  }

  Widget _buildFaceGrid() {
    final streak = MascotStreakService.streak;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: FaceAccessory.wardrobeFace.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.74,
      ),
      itemBuilder: (context, index) {
        final face = FaceAccessory.wardrobeFace[index];
        final isEquipped = _currentOutfit.face.canonical == face.canonical;
        final isLocked = face.isLockedByDefault &&
            !MascotGameService.isItemUnlocked(face.id, currentStreak: streak);

        return _buildItemCard(
          title: face.label,
          rarity: face.rarity,
          isEquipped: isEquipped,
          isLocked: isLocked,
          requiredStreak: face.requiredStreak,
          previewOutfit: MascotOutfit(face: face),
          onTap: () {
            if (isLocked) {
              _showLockedSnackBar(face.label, face.requiredStreak);
              return;
            }
            HapticFeedback.lightImpact();
            final nextFace = isEquipped ? FaceAccessory.none : face;
            setState(() {
              _currentOutfit = _currentOutfit.copyWith(face: nextFace);
              _mainController.setOutfit(_currentOutfit);
              if (!isEquipped) {
                _mainController.playEquipBounce();
              } else {
                _mainController.playHop();
              }
            });
            MascotSettingsService.setOutfit(_currentOutfit);
            unawaited(FriendMascotStatsService.broadcastMyStats());
          },
        );
      },
    );
  }

  Widget _buildOutfitsGrid() {
    final streak = MascotStreakService.streak;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: BodyOutfit.wardrobeOutfits.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.74,
      ),
      itemBuilder: (context, index) {
        final bodyOutfit = BodyOutfit.wardrobeOutfits[index];
        final isEquipped = _currentOutfit.outfit == bodyOutfit;
        final isLocked = bodyOutfit.isLockedByDefault &&
            !MascotGameService.isItemUnlocked(bodyOutfit.id, currentStreak: streak);

        return _buildItemCard(
          title: bodyOutfit.label,
          rarity: bodyOutfit.rarity,
          isEquipped: isEquipped,
          isLocked: isLocked,
          requiredStreak: bodyOutfit.requiredStreak,
          previewOutfit: MascotOutfit(outfit: bodyOutfit),
          onTap: () {
            if (isLocked) {
              _showLockedSnackBar(bodyOutfit.label, bodyOutfit.requiredStreak);
              return;
            }
            HapticFeedback.lightImpact();
            final nextOutfit = isEquipped ? BodyOutfit.none : bodyOutfit;
            setState(() {
              _currentOutfit = _currentOutfit.copyWith(outfit: nextOutfit);
              _mainController.setOutfit(_currentOutfit);
              if (!isEquipped) {
                _mainController.playEquipBounce();
              } else {
                _mainController.playHop();
              }
            });
            MascotSettingsService.setOutfit(_currentOutfit);
            unawaited(FriendMascotStatsService.broadcastMyStats());
          },
        );
      },
    );
  }

  void _showLockedMessage(String itemName, int requiredStreak) {
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _lockToastTimer?.cancel();
    setState(() {
      _lockToastItemName = itemName;
      _lockToastRequiredStreak = requiredStreak;
    });
    _lockToastController.forward(from: 0.0);
    _lockToastTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) {
        _lockToastController.reverse().then((_) {
          if (mounted && _lockToastController.isDismissed) {
            setState(() {
              _lockToastItemName = null;
              _lockToastRequiredStreak = null;
            });
          }
        });
      }
    });
  }

  void _showLockedSnackBar(String itemName, int requiredStreak) =>
      _showLockedMessage(itemName, requiredStreak);

  Widget _buildLockedToastOverlay() {
    if (_lockToastItemName == null || _lockToastRequiredStreak == null) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: const Alignment(0, 0.52),
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _lockToastFade,
          child: ScaleTransition(
            scale: _lockToastScale,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF072620),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: const Color(0xFFF6DFA4),
                  width: 1.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.65),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                    spreadRadius: 2,
                  ),
                  BoxShadow(
                    color: const Color(0xFF34D399).withValues(alpha: 0.25),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6DFA4).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      color: Color(0xFFF6DFA4),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        text: 'Reach a ',
                        style: const TextStyle(
                          fontFamily: 'Baloo 2',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFF5EFE0),
                        ),
                        children: [
                          TextSpan(
                            text: '$_lockToastRequiredStreak-day streak',
                            style: const TextStyle(
                              color: Color(0xFFF6DFA4),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const TextSpan(text: ' to unlock '),
                          TextSpan(
                            text: '$_lockToastItemName!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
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
        ),
      ),
    );
  }

  Widget _buildItemCard({
    required String title,
    required ItemRarity rarity,
    required bool isEquipped,
    required bool isLocked,
    required int requiredStreak,
    required MascotOutfit previewOutfit,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: isEquipped ? const Color(0xFF0F4D3E) : const Color(0xFF082721),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isEquipped
                ? const Color(0xFFCFA44E)
                : Colors.white.withValues(alpha: 0.08),
            width: isEquipped ? 2.0 : 1.0,
          ),
          boxShadow: isEquipped
              ? [
                  BoxShadow(
                    color: const Color(0xFFCFA44E).withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        padding: const EdgeInsets.all(6),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Preview container
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF0B3A31), Color(0xFF04241F)],
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Center(
                      child: NoteyMascot(
                        size: 78,
                        outfit: previewOutfit,
                        interactive: false,
                        animate: false,
                        showSpeechBubble: false,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                // Title
                Text(
                  title,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isEquipped
                        ? const Color(0xFFF6DFA4)
                        : isLocked
                            ? const Color(0xFFA9C0B8).withValues(alpha: 0.45)
                            : Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
              ],
            ),

            // Rarity indicator dot (top-right of card)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: rarity == ItemRarity.legendary ? null : rarity.color,
                  gradient: rarity == ItemRarity.legendary
                      ? const LinearGradient(
                          colors: [Color(0xFFF6DFA4), Color(0xFFCFA44E)],
                        )
                      : null,
                  boxShadow: rarity == ItemRarity.legendary
                      ? [
                          BoxShadow(
                            color: const Color(0xFFCFA44E).withValues(alpha: 0.9),
                            blurRadius: 6,
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 2,
                          ),
                        ],
                ),
              ),
            ),

            // Lock Overlay if locked
            if (isLocked)
              Positioned(
                bottom: 22,
                left: 4,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: const Color(0xFFF2B45A).withValues(alpha: 0.4),
                      width: 0.8,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '🔒 ',
                          style: TextStyle(fontSize: 9),
                        ),
                        Text(
                          '${requiredStreak}d streak',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFF6DFA4),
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
    );
  }

  // =========================================================
  // TAB 2: GAMES (CLEAN MINI-GAMES ONLY)
  // =========================================================
  Widget _buildGamesTab() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Short mini-games to relax and earn coins for mascot customization. No timers pushing you back, no loot boxes.',
          style: TextStyle(color: Color(0xFFA9C0B8), fontSize: 13),
        ),
        SizedBox(height: 14),
        CoinCatchGame(),
        SizedBox(height: 14),
        PadMemoryGame(),
      ],
    );
  }
}
