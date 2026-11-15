import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/try_on_result_controller.dart';

/// Reusable widget that renders the generated AI try-on result image and
/// interactive Before/After comparison panels (FR-08, FR-09, UI-04 upgrade).
///
/// Used in `ResultScreen` (Phase F04 / UI-04) and reusable in `HistoryDetailScreen` (Phase F05 / UI-05).
/// Supports:
/// - `ResultComparisonMode.resultOnly`: Full-frame AI result with 4x pinch-to-zoom & hint badge.
/// - `ResultComparisonMode.beforeAfter`: Dual sub-mode toggle between default Side-by-Side
///   ("Cạnh nhau") and interactive Split-Screen Before/After Slider ("Trượt so sánh").
/// - `ResultComparisonMode.allThree`: 3-panel Studio collage (Person + Garment -> AI Result).
class TryOnComparisonView extends StatefulWidget {
  const TryOnComparisonView({
    required this.comparisonMode,
    required this.onModeChanged,
    this.resultImageBytes,
    this.personImageBytes,
    this.garmentImageBytes,
    super.key,
  });

  final ResultComparisonMode comparisonMode;
  final ValueChanged<ResultComparisonMode> onModeChanged;
  final Uint8List? resultImageBytes;
  final Uint8List? personImageBytes;
  final Uint8List? garmentImageBytes;

  @override
  State<TryOnComparisonView> createState() => _TryOnComparisonViewState();
}

class _TryOnComparisonViewState extends State<TryOnComparisonView> {
  bool _isSplitSliderMode = false;
  double _splitFraction = 0.5;

