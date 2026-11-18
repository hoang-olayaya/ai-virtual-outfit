import 'package:flutter/material.dart';

/// Apple iOS 17/18 Human Interface Guidelines (HIG) color tokens.
abstract final class AppColors {
  // Apple iOS System Accents
  static const Color primary = Color(0xFF007AFF); // iOS systemBlue
  static const Color primaryLight = Color(0xFF5AC8FA); // iOS systemCyan / Teal
  static const Color accentViolet = Color(0xFF5856D6); // iOS systemIndigo
  static const Color accentRose = Color(0xFFFF2D55); // iOS systemPink

  // Apple iOS Light Neutrals (Inset Grouped)
  static const Color canvasLight = Color(0xFFF2F2F7); // systemGroupedBackground
  static const Color surfaceLight = Color(0xFFFFFFFF); // secondarySystemGroupedBackground
  static const Color borderLight = Color(0x2E3C3C43); // iOS separator (~18% alpha)
  static const Color fillTertiaryLight = Color(0x1F767680); // tertiarySystemFill

  // Apple iOS Dark Neutrals
  static const Color canvasDark = Color(0xFF000000); // systemGroupedBackground dark
  static const Color surfaceDark = Color(0xFF1C1C1E); // secondarySystemGroupedBackground dark
  static const Color borderDark = Color(0x5C545458); // iOS separator dark
  static const Color fillTertiaryDark = Color(0x3D767680);

  // Apple iOS Semantic Colors
  static const Color success = Color(0xFF34C759); // iOS systemGreen
  static const Color warning = Color(0xFFFF9500); // iOS systemOrange
  static const Color danger = Color(0xFFFF3B30); // iOS systemRed
}
