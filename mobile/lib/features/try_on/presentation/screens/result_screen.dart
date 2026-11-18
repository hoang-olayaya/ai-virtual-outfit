import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_status_banner.dart';
import '../../../../core/widgets/app_sticky_bottom_bar.dart';
import '../../../../core/widgets/ios_modals.dart';
import '../../../../core/widgets/ios_nav_bar.dart';
import '../../application/try_on_draft_controller.dart';
import '../../application/try_on_result_controller.dart';
import '../widgets/try_on_comparison_view.dart';

/// Screen 4 (`/result/:jobId`): Matches `04_result.html` 1:1 (Apple iOS HIG):
/// - Top `IosNavBar`: `Bước 4/4` (left) | `Kết Quả` (center) | `Tủ đồ` (right)
/// - `.ios-segmented`: `Kết quả` | `Song song` | `Kéo trượt`
/// - `.canvas-stage`: `20px` rounded showcase card
/// - `.ios-action-row`: 2 white buttons side-by-side (`Chia sẻ` | `Thử bộ khác` -> opens iOS Action Sheet)
/// - `.ios-bottom-bar`: Single `50px` primary CTA (`Lưu vào Tủ đồ` -> `✓ Đã lưu vào Tủ đồ`).
class ResultScreen extends ConsumerWidget {
  const ResultScreen({
    required this.jobId,
    super.key,
  });

  final String jobId;

  Future<void> _handleSave(
    BuildContext context,
    TryOnResultController controller,
  ) async {
    await controller.saveToHistory();
  }

  Future<void> _handleShare(
    BuildContext context,
    TryOnResultController controller,
  ) async {
    await controller.shareResult();
  }

  Future<void> _handleTryAgainActionSheet(
    BuildContext context,
    TryOnResultController controller,
  ) async {
    final choice = await showIosTryAgainActionSheet(context);
    if (choice == null || !context.mounted) {
      return;
    }
    switch (choice) {
      case IosTryAgainAction.keepPersonImage:
        controller.prepareTryAgain(clearDraft: false);
        context.go(AppRoutes.upload);
      case IosTryAgainAction.resetBothImages:
        controller.prepareTryAgain(clearDraft: true);
        context.go(AppRoutes.upload);
    }
  }

