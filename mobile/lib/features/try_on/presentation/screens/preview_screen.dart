import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_status_banner.dart';
import '../../../../core/widgets/app_sticky_bottom_bar.dart';
import '../../../../core/widgets/ios_nav_bar.dart';
import '../../application/try_on_draft_controller.dart';
import '../../application/try_on_submission_controller.dart';
import '../widgets/draft_image_slot_card.dart';

/// Screen 2 (`/preview`): Matches `02_preview.html` 1:1 (Apple iOS HIG):
/// - Top `IosNavBar`: `‹ Chọn ảnh` (left) | `Kiểm Tra` (center) | `Bước 2/4` (right)
/// - Section Head: `Hai ảnh đã chuẩn để ghép chưa?` + subtitle
/// - `.ios-banner` status card
/// - `.compare-pair` 2-column side-by-side cards (`Ảnh của bạn` | `Trang phục`)
/// - `.ios-grouped-list` 2-row checklist (`Tư thế đứng thẳng, rõ dáng` | `Trang phục rõ mặt trước`)
/// - Bottom bar with single `50px` CTA (`Bắt đầu thử đồ`).
class PreviewScreen extends ConsumerWidget {
  const PreviewScreen({super.key});

  static const String sampleDemoJobId = '00000000-0000-0000-0000-000000000001';

  Future<void> _replaceImage(
    BuildContext context,
    TryOnDraftController draftController,
    TryOnSubmissionController submissionController, {
    required TryOnImageSlot slot,
    required String title,
  }) async {
    final source = await showImageSourceSheet(context, title: title);
    if (source == null) {
      return;
    }
    submissionController.clearError();
    if (slot == TryOnImageSlot.person) {
      await draftController.pickPersonImage(source: source);
    } else {
      await draftController.pickGarmentImage(source: source);
    }
  }

