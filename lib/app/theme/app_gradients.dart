import 'package:flutter/material.dart';

abstract final class AppGradients {
  static const chbpPremium = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF091A2A), Color(0xFF13283B), Color(0xFF1B3447)],
    stops: [0, 0.5, 1],
  );
  static const videoOverlay = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x22000000), Color(0xE6000000)],
  );
}
