import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_status_banner.dart';
import '../../../../core/widgets/app_sticky_bottom_bar.dart';
import '../../../try_on/presentation/widgets/try_on_comparison_view.dart';
import '../../application/history_controller.dart';

/// History Detail Screen (`/history/:jobId`): Displays full details, interactive Before/After
/// and 3-Panel comparison, Share via native share sheet, and Delete actions for a saved result.
///
/// Implements FR-09, FR-13, FR-14, FR-15, FR-16, NFR-02, NFR-03, and Scenario T11 in Phase F05
/// (upgraded to Personal Lookbook Studio UX in Phase UI-05):
/// - Fetches saved item metadata (`GET /api/v1/history/{jobId}`), result image bytes
///   (`GET /api/v1/try-ons/{jobId}/image`), and input comparison images
///   (`GET /api/v1/try-ons/{jobId}/inputs/person` & `garment`) from the Backend.
/// - Reuses [TryOnComparisonView] so users can compare Before/After (Side-by-Side & Split Slider)
///   even after an app restart.
/// - Keeps Share (`share_plus`) and Delete (`DELETE /api/v1/history/{jobId}`) strictly isolated.
class HistoryDetailScreen extends ConsumerWidget {
  const HistoryDetailScreen({
    required this.jobId,
    super.key,
  });

  final String jobId;