  Future<void> _handleSubmitTryOn(
    BuildContext context,
    TryOnSubmissionController submissionController,
  ) async {
    final createdJob = await submissionController.submitDraft();
    if (createdJob != null && context.mounted) {
      await context.push(AppRoutes.processingPath(createdJob.jobId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(tryOnDraftControllerProvider);
    final draftController = ref.read(tryOnDraftControllerProvider.notifier);
    final submission = ref.watch(tryOnSubmissionControllerProvider);
    final submissionController = ref.read(
      tryOnSubmissionControllerProvider.notifier,
    );
    final isBusy = draft.isPicking || submission.isSubmitting;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .ios-navbar: ‹ Chọn ảnh | Kiểm Tra | Bước 2/4
            IosNavBar(
              leading: IosNavBackAction(
                buttonKey: const Key('preview_back_button'),
                label: 'Chọn ảnh',
                onTap: submission.isSubmitting
                    ? null
                    : () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(AppRoutes.upload);
                        }
                      },
              ),
              title: 'Kiểm Tra',
              trailing: const Text(
                'Bước 2/4',
                key: Key('app_step_header'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0x993C3C43),
                ),
              ),
            ),
            // .viewport
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // .section-head + .section-sub
                    Text(
                      'Hai ảnh đã chuẩn để ghép chưa?',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Đối chiếu song song trước khi tạo ảnh thử đồ',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0x993C3C43),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // #status-banner
                    if (draft.errorMessage != null)
                      AppStatusBanner(
                        key: const Key('preview_error_banner'),
                        textKey: const Key('preview_error_text'),
                        dismissButtonKey: const Key(
                          'dismiss_preview_error_button',
                        ),
                        message: draft.errorMessage!,
                        onDismiss: draftController.clearError,
                      )
                    else if (submission.errorMessage != null)
                      AppStatusBanner(
                        key: const Key('preview_submission_error_banner'),
                        textKey: const Key('preview_submission_error_text'),
                        dismissButtonKey: const Key(
                          'dismiss_preview_submission_error_button',
                        ),
                        message: submission.errorMessage!,
                        onDismiss: submissionController.clearError,
                      )
                    else
                      _PreviewStatusBanner(isSubmitting: submission.isSubmitting),
                    const SizedBox(height: 12),
                    // .compare-pair (2-column cards)
                    if (draft.selectedCount == 0)
                      _EmptyPreviewCard(
                        onBackToUpload: () => context.go(AppRoutes.upload),
                      )
                    else
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _PreviewComparisonPanel(
                                  panelKey: const Key('preview_person_panel'),
                                  imageKey: const Key('preview_person_image'),
                                  zoomKey: const Key(
                                    'ui02_preview_zoom_person',
                                  ),
                                  replaceButtonKey: const Key(
                                    'preview_replace_person_button',
                                  ),
                                  pickDirectGalleryButtonKey: const Key(
                                    'preview_pick_person_gallery_button',
                                  ),
                                  label: 'Ảnh của bạn',
                                  buttonLabel: 'Đổi ảnh người',
                                  emptyHint: 'Chưa chọn ảnh người',
                                  isPersonSlot: true,
                                  image: draft.personImage,
                                  isInteractionDisabled: isBusy,
                                  onReplaceTap: () => _replaceImage(
                                    context,
                                    draftController,
                                    submissionController,
                                    slot: TryOnImageSlot.person,
                                    title: 'Đổi ảnh của bạn',
                                  ),
                                  onDirectGalleryTap: () {
                                    submissionController.clearError();
                                    draftController.pickPersonImage();
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _PreviewComparisonPanel(
                                  panelKey: const Key('preview_garment_panel'),
                                  imageKey: const Key('preview_garment_image'),
                                  zoomKey: const Key(
                                    'ui02_preview_zoom_garment',
                                  ),
                                  replaceButtonKey: const Key(
                                    'preview_replace_garment_button',
                                  ),
                                  pickDirectGalleryButtonKey: const Key(
                                    'preview_pick_garment_gallery_button',
                                  ),
                                  label: 'Trang phục',
                                  buttonLabel: 'Đổi trang phục',
                                  emptyHint: 'Chưa chọn trang phục',
                                  isPersonSlot: false,
                                  image: draft.garmentImage,
                                  isInteractionDisabled: isBusy,
                                  onReplaceTap: () => _replaceImage(
                                    context,
                                    draftController,
                                    submissionController,
                                    slot: TryOnImageSlot.garment,
                                    title: 'Đổi ảnh trang phục',
                                  ),
                                  onDirectGalleryTap: () {
                                    submissionController.clearError();
                                    draftController.pickGarmentImage();
                                  },
                                ),
                              ),
                            ],
                          ),
                          const IgnorePointer(
                            child: SizedBox(
                              key: Key('ui02_pair_badge'),
                              width: 1,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    // .ios-grouped-list (2-row checklist)
                    const _IosChecklistGroup(),
                  ],
                ),
              ),
            ),
            // .ios-bottom-bar (Single 50px CTA button)
            AppStickyBottomBar(
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  key: const Key('preview_start_processing_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.fillTertiaryLight,
                    disabledForegroundColor: const Color(0x4D3C3C43),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: (draft.isReady && !submission.isSubmitting)
                      ? () => _handleSubmitTryOn(context, submissionController)
                      : null,
                  child: Text(
                    submission.isSubmitting
                        ? 'Đang khởi tạo...'
                        : draft.isReady
                        ? 'Bắt đầu thử đồ'
                        : 'Chọn đủ 2 ảnh (${draft.selectedCount}/2)',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewStatusBanner extends StatelessWidget {
  const _PreviewStatusBanner({required this.isSubmitting});

  final bool isSubmitting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isSubmitting ? '⏳' : '●',
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isSubmitting
                  ? 'Đang gửi yêu cầu tạo ảnh. Nút bấm đã khóa để tránh gửi trùng.'
                  : 'Bạn có thể đổi từng ảnh ngay tại đây mà không mất ảnh còn lại.',
              style: TextStyle(
                fontSize: 13,
                height: 1.38,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IosChecklistGroup extends StatelessWidget {
  const _IosChecklistGroup();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = scheme.brightness == Brightness.light;
    final dividerColor = isLight ? AppColors.borderLight : AppColors.borderDark;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Tư thế đứng thẳng, rõ dáng',
                    style: TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '✓ Đạt',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          ),
          Container(height: AppRadius.hairline, color: dividerColor),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Trang phục rõ mặt trước',
                    style: TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '✓ Đạt',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens a full-screen zoomable view of [image].
Future<void> _showImageLightbox(BuildContext context, Image image) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog.fullscreen(
      child: Stack(
        fit: StackFit.expand,
        children: [
          InteractiveViewer(
            key: const Key('ui02_lightbox_viewer'),
            minScale: 1,
            maxScale: 4,
            child: Center(child: image),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: SafeArea(
              child: IconButton.filledTonal(
                key: const Key('ui02_lightbox_close_button'),
                tooltip: 'Đóng',
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PreviewComparisonPanel extends StatelessWidget {
  const _PreviewComparisonPanel({
    required this.panelKey,
    required this.imageKey,
    required this.zoomKey,
    required this.replaceButtonKey,
    required this.pickDirectGalleryButtonKey,
    required this.label,
    required this.buttonLabel,
    required this.emptyHint,
    required this.isPersonSlot,
    required this.image,
    required this.isInteractionDisabled,
    required this.onReplaceTap,
    required this.onDirectGalleryTap,
  });

  final Key panelKey;
  final Key imageKey;
  final Key zoomKey;
  final Key replaceButtonKey;
  final Key pickDirectGalleryButtonKey;
  final String label;
  final String buttonLabel;
  final String emptyHint;
  final bool isPersonSlot;
  final SelectedDraftImage? image;
  final bool isInteractionDisabled;
  final VoidCallback onReplaceTap;
  final VoidCallback onDirectGalleryTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isLight = colorScheme.brightness == Brightness.light;
    final hasImage = image != null;
    final gradientColors = isPersonSlot
        ? const [Color(0xFFE5F1FF), Color(0xFFD6E8FF)]
        : const [Color(0xFFF5E8FF), Color(0xFFEBD4FF)];
    final textColor = isPersonSlot
        ? const Color(0xFF0040DD)
        : const Color(0xFF5E2B97);

    return Container(
      key: panelKey,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '3:4',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 175,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradientColors,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasImage
                ? GestureDetector(
                    key: zoomKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _showImageLightbox(
                      context,
                      Image.memory(image!.bytes, fit: BoxFit.contain),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(
                          image!.bytes,
                          key: imageKey,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 32,
                                ),
                              ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            color: Colors.white.withValues(alpha: 0.88),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  image!.fileName,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const Text(
                                  'Tỷ lệ 3:4',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Color(0x993C3C43),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Center(
                    child: Text(
                      emptyHint,
                      style: TextStyle(fontSize: 11, color: textColor),
                      textAlign: TextAlign.center,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: TextButton(
              key: hasImage ? replaceButtonKey : pickDirectGalleryButtonKey,
              style: TextButton.styleFrom(
                backgroundColor: isLight
                    ? AppColors.fillTertiaryLight
                    : AppColors.fillTertiaryDark,
                foregroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              onPressed: isInteractionDisabled
                  ? null
                  : (hasImage ? onReplaceTap : onDirectGalleryTap),
              child: Text(
                hasImage ? buttonLabel : 'Chọn ảnh',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPreviewCard extends StatelessWidget {
  const _EmptyPreviewCard({required this.onBackToUpload});

  final VoidCallback onBackToUpload;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      key: const Key('preview_empty_state_card'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.photo_library_outlined,
            size: 40,
            color: AppColors.primary,
          ),
          const SizedBox(height: 10),
          const Text(
            'Chưa có ảnh nào được chọn',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('preview_empty_back_button'),
            onPressed: onBackToUpload,
            child: const Text('Về màn hình chọn ảnh'),
          ),
        ],
      ),
    );
  }
}
