import 'package:flutter/material.dart';

abstract final class AppTypography {
  static TextTheme textTheme(Brightness b) =>
      Typography.material2021(platform: TargetPlatform.android).black.apply(
        bodyColor: b == Brightness.dark ? Colors.white : null,
        displayColor: b == Brightness.dark ? Colors.white : null,
      );
}
