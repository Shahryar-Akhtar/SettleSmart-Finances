import 'dart:async';
import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:flutter/material.dart';
import 'package:homehq/core/di/injection.dart';
import 'package:homehq/core/events/app_events.dart';
import 'package:homehq/core/router/route_observer.dart';
import 'package:homehq/core/services/chat_service.dart';
import 'package:homehq/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:homehq/features/onboarding_tour/presentation/onboarding_tour_overlay.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';
import 'package:homehq/features/onboarding_tour/domain/tour_registry.dart';
import 'package:homehq/features/mascot/presentation/widgets/dashboard_button_hug_overlay.dart';
import 'package:homehq/features/household/presentation/bloc/household_bloc.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
  });

  final dynamic navigationShell; // StatefulNavigationShell

  /// Active bottom-navigation branch index (0 = Dashboard, 1 = Expenses,
  /// 2 = Chores, 3 = Friends).
  static final ValueNotifier<int> activeTabNotifier = ValueNotifier<int>(0);

  /// True when the shell route itself is the top-most visible route and the
  /// app is resumed in the foreground.
  static final ValueNotifier<bool> isShellForegroundNotifier =
      ValueNotifier<bool>(true);

  static int _mountedShellCount = 0;

  /// Returns true if tab [index] is currently visible (or when no [MainShell]
  /// is mounted, e.g., inside standalone widget tests).
  static bool isTabActive(int index) {
    if (_mountedShellCount == 0) return true;
    return activeTabNotifier.value == index && isShellForegroundNotifier.value;
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with WidgetsBindingObserver, RouteAware {
  bool _hasAutoLaunched = false;
  Timer? _autoTourTimer;
  ModalRoute<dynamic>? _subscribedRoute;
  bool _isTopRoute = true;
  bool _isAppResumed = true;

  void _syncShellForeground() {
    MainShell.isShellForegroundNotifier.value = _isTopRoute && _isAppResumed;
  }

  @override
  void initState() {
    super.initState();
    MainShell._mountedShellCount++;
    MainShell.activeTabNotifier.value = widget.navigationShell.currentIndex as int;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _isAppResumed =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _syncShellForeground();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        final authState = context.read<AuthBloc>().state;
        if (authState is Authenticated) {
          sl<ChatService>().initPresence(authState.user.uid);
        } else {
          sl<ChatService>().initPresence();
        }
      } catch (_) {}
      _checkAutoTourLaunch();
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
        _syncShellForeground();
      }
    }
  }

  @override
  void didPush() {
    _isTopRoute = true;
    _syncShellForeground();
  }

  @override
  void didPushNext() {
    _isTopRoute = false;
    _syncShellForeground();
  }

  @override
  void didPopNext() {
    _isTopRoute = true;
    _syncShellForeground();
  }

  @override
  void didPop() {
    _isTopRoute = false;
    _syncShellForeground();
  }

  @override
  void dispose() {
    MainShell._mountedShellCount =
        (MainShell._mountedShellCount - 1).clamp(0, 999);
    if (MainShell._mountedShellCount == 0) {
      MainShell.isShellForegroundNotifier.value = true;
    }
    if (_subscribedRoute != null) {
      appRouteObserver.unsubscribe(this);
      _subscribedRoute = null;
    }
    _autoTourTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentIdx = widget.navigationShell.currentIndex as int;
    if (currentIdx != oldWidget.navigationShell.currentIndex) {
      MainShell.activeTabNotifier.value = currentIdx;
      AppEventBus.emit(MainTabChangedEvent(index: currentIdx));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    _syncShellForeground();
    if (state == AppLifecycleState.resumed) {
      try {
        final authState = context.read<AuthBloc>().state;
        if (authState is Authenticated) {
          sl<ChatService>().initPresence(authState.user.uid);
        } else {
          sl<ChatService>().initPresence();
        }
      } catch (_) {}
      try {
        final hBloc = context.read<HouseholdBloc>();
        if (hBloc.state is HouseholdsLoaded) {
          final activeId = (hBloc.state as HouseholdsLoaded).activeHouseholdId;
          if (activeId != null && activeId.isNotEmpty) {
            hBloc.add(LoadMembersEvent(activeId));
          }
        }
      } catch (_) {}
    }
  }

  void _checkAutoTourLaunch() {
    if (_hasAutoLaunched || TourService.isCompleted) return;
    try {
      final authState = context.read<AuthBloc>().state;
      final isGuest = authState is! Authenticated;
      final box = Hive.box<dynamic>('settings_box');
      final hasSelected = box.get('has_selected_currency', defaultValue: false) as bool;

      // Only auto-launch for newly entered Guest users who completed currency selection
      if (isGuest && hasSelected && !TourService.isCompleted) {
        _hasAutoLaunched = true;
        _autoTourTimer?.cancel();
        _autoTourTimer = Timer(const Duration(milliseconds: 700), () {
          if (mounted && !TourService.isCompleted) {
            final currentAuth = context.read<AuthBloc>().state;
            if (currentAuth is! Authenticated) {
              TourService.startTour();
            }
          }
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is Authenticated) {
          try {
            sl<ChatService>().initPresence(state.user.uid);
          } catch (_) {}
        }
      },
      child: ValueListenableBuilder<Box<dynamic>>(
        valueListenable: Hive.box<dynamic>('settings_box').listenable(keys: ['has_selected_currency']),
        builder: (context, Box<dynamic> box, _) {
          final hasSelected = box.get('has_selected_currency', defaultValue: false) as bool;
          if (hasSelected && !_hasAutoLaunched) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _checkAutoTourLaunch());
          }

        return ValueListenableBuilder<bool>(
          valueListenable: TourService.tourTriggerNotifier,
          builder: (context, bool showTour, _) {
            final isDark = Theme.of(context).brightness == Brightness.dark;

            return Stack(
              children: [
                Scaffold(
                  extendBody: true,
                  body: widget.navigationShell as Widget,
                  bottomNavigationBar: !hasSelected
                      ? null
                      : Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            // 1. Progressive ambient blur on sides and below, starting with minimal pixels at the top edge of the bar
                            Positioned.fill(
                              child: ClipRect(
                                child: ShaderMask(
                                  shaderCallback: (Rect bounds) {
                                    return const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent, // 0 blur at the top
                                        Color(0x28FFFFFF), // lowest possible blur at top of sides
                                        Color(0x70FFFFFF), // progressive increase downwards
                                        Color(0xB5FFFFFF),
                                        Colors.white,       // full blur at the bottom
                                      ],
                                      stops: [0.0, 0.22, 0.55, 0.82, 1.0],
                                    ).createShader(bounds);
                                  },
                                  blendMode: BlendMode.dstIn,
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            (isDark ? const Color(0xFF070B0D) : Colors.white)
                                                .withValues(alpha: 0.0),
                                            (isDark ? const Color(0xFF070B0D) : Colors.white)
                                                .withValues(alpha: isDark ? 0.05 : 0.03),
                                            (isDark ? const Color(0xFF070B0D) : Colors.white)
                                                .withValues(alpha: isDark ? 0.18 : 0.14),
                                          ],
                                          stops: const [0.0, 0.45, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // 2. Crisp, fully opaque floating LuxuryBottomNavBar pill
                            SafeArea(
                              top: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                                child: MediaQuery(
                                  data: MediaQuery.of(context).copyWith(
                                    textScaler: MediaQuery.of(context).textScaler.clamp(
                                      minScaleFactor: 0.85,
                                      maxScaleFactor: 1.05,
                                    ),
                                  ),
                                  child: LuxuryBottomNavBar(
                                    selectedIndex: widget.navigationShell.currentIndex as int,
                                    onDestinationSelected: (index) {
                                      widget.navigationShell.goBranch(
                                        index,
                                        initialLocation: index == widget.navigationShell.currentIndex,
                                      );
                                      AppEventBus.emit(MainTabChangedEvent(index: index));
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),

                // Multi-tab interactive onboarding tour overlay
                if (showTour)
                  OnboardingTourOverlay(
                    onCompleted: () {
                      TourService.markComplete();
                    },
                    onSwitchTab: (int tabIndex) {
                      widget.navigationShell.goBranch(
                        tabIndex,
                        initialLocation: true,
                      );
                      AppEventBus.emit(MainTabChangedEvent(index: tabIndex));
                    },
                  ),
              ],
            );
          },
        );
      },
    ),
  );
  }
}

class LuxuryBottomNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const LuxuryBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    const destinations = [
      _NavDestinationData(
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.grid_view_rounded,
        label: 'Dashboard',
      ),
      _NavDestinationData(
        icon: Icons.account_balance_wallet_outlined,
        selectedIcon: Icons.account_balance_wallet_rounded,
        label: 'Expenses',
      ),
      _NavDestinationData(
        icon: Icons.checklist_outlined,
        selectedIcon: Icons.checklist_rounded,
        label: 'Chores',
      ),
      _NavDestinationData(
        icon: Icons.people_outline_rounded,
        selectedIcon: Icons.people_rounded,
        label: 'Friends',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(38),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
            blurRadius: 28,
            spreadRadius: 1,
            offset: const Offset(0, 8),
          ),
          if (isDark)
            BoxShadow(
              color: const Color(0xFF047857).withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(42),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            constraints: const BoxConstraints(maxHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF131C24).withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(42),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.15)
                    : Colors.black.withValues(alpha: 0.08),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: List.generate(destinations.length, (index) {
                final dest = destinations[index];
                final isSelected = selectedIndex == index;

                return _buildTabItem(
                  context,
                  dest: dest,
                  isSelected: isSelected,
                  isDark: isDark,
                  onTap: () {
                    HapticFeedback.selectionClick().catchError((_) {});
                    onDestinationSelected(index);
                  },
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem(
    BuildContext context, {
    required _NavDestinationData dest,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final inactiveIconColor = isDark ? Colors.white70 : const Color(0xFF556575);
    final isDashboard = dest.label == 'Dashboard';

    final tabWidget = InkWell(
      key: isDashboard ? TourRegistry.dashboardTabKey : null,
      onTap: onTap,
      borderRadius: BorderRadius.circular(32),
      splashColor: const Color(0xFFE5B869).withValues(alpha: 0.15),
      highlightColor: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: isSelected
            ? const EdgeInsets.symmetric(horizontal: 18, vertical: 15)
            : const EdgeInsets.symmetric(horizontal: 13, vertical: 15),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [
                    Color(0xFFE5B869),
                    Color(0xFFD4A353),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          borderRadius: BorderRadius.circular(32),
          border: isSelected
              ? Border.all(
                  color: Colors.white.withValues(alpha: 0.40),
                  width: 1.0,
                )
              : null,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFFD4A353).withValues(alpha: isDark ? 0.40 : 0.28),
                    blurRadius: 14,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: isSelected
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      dest.selectedIcon,
                      size: 24,
                      color: const Color(0xFF18181B),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      dest.label,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF18181B),
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              )
            : Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    dest.icon,
                    size: 25,
                    color: inactiveIconColor,
                  ),
                  Positioned.fill(
                    child: Center(
                      child: Text(
                        dest.label,
                        style: const TextStyle(
                          fontSize: 1,
                          color: Colors.transparent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    if (isDashboard) {
      return DashboardButtonHugWrapper(
        isSelected: isSelected,
        child: tabWidget,
      );
    }

    return tabWidget;
  }
}

class _NavDestinationData {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _NavDestinationData({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

