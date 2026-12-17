import 'package:flutter/material.dart';

class AppBarLogo extends StatelessWidget {
  const AppBarLogo({super.key, this.height = 32});
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      isDark ? 'assets/images/app_bar_mark_dark.png' : 'assets/images/app_bar_mark_light.png',
      height: height,
      fit: BoxFit.contain,
    );
  }
}
