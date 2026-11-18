import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Spacing scale (Apple iOS 16px horizontal margin standard).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

/// Corner radius scale (Apple iOS continuous corner curve standard).
abstract final class AppRadius {
  static const double xs = 7; // UISegmentedControl active pill
  static const double sm = 10; // Inner thumbnails & segmented track
  static const double md = 14; // Inset Grouped cards & primary buttons
  static const double lg = 18; // Modals & hero stages
  static const double pill = 999;

  /// iOS hairline separator thickness (0.5pt).
  static const double hairline = 0.5;
}

/// Finite animation durations (safe for `pumpAndSettle`).
abstract final class AppDurations {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 300);
}

abstract final class AppShadows {
  static List<BoxShadow> soft = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 10,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> segmentedKnob = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.12),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> bar = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.05),
      blurRadius: 12,
      offset: const Offset(0, -2),
    ),
  ];
}

abstract final class AppGradients {
  static const LinearGradient primary = LinearGradient(
    colors: [AppColors.primary, AppColors.accentViolet],
  );
}
