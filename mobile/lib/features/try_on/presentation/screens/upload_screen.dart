import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_status_banner.dart';
import '../../../../core/widgets/app_sticky_bottom_bar.dart';
import '../../../../core/widgets/ios_nav_bar.dart';
import '../../application/try_on_draft_controller.dart';
import '../../data/models/health_status_model.dart';
import '../../data/try_on_repository.dart';
import '../widgets/draft_image_slot_card.dart';

/// Combined snapshot of Backend Liveness (`/health`) and Readiness (`/api/v1/health/ready`).
@immutable
class BackendConnectivitySnapshot {
  const BackendConnectivitySnapshot({
    required this.baseUrl,
    required this.liveness,
    this.readiness,
  });

  final String baseUrl;
  final HealthStatusModel liveness;
  final HealthStatusModel? readiness;

  bool get isReady =>
      liveness.isHealthy && (readiness == null || readiness!.isHealthy);
}

/// Riverpod [FutureProvider] that queries Backend health/readiness through [TryOnRepository].
final backendConnectivityProvider =
    FutureProvider.autoDispose<BackendConnectivitySnapshot>((ref) async {
      final repo = ref.watch(tryOnRepositoryProvider);
      final config = ref.watch(appConfigProvider);
      final liveness = await repo.checkHealth();
      HealthStatusModel? readiness;
      try {
        readiness = await repo.checkReadiness();
      } on ApiException {
        readiness = null;
      }
      return BackendConnectivitySnapshot(
        baseUrl: config.baseUrl,
        liveness: liveness,
        readiness: readiness,
      );
    });

/// Screen 1 (`/`): Matches `01_upload.html` 1:1 (Apple iOS HIG):
/// - Top `IosNavBar`: `Bước 1 / 4` (left) | `Tủ đồ` (right)
/// - Large Title: `Thử Đồ Ảo` (`26px` bold) + subheadline
/// - White `.ios-banner` status card with colored dot `●`
/// - 2-Column `.upload-grid` (`Ảnh của bạn` | `Trang phục`)
/// - Footnote text + Bottom bar with single `50px` CTA (`Tiếp tục`).
class UploadScreen extends ConsumerWidget {
  const UploadScreen({super.key});

  static const double sideBySideBreakpoint = 320;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectivityAsync = ref.watch(backendConnectivityProvider);
    final config = ref.watch(appConfigProvider);
    final draft = ref.watch(tryOnDraftControllerProvider);
    final draftController = ref.read(tryOnDraftControllerProvider.notifier);

    final personSlot = DraftImageSlotCard(
      slotKey: const Key('person_image_slot'),
      pickGalleryButtonKey: const Key('pick_person_gallery_button'),
      pickCameraButtonKey: const Key('pick_person_camera_button'),
      removeButtonKey: const Key('remove_person_image_button'),
      previewImageKey: const Key('person_image_preview'),
      icon: Icons.person_outline_rounded,
      title: 'Ảnh của bạn',
      emptyTitle: 'Thêm ảnh người',
      subtitle: 'Toàn thân, đứng thẳng',
      selectedImage: draft.personImage,
      isPicking: draft.activePickingSlot == TryOnImageSlot.person,
      isPersonSlot: true,
      onPickFromGallery: () =>
          draftController.pickPersonImage(source: ImageSource.gallery),
      onPickFromCamera: () =>
          draftController.pickPersonImage(source: ImageSource.camera),
      onRemove: draftController.removePersonImage,
    );
    final garmentSlot = DraftImageSlotCard(
      slotKey: const Key('garment_image_slot'),
      pickGalleryButtonKey: const Key('pick_garment_gallery_button'),
      pickCameraButtonKey: const Key('pick_garment_camera_button'),
      removeButtonKey: const Key('remove_garment_image_button'),
      previewImageKey: const Key('garment_image_preview'),
      icon: Icons.checkroom_rounded,
      title: 'Trang phục',
      emptyTitle: 'Thêm trang phục',
      subtitle: 'Rõ mặt trước',
      selectedImage: draft.garmentImage,
      isPicking: draft.activePickingSlot == TryOnImageSlot.garment,
      isPersonSlot: false,
      onPickFromGallery: () =>
          draftController.pickGarmentImage(source: ImageSource.gallery),
      onPickFromCamera: () =>
          draftController.pickGarmentImage(source: ImageSource.camera),
      onRemove: draftController.removeGarmentImage,
    );