  void _updateSplitFraction(double localDx, double maxWidth) {
    if (maxWidth <= 0) {
      return;
    }
    final next = (localDx / maxWidth).clamp(0.05, 0.95);
    if ((next - _splitFraction).abs() > 0.001) {
      setState(() {
        _splitFraction = next;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ComparisonModeSelector(
          currentMode: widget.comparisonMode,
          onModeChanged: widget.onModeChanged,
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: _buildModeContent(context),
        ),
      ],
    );
  }

  Widget _buildModeContent(BuildContext context) {
    switch (widget.comparisonMode) {
      case ResultComparisonMode.resultOnly:
        return _SingleResultPanel(
          resultBytes: widget.resultImageBytes,
        );
      case ResultComparisonMode.beforeAfter:
        return Column(
          key: const Key('comparison_before_after_view'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BeforeAfterSubModeToggle(
              isSplitSliderMode: _isSplitSliderMode,
              onSelectSideBySide: () {
                if (_isSplitSliderMode) {
                  setState(() {
                    _isSplitSliderMode = false;
                  });
                }
              },
              onSelectSplitSlider: () {
                if (!_isSplitSliderMode) {
                  setState(() {
                    _isSplitSliderMode = true;
                  });
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: _isSplitSliderMode
                  ? _InteractiveSplitComparisonStage(
                      personBytes: widget.personImageBytes,
                      resultBytes: widget.resultImageBytes,
                      splitFraction: _splitFraction,
                      onUpdateFraction: _updateSplitFraction,
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _ImageComparisonCard(
                            cardKey: const Key('result_before_person_card'),
                            imageKey: const Key('result_before_person_image'),
                            badgeLabel: 'TRƯỚC (Ảnh gốc)',
                            icon: Icons.person_outline_rounded,
                            bytes: widget.personImageBytes,
                            emptyMessage: 'Chưa có ảnh gốc để đối chiếu',
                            isHighlighted: false,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _ImageComparisonCard(
                            cardKey: const Key('result_after_card'),
                            imageKey: const Key('result_after_image'),
                            badgeLabel: 'SAU (Kết quả AI)',
                            icon: Icons.auto_awesome_rounded,
                            bytes: widget.resultImageBytes,
                            emptyMessage: 'Chưa có ảnh kết quả',
                            isHighlighted: true,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      case ResultComparisonMode.allThree:
        return Row(
          key: const Key('comparison_all_three_view'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _ImageComparisonCard(
                      cardKey: const Key('result_before_person_card'),
                      imageKey: const Key('result_before_person_image'),
                      badgeLabel: '1. Ảnh của bạn',
                      icon: Icons.person_outline_rounded,
                      bytes: widget.personImageBytes,
                      emptyMessage: 'Không có ảnh người',
                      isHighlighted: false,
                      compact: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Expanded(
                    child: _ImageComparisonCard(
                      cardKey: const Key('result_input_garment_card'),
                      imageKey: const Key('result_input_garment_image'),
                      badgeLabel: '2. Trang phục',
                      icon: Icons.checkroom_rounded,
                      bytes: widget.garmentImageBytes,
                      emptyMessage: 'Không có ảnh đồ',
                      isHighlighted: false,
                      compact: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 6,
              child: _ImageComparisonCard(
                cardKey: const Key('result_after_card'),
                imageKey: const Key('result_after_image'),
                badgeLabel: '3. Kết quả Thử đồ AI',
                icon: Icons.auto_awesome_rounded,
                bytes: widget.resultImageBytes,
                emptyMessage: 'Chưa có ảnh kết quả',
                isHighlighted: true,
              ),
            ),
          ],
        );
    }
  }
}

class _ComparisonModeSelector extends StatelessWidget {
  const _ComparisonModeSelector({
    required this.currentMode,
    required this.onModeChanged,
  });

  final ResultComparisonMode currentMode;
  final ValueChanged<ResultComparisonMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      key: const Key('comparison_mode_selector'),
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTabButton(
              buttonKey: const Key('compare_mode_result_only_button'),
              icon: Icons.photo_outlined,
              label: 'Kết quả AI',
              isSelected: currentMode == ResultComparisonMode.resultOnly,
              onTap: () => onModeChanged(ResultComparisonMode.resultOnly),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _ModeTabButton(
              buttonKey: const Key('compare_mode_before_after_button'),
              icon: Icons.compare_rounded,
              label: 'Trước / Sau',
              isSelected: currentMode == ResultComparisonMode.beforeAfter,
              onTap: () => onModeChanged(ResultComparisonMode.beforeAfter),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _ModeTabButton(
              buttonKey: const Key('compare_mode_all_three_button'),
              icon: Icons.dashboard_customize_outlined,
              label: 'Đầy đủ (3 ảnh)',
              isSelected: currentMode == ResultComparisonMode.allThree,
              onTap: () => onModeChanged(ResultComparisonMode.allThree),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AnimatedContainer(
      duration: AppDurations.fast,
      decoration: BoxDecoration(
        color: isSelected ? colorScheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        boxShadow: isSelected ? AppShadows.soft : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          key: buttonKey,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BeforeAfterSubModeToggle extends StatelessWidget {
  const _BeforeAfterSubModeToggle({
    required this.isSplitSliderMode,
    required this.onSelectSideBySide,
    required this.onSelectSplitSlider,
  });

  final bool isSplitSliderMode;
  final VoidCallback onSelectSideBySide;
  final VoidCallback onSelectSplitSlider;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showHelperText = constraints.maxWidth >= 420;
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (showHelperText) ...[
              Flexible(
                child: Text(
                  isSplitSliderMode
                      ? 'Kéo thanh trượt ngang để đối chiếu chi tiết'
                      : 'Chế độ hiển thị song song 2 khung hình',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Flexible(
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: _SubModePillButton(
                        buttonKey: const Key(
                          'ui04_before_after_side_by_side_button',
                        ),
                        icon: Icons.view_column_rounded,
                        label: 'Cạnh nhau',
                        isSelected: !isSplitSliderMode,
                        onTap: onSelectSideBySide,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Flexible(
                      child: _SubModePillButton(
                        buttonKey: const Key(
                          'ui04_before_after_split_slider_button',
                        ),
                        icon: Icons.compare_rounded,
                        label: 'Trượt so sánh',
                        isSelected: isSplitSliderMode,
                        onTap: onSelectSplitSlider,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SubModePillButton extends StatelessWidget {
  const _SubModePillButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: isSelected ? colorScheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InteractiveSplitComparisonStage extends StatelessWidget {
  const _InteractiveSplitComparisonStage({
    required this.personBytes,
    required this.resultBytes,
    required this.splitFraction,
    required this.onUpdateFraction,
  });

  final Uint8List? personBytes;
  final Uint8List? resultBytes;
  final double splitFraction;
  final void Function(double localDx, double maxWidth) onUpdateFraction;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final dividerX = (maxWidth * splitFraction).clamp(0.0, maxWidth);

        return GestureDetector(
          key: const Key('ui04_split_slider_stage'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) =>
              onUpdateFraction(details.localPosition.dx, maxWidth),
          onHorizontalDragUpdate: (details) =>
              onUpdateFraction(details.localPosition.dx, maxWidth),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Base layer: BEFORE (Person image)
              _ImageComparisonCard(
                cardKey: const Key('result_before_person_card'),
                imageKey: const Key('result_before_person_image'),
                badgeLabel: 'TRƯỚC (Ảnh gốc)',
                icon: Icons.person_outline_rounded,
                bytes: personBytes,
                emptyMessage: 'Chưa có ảnh gốc để đối chiếu',
                isHighlighted: false,
                badgeAlignment: Alignment.topLeft,
              ),
              // Clipped overlay layer: AFTER (AI Result image on the right side)
              ClipRect(
                clipper: _SplitRectClipper(splitFraction: splitFraction),
                child: _ImageComparisonCard(
                  cardKey: const Key('result_after_card'),
                  imageKey: const Key('result_after_image'),
                  badgeLabel: 'SAU (Kết quả AI)',
                  icon: Icons.auto_awesome_rounded,
                  bytes: resultBytes,
                  emptyMessage: 'Chưa có ảnh kết quả',
                  isHighlighted: true,
                  badgeAlignment: Alignment.topRight,
                ),
              ),
              // Vertical divider line + circular drag handle
              Positioned(
                left: (dividerX - 18).clamp(0.0, maxWidth),
                top: 0,
                bottom: 0,
                width: 36,
                child: IgnorePointer(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 2.5,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        key: const Key('ui04_split_slider_handle'),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppGradients.primary,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: AppShadows.soft,
                        ),
                        child: Icon(
                          Icons.swap_horiz_rounded,
                          size: 18,
                          color: colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SplitRectClipper extends CustomClipper<Rect> {
  const _SplitRectClipper({required this.splitFraction});

  final double splitFraction;

  @override
  Rect getClip(Size size) {
    final splitX = (size.width * splitFraction).clamp(0.0, size.width);
    return Rect.fromLTRB(splitX, 0, size.width, size.height);
  }

  @override
  bool shouldReclip(covariant _SplitRectClipper oldClipper) {
    return oldClipper.splitFraction != splitFraction;
  }
}

class _SingleResultPanel extends StatelessWidget {
  const _SingleResultPanel({
    required this.resultBytes,
  });

  final Uint8List? resultBytes;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('comparison_result_only_view'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _ImageComparisonCard(
            cardKey: const Key('result_after_card'),
            imageKey: const Key('result_after_image'),
            badgeLabel: 'Ảnh kết quả thử trang phục (Zoom / Pan)',
            icon: Icons.auto_awesome_rounded,
            bytes: resultBytes,
            emptyMessage: 'Chưa có ảnh kết quả',
            isHighlighted: true,
            enableInteractiveZoom: true,
          ),
          Positioned(
            bottom: AppSpacing.md,
            left: AppSpacing.md,
            right: AppSpacing.md,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  key: const Key('ui04_zoom_hint_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.pinch_outlined,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Chụm 2 ngón tay để phóng to (4x)',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageComparisonCard extends StatelessWidget {
  const _ImageComparisonCard({
    required this.cardKey,
    required this.imageKey,
    required this.badgeLabel,
    required this.icon,
    required this.bytes,
    required this.emptyMessage,
    required this.isHighlighted,
    this.compact = false,
    this.enableInteractiveZoom = false,
    this.badgeAlignment = Alignment.topLeft,
  });

  final Key cardKey;
  final Key imageKey;
  final String badgeLabel;
  final IconData icon;
  final Uint8List? bytes;
  final String emptyMessage;
  final bool isHighlighted;
  final bool compact;
  final bool enableInteractiveZoom;
  final Alignment badgeAlignment;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasImage = bytes != null && bytes!.isNotEmpty;

    return Card(
      key: cardKey,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: isHighlighted
              ? colorScheme.primary
              : colorScheme.outlineVariant,
          width: isHighlighted ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 4 : 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Container(
            color: colorScheme.surfaceContainerHighest,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasImage)
                  enableInteractiveZoom
                      ? InteractiveViewer(
                          minScale: 1.0,
                          maxScale: 4.0,
                          child: _buildMemoryImage(colorScheme),
                        )
                      : _buildMemoryImage(colorScheme)
                else
                  Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: compact ? 24 : 36,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            emptyMessage,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                Align(
                  alignment: badgeAlignment,
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 6 : 8),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 8 : 10,
                        vertical: compact ? 3 : 5,
                      ),
                      decoration: BoxDecoration(
                        color: isHighlighted
                            ? AppColors.primary.withValues(alpha: 0.88)
                            : colorScheme.surface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: isHighlighted
                              ? Colors.white.withValues(alpha: 0.25)
                              : colorScheme.outlineVariant,
                        ),
                        boxShadow: AppShadows.soft,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: compact ? 13 : 15,
                            color: isHighlighted
                                ? Colors.white
                                : colorScheme.onSurface,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              badgeLabel,
                              style:
                                  (compact
                                          ? Theme.of(
                                              context,
                                            ).textTheme.labelSmall
                                          : Theme.of(
                                              context,
                                            ).textTheme.labelMedium)
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: isHighlighted
                                            ? Colors.white
                                            : colorScheme.onSurface,
                                      ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMemoryImage(ColorScheme colorScheme) {
    return Image.memory(
      bytes!,
      key: imageKey,
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => Center(
        child: Icon(
          Icons.broken_image_outlined,
          size: 36,
          color: colorScheme.error,
        ),
      ),
    );
  }
}
