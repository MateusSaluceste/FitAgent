import 'package:flutter/material.dart';

class AppColors {
  static const Color background = Color(0xFF06070A);
  static const Color backgroundSoft = Color(0xFF11131A);
  static const Color surface = Color(0xFF151821);
  static const Color surfaceHigh = Color(0xFF1C2030);
  static const Color border = Color(0xFF2B3040);
  static const Color textPrimary = Color(0xFFF4F7FB);
  static const Color textSecondary = Color(0xFF97A0B8);
  static const Color accent = Color(0xFF8B5CF6);
  static const Color accentAlt = Color(0xFF3CF2A4);
  static const Color danger = Color(0xFFFF6B81);
  static const Color warning = Color(0xFFF5C451);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [accent, accentAlt],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF171A24), Color(0xFF10131D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF8B5CF6), Color(0xFF20142B), Color(0xFF07150F)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
