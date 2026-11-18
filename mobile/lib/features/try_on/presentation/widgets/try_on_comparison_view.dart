import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/try_on_result_controller.dart';

/// Matches `.ios-segmented` + `.canvas-stage` in `04_result.html` and `06_history_detail.html` 1:1:
/// - Single-tier 3-tab iOS `UISegmentedControl`: `Kết quả` | `Song song` | `Kéo trượt`
/// - Optional status banner slot between the segmented control and `.canvas-stage`
/// - `.canvas-stage`: `20px` rounded white showcase card with soft shadow.
class TryOnComparisonView extends StatefulWidget {
  const TryOnComparisonView({
    required this.comparisonMode,
    required this.onModeChanged,
    this.resultImageBytes,
    this.personImageBytes,
    this.garmentImageBytes,
    this.bannerSlot,
    super.key,
  });

  final ResultComparisonMode comparisonMode;
  final ValueChanged<ResultComparisonMode> onModeChanged;
  final Uint8List? resultImageBytes;
  final Uint8List? personImageBytes;
  final Uint8List? garmentImageBytes;
  final Widget? bannerSlot;

  @override
  State<TryOnComparisonView> createState() => _TryOnComparisonViewState();
}

enum _IosCompareTab {
  single, // Kết quả
  sideBySide, // Song song
  slider, // Kéo trượt
}

class _TryOnComparisonViewState extends State<TryOnComparisonView> {
  _IosCompareTab _activeTab = _IosCompareTab.single;
  double _splitFraction = 0.5;

  @override
  void initState() {
    super.initState();
    _syncTabFromMode(widget.comparisonMode);
  }

  @override
  void didUpdateWidget(covariant TryOnComparisonView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.comparisonMode != widget.comparisonMode) {
      _syncTabFromMode(widget.comparisonMode);
    }
  }

  void _syncTabFromMode(ResultComparisonMode mode) {
    switch (mode) {
      case ResultComparisonMode.resultOnly:
        _activeTab = _IosCompareTab.single;
      case ResultComparisonMode.beforeAfter:
        if (_activeTab != _IosCompareTab.slider) {
          _activeTab = _IosCompareTab.sideBySide;
        }
      case ResultComparisonMode.allThree:
        _activeTab = _IosCompareTab.slider;
    }
  }

  void _selectTab(_IosCompareTab tab) {
    setState(() {
      _activeTab = tab;
    });
    switch (tab) {
      case _IosCompareTab.single:
        widget.onModeChanged(ResultComparisonMode.resultOnly);
      case _IosCompareTab.sideBySide:
        widget.onModeChanged(ResultComparisonMode.beforeAfter);
      case _IosCompareTab.slider:
        widget.onModeChanged(ResultComparisonMode.allThree);
    }
  }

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
        // .ios-segmented: Kết quả | Song song | Kéo trượt
        _IosSegmentedControl(
          activeTab: _activeTab,
          onSelectSingle: () => _selectTab(_IosCompareTab.single),
          onSelectSideBySide: () => _selectTab(_IosCompareTab.sideBySide),
          onSelectSlider: () => _selectTab(_IosCompareTab.slider),
        ),
        if (widget.bannerSlot != null) ...[
          const SizedBox(height: 10),
          widget.bannerSlot!,
        ],
        const SizedBox(height: 10),
        // .canvas-stage
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: _buildStageContent(context),
          ),
        ),
      ],
    );
  }

  Widget _buildStageContent(BuildContext context) {
    switch (_activeTab) {
      case _IosCompareTab.single:
        return _SingleResultStage(
          resultBytes: widget.resultImageBytes,
        );
      case _IosCompareTab.sideBySide:
        return _SideBySideStage(
          personBytes: widget.personImageBytes,
          resultBytes: widget.resultImageBytes,
        );
      case _IosCompareTab.slider:
        return _InteractiveSplitComparisonStage(
          personBytes: widget.personImageBytes,
          garmentBytes: widget.garmentImageBytes,
          resultBytes: widget.resultImageBytes,
          splitFraction: _splitFraction,
          onUpdateFraction: _updateSplitFraction,
        );
    }
  }
}

/// Native iOS `UISegmentedControl` matching `.ios-segmented` in `04_result.html` 1:1.
class _IosSegmentedControl extends StatelessWidget {
  const _IosSegmentedControl({
    required this.activeTab,
    required this.onSelectSingle,
    required this.onSelectSideBySide,
    required this.onSelectSlider,
  });

  final _IosCompareTab activeTab;
  final VoidCallback onSelectSingle;
  final VoidCallback onSelectSideBySide;
  final VoidCallback onSelectSlider;

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;

