import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';

/// Apple iOS 17/18 HIG-inspired Material 3 themes (light and dark).
abstract final class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    );
    final scheme = baseScheme.copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accentViolet,
      error: AppColors.danger,
      onError: Colors.white,
      surface: isLight ? AppColors.surfaceLight : AppColors.surfaceDark,
      onSurface: isLight ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      onSurfaceVariant: isLight
          ? const Color(0x993C3C43)
          : const Color(0x99EBEBF5),
      outlineVariant: isLight ? AppColors.borderLight : AppColors.borderDark,
      surfaceContainerHighest: isLight
          ? const Color(0xFFEFF0F5)
          : const Color(0xFF2C2C2E),
      primaryContainer: isLight
          ? const Color(0x1A007AFF)
          : const Color(0x33007AFF),
      onPrimaryContainer: AppColors.primary,
      errorContainer: isLight
          ? const Color(0x1AFF3B30)
          : const Color(0x33FF3B30),
      onErrorContainer: AppColors.danger,
      tertiaryContainer: isLight
          ? const Color(0x1FFF9500)
          : const Color(0x33FF9500),
      onTertiaryContainer: isLight
          ? const Color(0xFFB25000)
          : AppColors.warning,
    );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isLight ? AppColors.canvasLight : AppColors.canvasDark,
      dividerColor: isLight ? AppColors.borderLight : AppColors.borderDark,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: isLight
            ? AppColors.canvasLight.withValues(alpha: 0.94)
            : AppColors.canvasDark.withValues(alpha: 0.94),
        foregroundColor: scheme.onSurface,
        iconTheme: const IconThemeData(color: AppColors.primary, size: 22),
        actionsIconTheme: const IconThemeData(
          color: AppColors.primary,
          size: 22,
        ),
        shape: Border(
          bottom: BorderSide(
            color: isLight ? AppColors.borderLight : AppColors.borderDark,
            width: AppRadius.hairline,
          ),
        ),
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: shape,
        color: isLight ? AppColors.surfaceLight : AppColors.surfaceDark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          side: BorderSide(
            color: isLight ? AppColors.borderLight : AppColors.borderDark,
            width: 1,
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isLight ? AppColors.surfaceLight : AppColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }
}