    final String ctaLabel;
    if (draft.isReady) {
      ctaLabel = 'Tiếp tục';
    } else if (draft.selectedCount == 1) {
      ctaLabel = 'Chọn thêm trang phục (1/2)';
    } else {
      ctaLabel = 'Chọn đủ 2 ảnh để tiếp tục (0/2)';
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .ios-navbar: Bước 1 / 4 (left) — Tủ đồ (right)
            IosNavBar(
              leading: const Text(
                'Bước 1 / 4',
                key: Key('app_step_header'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0x993C3C43),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (draft.selectedCount > 0)
                    SizedBox(
                      width: 26,
                      height: 26,
                      child: IconButton(
                        key: const Key('clear_draft_button'),
                        padding: EdgeInsets.zero,
                        tooltip: 'Xóa toàn bộ ảnh đã chọn',
                        icon: const Icon(
                          Icons.restart_alt_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        onPressed: draft.isPicking
                            ? null
                            : draftController.clearDraft,
                      ),
                    ),
                  Flexible(
                    child: InkWell(
                      key: const Key('nav_history_button'),
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => context.push(AppRoutes.history),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Text(
                          'Tủ đồ',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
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
            // .viewport
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // .ios-large-title + .ios-subheadline
                    Text(
                      'Thử Đồ Ảo',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        height: 1.15,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Chọn ảnh toàn thân và trang phục bạn muốn mặc thử',
                      style: TextStyle(
                        fontSize: 14,
                        letterSpacing: -0.15,
                        color: Color(0x993C3C43),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // #status-banner (.ios-banner)
                    if (draft.errorMessage != null)
                      AppStatusBanner(
                        key: const Key('draft_error_banner'),
                        textKey: const Key('draft_error_text'),
                        dismissButtonKey: const Key(
                          'dismiss_draft_error_button',
                        ),
                        message: draft.errorMessage!,
                        onDismiss: draftController.clearError,
                      )
                    else
                      _UploadStatusBanner(draft: draft),
                    const SizedBox(height: 12),
                    // .upload-grid (2-column iOS Inset Cards — D04)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth >= sideBySideBreakpoint) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: personSlot),
                              const SizedBox(width: 12),
                              Expanded(child: garmentSlot),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            personSlot,
                            const SizedBox(height: 12),
                            garmentSlot,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    // .ios-footnote + subtle connectivity status
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Hỗ trợ định dạng JPG, PNG, WEBP tối đa 10 MB. Hủy chọn ảnh giữa chừng sẽ giữ nguyên ảnh đã chọn trước đó.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Color(0x993C3C43),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _CompactConnectivityFootnote(
                      connectivityAsync: connectivityAsync,
                      baseUrl: config.baseUrl,
                      onRefresh: () =>
                          ref.invalidate(backendConnectivityProvider),
                    ),
                  ],
                ),
              ),
            ),
            // .ios-bottom-bar (Single 50px CTA button)
            AppStickyBottomBar(
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  key: const Key('nav_preview_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.fillTertiaryLight,
                    disabledForegroundColor: const Color(0x4D3C3C43),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: draft.isReady
                      ? () => context.push(AppRoutes.preview)
                      : null,
                  child: Text(
                    ctaLabel,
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

/// White `.ios-banner` matching `01_upload.html` (`empty`, `partial`, `ready` states).
class _UploadStatusBanner extends StatelessWidget {
  const _UploadStatusBanner({required this.draft});

  final TryOnDraftState draft;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isReady = draft.isReady;
    final dotColor = isReady ? AppColors.success : AppColors.primary;

    final String bannerMessage;
    final String badgeText;
    if (isReady) {
      bannerMessage =
          'Đã sẵn sàng cả 2 ảnh. Chạm Tiếp tục để kiểm tra trước khi ghép.';
      badgeText = 'Sẵn sàng thử đồ';
    } else if (draft.selectedCount == 1) {
      bannerMessage =
          'Đã giữ lại 1 ảnh (Đã chọn 1/2). Hãy chọn thêm ảnh còn lại.';
      badgeText = 'Đã chọn 1/2';
    } else {
      bannerMessage =
          'Chọn Ảnh của bạn và Trang phục từ Thư viện hoặc Camera (Đã chọn 0/2).';
      badgeText = 'Đã chọn 0/2';
    }

    return Container(
      key: const Key('draft_readiness_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '●',
              style: TextStyle(
                color: dotColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$bannerMessage ($badgeText)',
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

/// Subtle 1-line footnote for backend health status so the top of the screen stays clean.
class _CompactConnectivityFootnote extends StatefulWidget {
  const _CompactConnectivityFootnote({
    required this.connectivityAsync,
    required this.baseUrl,
    required this.onRefresh,
  });

  final AsyncValue<BackendConnectivitySnapshot> connectivityAsync;
  final String baseUrl;
  final VoidCallback onRefresh;

  @override
  State<_CompactConnectivityFootnote> createState() =>
      _CompactConnectivityFootnoteState();
}

class _CompactConnectivityFootnoteState
    extends State<_CompactConnectivityFootnote> {
  bool _showEndpoint = false;

  @override
  Widget build(BuildContext context) {
    final async = widget.connectivityAsync;

    return InkWell(
      key: const Key('backend_connectivity_card'),
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _showEndpoint = !_showEndpoint),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: async.when(
                    loading: () => const Row(
                      children: [
                        SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(strokeWidth: 1.5),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Đang đồng bộ máy chủ AI...',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0x993C3C43),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    error: (error, _) {
                      final message = error is ApiException
                          ? error.userFriendlyMessage
                          : error.toString();
                      return Text(
                        'Chưa kết nối được Backend: $message',
                        key: const Key('backend_status_error_text'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.danger,
                        ),
                      );
                    },
                    data: (snapshot) {
                      final readyLabel = snapshot.readiness != null
                          ? ' • Readiness: ${snapshot.readiness!.status}'
                          : '';
                      return Text(
                        'Trạng thái: ${snapshot.liveness.status.toUpperCase()}$readyLabel',
                        key: const Key('backend_status_ok_text'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Color(0x993C3C43),
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: IconButton(
                    key: const Key('refresh_health_button'),
                    padding: EdgeInsets.zero,
                    tooltip: 'Kiểm tra lại kết nối',
                    onPressed: widget.onRefresh,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      size: 14,
                      color: Color(0x993C3C43),
                    ),
                  ),
                ),
              ],
            ),
            if (_showEndpoint)
              Text(
                'Endpoint: ${widget.baseUrl}',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  color: Color(0x993C3C43),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
