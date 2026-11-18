import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// 3-step Apple iOS HIG progress indicator: Chọn ảnh → Xem trước → Kết quả AI.
class AppStepHeader extends StatelessWidget {
  const AppStepHeader({required this.currentStep, super.key})
    : assert(currentStep >= 1 && currentStep <= 3);

  final int currentStep;

  static const List<String> _labels = ['Chọn ảnh', 'Xem trước', 'Kết quả AI'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = scheme.brightness == Brightness.light;

    return Container(
      key: const Key('app_step_header'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isLight ? AppColors.borderLight : AppColors.borderDark,
          width: AppRadius.hairline,
        ),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          for (var i = 0; i < _labels.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 1.5,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    color: i < currentStep
                        ? AppColors.success
                        : scheme.outlineVariant,
                  ),
                ),
              ),
            _StepDot(
              index: i + 1,
              label: _labels[i],
              isActive: i + 1 == currentStep,
              isDone: i + 1 < currentStep,
            ),
          ],
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.index,
    required this.label,
    required this.isActive,
    required this.isDone,
  });

  final int index;
  final String label;
  final bool isActive;
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color circleColor;
    final Color fgColor;

    if (isDone) {
      circleColor = AppColors.success;
      fgColor = Colors.white;
    } else if (isActive) {
      circleColor = AppColors.primary;
      fgColor = Colors.white;
    } else {
      circleColor = scheme.surfaceContainerHighest;
      fgColor = scheme.onSurfaceVariant;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: AppDurations.normal,
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: circleColor,
          ),
          child: isDone
              ? Icon(Icons.check_rounded, size: 14, color: fgColor)
              : Text(
                  '$index',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: fgColor,
                  ),
                ),
        ),
        if (isActive) ...[
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
              color: AppColors.primary,
            ),
          ),
        ],
      ],
    );
  }
}