  void _navigateBackToHistory(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.history);
    }
  }

  Future<void> _handleShare(
    BuildContext context,
    HistoryDetailController controller,
  ) async {
    await controller.shareResult();
  }

  Future<void> _handleConfirmAndDelete(
    BuildContext context,
    HistoryDetailController controller,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('history_delete_confirm_dialog'),
        title: const Text('Xóa kết quả khỏi Lịch sử?'),
        content: Text(
          'Bạn có chắc chắn muốn xóa kết quả này (Job ID: $jobId) khỏi danh sách Lịch sử đã lưu?',
        ),
        actions: [
          TextButton(
            key: const Key('history_delete_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const Key('history_delete_confirm_button'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xóa kết quả'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final deleted = await controller.deleteFromHistory();
    if (!context.mounted) {
      return;
    }

    if (deleted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            key: Key('history_detail_delete_success_snackbar'),
            content: Text('Đã xóa kết quả khỏi Lịch sử.'),
            duration: Duration(seconds: 2),
          ),
        );
      _navigateBackToHistory(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailState = ref.watch(historyDetailControllerProvider(jobId));
    final controller = ref.read(
      historyDetailControllerProvider(jobId).notifier,
    );
    final canActOnDetail =
        !detailState.isLoadingDetail &&
        detailState.loadError == null &&
        detailState.hasResultImage &&
        !detailState.isDeleted;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết kết quả đã lưu'),
        actions: [
          IconButton(
            key: const Key('history_detail_refresh_button'),
            tooltip: 'Tải lại chi tiết',
            onPressed: detailState.isLoadingDetail
                ? null
                : controller.loadDetail,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _HistoryDetailMetadataHeader(
                      jobId: jobId,
                      savedAt:
                          detailState.item?.savedAt ??
                          detailState.item?.completedAt ??
                          detailState.item?.createdAt,
                      isSaved: detailState.item?.isSaved ?? false,
                    ),
                    if (detailState.effectiveDeleteErrorMessage != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppStatusBanner(
                        key: const Key('history_detail_delete_error_banner'),
                        textKey: const Key('history_detail_delete_error_text'),
                        dismissButtonKey: const Key(
                          'dismiss_history_detail_delete_error_button',
                        ),
                        message: detailState.effectiveDeleteErrorMessage!,
                        onDismiss: controller.clearDeleteError,
                      ),
                    ],
                    if (detailState.shareErrorMessage != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppStatusBanner(
                        key: const Key('history_detail_share_error_banner'),
                        textKey: const Key('history_detail_share_error_text'),
                        dismissButtonKey: const Key(
                          'dismiss_history_detail_share_error_button',
                        ),
                        message: detailState.shareErrorMessage!,
                        onDismiss: controller.clearShareError,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: _buildMainBody(
                        context,
                        detailState: detailState,
                        controller: controller,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AppStickyBottomBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('history_detail_share_button'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: (!canActOnDetail || detailState.isSharing)
                              ? null
                              : () => _handleShare(context, controller),
                          icon: detailState.isSharing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.share_outlined, size: 18),
                          label: Text(
                            detailState.isSharing
                                ? 'Đang chia sẻ...'
                                : 'Chia sẻ ảnh',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('history_detail_delete_button'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                            side: BorderSide(
                              color: canActOnDetail
                                  ? Theme.of(context).colorScheme.error
                                  : Theme.of(
                                      context,
                                    ).colorScheme.outlineVariant,
                            ),
                          ),
                          onPressed: (!canActOnDetail || detailState.isDeleting)
                              ? null
                              : () => _handleConfirmAndDelete(
                                  context,
                                  controller,
                                ),
                          icon: detailState.isDeleting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            detailState.isDeleting
                                ? 'Đang xóa...'
                                : 'Xóa khỏi lịch sử',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    key: const Key('history_detail_back_button'),
                    onPressed: () => _navigateBackToHistory(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('Quay lại Lịch sử'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainBody(
    BuildContext context, {
    required HistoryDetailState detailState,
    required HistoryDetailController controller,
  }) {
    if (detailState.isLoadingDetail) {
      return const _HistoryDetailLoadingCard();
    }

    if (detailState.loadError != null) {
      final error = detailState.loadError!;
      return _HistoryDetailLoadErrorCard(
        isNotFound: detailState.isNotFoundError,
        errorMessage:
            detailState.effectiveLoadErrorMessage ??
            'Không thể tải chi tiết mục lịch sử này.',
        errorCode: error.rawCode.isNotEmpty
            ? error.rawCode
            : error.errorCode.rawValue,
        onRetryLoad: controller.loadDetail,
      );
    }

    return TryOnComparisonView(
      comparisonMode: detailState.comparisonMode,
      onModeChanged: controller.setComparisonMode,
      resultImageBytes: detailState.resultImageBytes,
      personImageBytes: detailState.personImageBytes,
      garmentImageBytes: detailState.garmentImageBytes,
    );
  }
}

class _HistoryDetailMetadataHeader extends StatelessWidget {
  const _HistoryDetailMetadataHeader({
    required this.jobId,
    required this.savedAt,
    required this.isSaved,
  });

  final String jobId;
  final DateTime? savedAt;
  final bool isSaved;

  static String _formatTimestamp(DateTime timestamp) {
    final local = timestamp.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year;
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.collections_bookmark_rounded,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Job ID: $jobId',
                  key: const Key('history_detail_job_id_text'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isSaved) ...[
                const SizedBox(width: AppSpacing.sm),
                Container(
                  key: const Key('history_detail_saved_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: AppColors.success),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Đã lưu',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (savedAt != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Lưu lúc: ${_formatTimestamp(savedAt!)}',
                    key: const Key('history_detail_saved_at_text'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryDetailLoadingCard extends StatelessWidget {
  const _HistoryDetailLoadingCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      key: const Key('history_detail_loading_indicator'),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              SizedBox(height: AppSpacing.lg),
              Text(
                'Đang tải chi tiết kết quả và ảnh đối chiếu Trước / Sau...',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryDetailLoadErrorCard extends StatelessWidget {
  const _HistoryDetailLoadErrorCard({
    required this.isNotFound,
    required this.errorMessage,
    required this.errorCode,
    required this.onRetryLoad,
  });

  final bool isNotFound;
  final String errorMessage;
  final String errorCode;
  final VoidCallback onRetryLoad;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      key: const Key('history_detail_error_card'),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colorScheme.error),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.errorContainer,
                ),
                alignment: Alignment.center,
                child: Icon(
                  isNotFound
                      ? Icons.search_off_rounded
                      : Icons.broken_image_outlined,
                  size: 28,
                  color: colorScheme.error,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                isNotFound
                    ? 'Mục lịch sử không tồn tại hoặc đã bị xóa'
                    : 'Không thể tải chi tiết kết quả đã lưu',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.error,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                errorMessage,
                key: const Key('history_detail_error_message_text'),
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (errorCode.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    'Mã lỗi: $errorCode',
                    key: const Key('history_detail_error_code_text'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                key: const Key('history_detail_retry_button'),
                onPressed: onRetryLoad,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Thử tải lại'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
