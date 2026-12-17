import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => _buildTheme(Brightness.light);

  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  // Premium Design Tokens
  static const double radiusSmall = 12.0;
  static const double radiusCard = 20.0;
  static const double radiusHero = 24.0;
  static const double radiusSheet = 28.0;
  static const double radiusButton = 14.0;

  static ThemeData _buildTheme(Brightness brightness) {
    var colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.seedColor,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    
    if (brightness == Brightness.light) {
      // Create high contrast for light mode: dark off-white background, pure white cards
      colorScheme = colorScheme.copyWith(
        surface: const Color(0xFFF3F5F1),
        surfaceContainerLow: Colors.white,
        surfaceContainer: Colors.white,
        surfaceContainerHigh: Colors.white,
      );
    } else {
      // Create luxury high-contrast Obsidian Slate for dark mode (eliminating muddy olive tones)
      colorScheme = colorScheme.copyWith(
        surface: const Color(0xFF0A0F12),
        onSurface: Colors.white,
        onSurfaceVariant: const Color(0xFF94A3B8),
        surfaceContainerLowest: const Color(0xFF070B0D),
        surfaceContainerLow: const Color(0xFF11171E),
        surfaceContainer: const Color(0xFF161F28),
        surfaceContainerHigh: const Color(0xFF1E293B),
        surfaceContainerHighest: const Color(0xFF273646),
        primary: const Color(0xFF10B981),
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFF064E3B),
        onPrimaryContainer: const Color(0xFFA7F3D0),
        secondary: const Color(0xFF34D399),
        secondaryContainer: const Color(0xFF0E382B),
        onSecondaryContainer: const Color(0xFF6EE7B7),
        tertiary: const Color(0xFFF59E0B),
        tertiaryContainer: const Color(0xFF451A03),
        onTertiaryContainer: const Color(0xFFFDE68A),
        outline: const Color(0xFF334155),
        outlineVariant: const Color(0x1FFFFFFF),
      );
    }

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: brightness == Brightness.dark
              ? const BorderSide(color: Color(0x14FFFFFF), width: 0.9)
              : BorderSide.none,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusButton),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusButton),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: colorScheme.outline.withValues(alpha: 0.5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF080C0E)
            : colorScheme.surfaceContainer,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 60,
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF0E141B)
            : Colors.white,
        indicatorColor: brightness == Brightness.dark
            ? const Color(0xFF10B981).withValues(alpha: 0.18)
            : const Color(0xFF1B4332).withValues(alpha: 0.10),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(
              color: brightness == Brightness.dark ? const Color(0xFF34D399) : const Color(0xFF1B4332),
            );
          }
          return const IconThemeData(
            color: Color(0xFF64748B),
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: brightness == Brightness.dark ? const Color(0xFF34D399) : const Color(0xFF1B4332),
            );
          }
          return const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Color(0xFF64748B),
          );
        }),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        space: 1,
        thickness: 0.5,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: brightness == Brightness.dark ? const Color(0xFF161F28) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusHero),
          side: brightness == Brightness.dark
              ? const BorderSide(color: Color(0x14FFFFFF), width: 0.9)
              : BorderSide.none,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: brightness == Brightness.dark ? const Color(0xFF11171E) : colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
        ),
        showDragHandle: true,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
