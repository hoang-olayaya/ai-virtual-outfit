import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

enum AppBannerType { error, warning, info }

/// Standardized Apple iOS tinted dismissible banner. Callers pass their own keys
/// so existing test contracts remain intact.
class AppStatusBanner extends StatelessWidget {
  const AppStatusBanner({
    required this.message,
    required this.onDismiss,
    this.type = AppBannerType.error,
    this.textKey,
    this.dismissButtonKey,
    super.key,
  });

  final String message;
  final VoidCallback onDismiss;
  final AppBannerType type;
  final Key? textKey;
  final Key? dismissButtonKey;

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final Color bg;
    final Color fg;
    final Color border;
    final IconData icon;
    switch (type) {
      case AppBannerType.error:
        bg = AppColors.danger.withValues(alpha: isLight ? 0.10 : 0.22);
        fg = AppColors.danger;
        border = AppColors.danger.withValues(alpha: 0.30);
        icon = Icons.error_outline_rounded;
      case AppBannerType.warning:
        bg = AppColors.warning.withValues(alpha: isLight ? 0.12 : 0.24);
        fg = isLight ? const Color(0xFFB25000) : AppColors.warning;
        border = AppColors.warning.withValues(alpha: 0.35);
        icon = Icons.wifi_off_rounded;
      case AppBannerType.info:
        bg = AppColors.primary.withValues(alpha: isLight ? 0.10 : 0.22);
        fg = AppColors.primary;
        border = AppColors.primary.withValues(alpha: 0.30);
        icon = Icons.info_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: AppRadius.hairline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              key: textKey,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.1,
              ),
            ),
          ),
          IconButton(
            key: dismissButtonKey,
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(Icons.close_rounded, size: 18, color: fg),
          ),
        ],
      ),
    );
  }
}
