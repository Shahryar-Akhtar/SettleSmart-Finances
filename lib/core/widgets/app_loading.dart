import 'package:flutter/material.dart';
import 'package:homehq/core/widgets/settlesmart_mascot_loader.dart';

class CustomLoadingIndicator extends StatelessWidget {
  final double size;
  final SettleSmartLoaderStyle style;
  final bool isButton;

  const CustomLoadingIndicator({
    super.key,
    this.size = 140,
    this.style = SettleSmartLoaderStyle.hop,
    this.isButton = false,
  });

  const CustomLoadingIndicator.button({
    super.key,
    this.size = 38,
    this.style = SettleSmartLoaderStyle.hop,
  }) : isButton = true;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SettleSmartMascotLoader(
        size: size,
        style: style,
        isButton: isButton,
        background: isDark
            ? SettleSmartLoaderBackground.dark
            : (isButton ? SettleSmartLoaderBackground.appGreen : SettleSmartLoaderBackground.light),
      ),
    );
  }
}