  void _handleTryAgainFromPreview(
    BuildContext context,
    TryOnResultController controller,
  ) {
    controller.prepareTryAgain(clearDraft: false);
    context.go(AppRoutes.preview);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultState = ref.watch(tryOnResultControllerProvider(jobId));
    final controller = ref.read(tryOnResultControllerProvider(jobId).notifier);
    final draft = ref.watch(tryOnDraftControllerProvider);
    final canActOnResult =
        !resultState.isLoadingResult &&
        resultState.loadError == null &&
        resultState.hasResultImage;

    final banners = <Widget>[];
    if (resultState.effectiveSaveErrorMessage != null) {
      banners.add(
        AppStatusBanner(
          key: const Key('result_save_error_banner'),
          textKey: const Key('result_save_error_text'),
          dismissButtonKey: const Key('dismiss_result_save_error_button'),
          message: resultState.effectiveSaveErrorMessage!,
          onDismiss: controller.clearSaveError,
        ),
      );
    }
    if (resultState.shareErrorMessage != null) {
      if (banners.isNotEmpty) {
        banners.add(const SizedBox(height: 6));
      }
      banners.add(
        AppStatusBanner(
          key: const Key('result_share_error_banner'),
          textKey: const Key('result_share_error_text'),
          dismissButtonKey: const Key('dismiss_result_share_error_button'),
          message: resultState.shareErrorMessage!,
          onDismiss: controller.clearShareError,
        ),
      );
    }
    if (banners.isEmpty && resultState.isSaved) {
      banners.add(
        Container(
          key: const Key('result_saved_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Row(
            children: [
              Text(
                '✓',
                style: TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Đã lưu vào Tủ đồ. Nút Lưu đã khóa để chống tạo bản trùng.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final Widget? bannerSlot = banners.isEmpty
        ? null
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: banners,
          );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .ios-navbar: Bước 4/4 | Kết Quả | Tủ đồ
            IosNavBar(
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Flexible(
                    child: Text(
                      'Bước 4/4',
                      key: Key('app_step_header'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0x993C3C43),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (draft.isReady) ...[
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: IconButton(
                        key: const Key('result_try_again_preview_button'),
                        padding: EdgeInsets.zero,
                        tooltip: 'Đổi ảnh nhanh tại màn Xem trước',
                        onPressed: () =>
                            _handleTryAgainFromPreview(context, controller),
                        icon: const Icon(
                          Icons.swap_horiz_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              title: 'Kết Quả',
              trailing: InkWell(
                key: const Key('result_nav_history_button'),
                borderRadius: BorderRadius.circular(6),
                onTap: () => context.push(AppRoutes.history),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Text(
                    'Tủ đồ',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
            // .viewport
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildMainBody(
                        context,
                        resultState: resultState,
                        controller: controller,
                        bannerSlot: bannerSlot,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // .ios-action-row: Chia sẻ | Thử bộ khác
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 42,
                            child: TextButton(
                              key: const Key('result_share_button'),
                              style: TextButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.surface,
                                foregroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed:
                                  (!canActOnResult || resultState.isSharing)
                                  ? null
                                  : () => _handleShare(context, controller),
                              child: Text(
                                resultState.isSharing
                                    ? 'Đang chia sẻ...'
                                    : 'Chia sẻ',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 42,
                            child: TextButton(
                              key: const Key('result_try_again_button'),
                              style: TextButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.surface,
                                foregroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () => _handleTryAgainActionSheet(
                                context,
                                controller,
                              ),
                              child: const Text(
                                'Thử bộ khác',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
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
                  ],
                ),
              ),
            ),
            // .ios-bottom-bar (Single 50px Save CTA)
            AppStickyBottomBar(
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  key: const Key('result_save_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: resultState.isSaved
                        ? AppColors.success.withValues(alpha: 0.14)
                        : AppColors.primary,
                    foregroundColor: resultState.isSaved
                        ? const Color(0xFF248A3D)
                        : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: (!canActOnResult || resultState.isSaving)
                      ? null
                      : () => _handleSave(context, controller),
                  child: Text(
                    resultState.isSaved
                        ? '✓ Đã lưu vào Tủ đồ'
                        : resultState.isSaving
                        ? 'Đang lưu...'
                        : 'Lưu vào Tủ đồ',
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

  Widget _buildMainBody(
    BuildContext context, {
    required TryOnResultState resultState,
    required TryOnResultController controller,
    required Widget? bannerSlot,
  }) {
    if (resultState.isLoadingResult) {
      return const _ResultLoadingCard();
    }

    if (resultState.loadError != null) {
      return _ResultLoadErrorCard(
        errorMessage:
            resultState.effectiveLoadErrorMessage ??
            'Không thể tải hình ảnh kết quả. Vui lòng thử lại.',
        errorCode: resultState.loadError!.rawCode.isNotEmpty
            ? resultState.loadError!.rawCode
            : resultState.loadError!.errorCode.rawValue,
        onRetryLoad: controller.loadResult,
      );
    }

    return TryOnComparisonView(
      comparisonMode: resultState.comparisonMode,
      onModeChanged: controller.setComparisonMode,
      resultImageBytes: resultState.resultImageBytes,
      personImageBytes: resultState.personImageBytes,
      garmentImageBytes: resultState.garmentImageBytes,
      bannerSlot: bannerSlot,
    );
  }
}

class _ResultLoadingCard extends StatelessWidget {
  const _ResultLoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('result_loading_indicator'),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              SizedBox(height: AppSpacing.md),
              Text(
                'Đang tải hình ảnh kết quả...',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultLoadErrorCard extends StatelessWidget {
  const _ResultLoadErrorCard({
    required this.errorMessage,
    required this.errorCode,
    required this.onRetryLoad,
  });

  final String errorMessage;
  final String errorCode;
  final VoidCallback onRetryLoad;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      key: const Key('result_load_error_card'),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.broken_image_outlined,
                size: 36,
                color: AppColors.danger,
              ),
              const SizedBox(height: 8),
              const Text(
                'Không thể tải ảnh kết quả',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.danger,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                errorMessage,
                key: const Key('result_load_error_message_text'),
                style: const TextStyle(fontSize: 13),
                textAlign: TextAlign.center,
              ),
              if (errorCode.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Mã lỗi: $errorCode',
                  key: const Key('result_load_error_code_text'),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: Color(0x993C3C43),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('result_retry_load_button'),
                onPressed: onRetryLoad,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Tải lại ảnh kết quả'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