    return Container(
      key: const Key('comparison_mode_selector'),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: isLight
            ? AppColors.fillTertiaryLight
            : AppColors.fillTertiaryDark,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegButton(
              buttonKey: const Key('compare_mode_result_only_button'),
              label: 'Kết quả',
              isSelected: activeTab == _IosCompareTab.single,
              onTap: onSelectSingle,
            ),
          ),
          Expanded(
            child: _SegButton(
              buttonKey: const Key('compare_mode_before_after_button'),
              secondaryKey: const Key('ui04_before_after_side_by_side_button'),
              label: 'Song song',
              isSelected: activeTab == _IosCompareTab.sideBySide,
              onTap: onSelectSideBySide,
            ),
          ),
          Expanded(
            child: _SegButton(
              buttonKey: const Key('compare_mode_all_three_button'),
              secondaryKey: const Key('ui04_before_after_split_slider_button'),
              label: 'Kéo trượt',
              isSelected: activeTab == _IosCompareTab.slider,
              onTap: onSelectSlider,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegButton extends StatelessWidget {
  const _SegButton({
    required this.buttonKey,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.secondaryKey,
  });

  final Key buttonKey;
  final Key? secondaryKey;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = scheme.brightness == Brightness.light;
    final knobColor = isLight ? Colors.white : const Color(0xFF636366);

    return AnimatedContainer(
      duration: AppDurations.fast,
      decoration: BoxDecoration(
        color: isSelected ? knobColor : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        boxShadow: isSelected
            ? const [
                BoxShadow(
                  color: Color(0x1F000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 1,
                  offset: Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          key: buttonKey,
          borderRadius: BorderRadius.circular(7),
          onTap: onTap,
          child: Padding(
            key: secondaryKey,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: scheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tab 1: `Kết quả` (`.stage-single` in `04_result.html`).
class _SingleResultStage extends StatelessWidget {
  const _SingleResultStage({required this.resultBytes});

  final Uint8List? resultBytes;

  @override
  Widget build(BuildContext context) {
    final hasImage = resultBytes != null && resultBytes!.isNotEmpty;

    return Container(
      key: const Key('comparison_result_only_view'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE5F1FF), Color(0xFFF5E8FF)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: Image.memory(
                resultBytes!,
                key: const Key('result_after_image'),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    const Center(child: Icon(Icons.broken_image_outlined)),
              ),
            )
          else
            const Center(
              child: Text(
                'Ảnh kết quả đã ghép',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          Positioned(
            bottom: 10,
            left: 12,
            right: 12,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  key: const Key('ui04_zoom_hint_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: const Text(
                    'Chụm 2 ngón tay để phóng to (4x)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0x993C3C43),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

/// Tab 2: `Song song` (`.stage-sbs` in `04_result.html`).
class _SideBySideStage extends StatelessWidget {
  const _SideBySideStage({
    required this.personBytes,
    required this.resultBytes,
  });

  final Uint8List? personBytes;
  final Uint8List? resultBytes;

  @override
  Widget build(BuildContext context) {
    final hasPerson = personBytes != null && personBytes!.isNotEmpty;
    final hasResult = resultBytes != null && resultBytes!.isNotEmpty;

    return Container(
      key: const Key('comparison_before_after_view'),
      color: AppColors.borderLight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left pane: Trước
          Expanded(
            child: Container(
              key: const Key('result_before_person_card'),
              color: const Color(0xFFE5F1FF),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasPerson)
                    Image.memory(
                      personBytes!,
                      key: const Key('result_before_person_image'),
                      fit: BoxFit.contain,
                    )
                  else
                    const Center(
                      child: Text(
                        'Trước',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0040DD),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: const Text(
                        'Trước',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0040DD),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 1),
          // Right pane: Sau
          Expanded(
            child: Container(
              key: const Key('result_after_card'),
              color: const Color(0xFFF5E8FF),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasResult)
                    Image.memory(
                      resultBytes!,
                      key: const Key('result_after_image'),
                      fit: BoxFit.contain,
                    )
                  else
                    const Center(
                      child: Text(
                        'Sau',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF5E2B97),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: const Text(
                        'Sau',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tab 3: `Kéo trượt` (interactive split slider stage).
class _InteractiveSplitComparisonStage extends StatelessWidget {
  const _InteractiveSplitComparisonStage({
    required this.personBytes,
    required this.garmentBytes,
    required this.resultBytes,
    required this.splitFraction,
    required this.onUpdateFraction,
  });

  final Uint8List? personBytes;
  final Uint8List? garmentBytes;
  final Uint8List? resultBytes;
  final double splitFraction;
  final void Function(double localDx, double maxWidth) onUpdateFraction;

  @override
  Widget build(BuildContext context) {
    final hasPerson = personBytes != null && personBytes!.isNotEmpty;
    final hasGarment = garmentBytes != null && garmentBytes!.isNotEmpty;
    final hasResult = resultBytes != null && resultBytes!.isNotEmpty;

    return LayoutBuilder(
      key: const Key('comparison_all_three_view'),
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
              Container(
                key: const Key('result_before_person_card'),
                color: const Color(0xFFE5F1FF),
                child: hasPerson
                    ? Image.memory(
                        personBytes!,
                        key: const Key('result_before_person_image'),
                        fit: BoxFit.contain,
                      )
                    : const Center(child: Text('Trước')),
              ),
              // Clipped overlay layer: AFTER (Result image)
              ClipRect(
                clipper: _SplitRectClipper(splitFraction: splitFraction),
                child: Container(
                  key: const Key('result_after_card'),
                  color: const Color(0xFFF5E8FF),
                  child: hasResult
                      ? Image.memory(
                          resultBytes!,
                          key: const Key('result_after_image'),
                          fit: BoxFit.contain,
                        )
                      : const Center(child: Text('Sau')),
                ),
              ),
              // Garment mini pill badge in bottom-left corner
              if (hasGarment)
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: Container(
                    key: const Key('result_input_garment_card'),
                    width: 40,
                    height: 52,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: AppShadows.soft,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.memory(
                        garmentBytes!,
                        key: const Key('result_input_garment_image'),
                        fit: BoxFit.cover,
                      ),
                    ),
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
                        width: 2,
                        color: Colors.white,
                      ),
                      Container(
                        key: const Key('ui04_split_slider_handle'),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.30),
                          ),
                          boxShadow: AppShadows.segmentedKnob,
                        ),
                        child: const Icon(
                          Icons.swap_horiz_rounded,
                          size: 18,
                          color: AppColors.primary,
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
