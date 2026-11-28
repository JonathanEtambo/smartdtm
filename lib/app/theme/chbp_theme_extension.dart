import 'package:flutter/material.dart';
import 'app_colors.dart';

class ChbpTheme extends ThemeExtension<ChbpTheme> {
  const ChbpTheme({required this.gold, required this.cyan, required this.live});
  final Color gold, cyan, live;
  static const standard = ChbpTheme(
    gold: AppColors.premiumGold,
    cyan: AppColors.electricCyan,
    live: AppColors.liveRed,
  );
  @override
  ChbpTheme copyWith({Color? gold, Color? cyan, Color? live}) => ChbpTheme(
    gold: gold ?? this.gold,
    cyan: cyan ?? this.cyan,
    live: live ?? this.live,
  );
  @override
  ChbpTheme lerp(covariant ChbpTheme? other, double t) => other == null
      ? this
      : ChbpTheme(
          gold: Color.lerp(gold, other.gold, t)!,
          cyan: Color.lerp(cyan, other.cyan, t)!,
          live: Color.lerp(live, other.live, t)!,
        );
}
