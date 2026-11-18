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
import '../../../try_on/presentation/widgets/try_on_comparison_view.dart';
import '../../application/history_controller.dart';

/// Screen 6 (`/history/:jobId`): Matches `06_history_detail.html` 1:1 (Apple iOS HIG):
/// - Top `IosNavBar`: `‹ Tủ đồ` (left) | `Chi Tiết` (center) | `Xóa` red button (right)
/// - `.ios-segmented`: `Kết quả` | `Song song` | `Kéo trượt`
/// - `.canvas-stage`: `20px` rounded showcase card
/// - `.ios-grouped`: 2-row source metadata (`🧍‍♀️ Ảnh của bạn` | `🧥 Trang phục`)
/// - `.ios-bottom-bar`: Single `50px` primary CTA (`Chia sẻ ảnh kết quả`).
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
    final confirmed = await showIosDeleteConfirmDialog(
      context,
      titleText: 'Xóa bộ trang phục này?',
      contentText:
          'Ảnh kết quả này sẽ bị xóa vĩnh viễn khỏi Tủ đồ đã lưu của bạn.',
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
            content: Text('Đã xóa kết quả khỏi Tủ đồ.'),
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

    Widget? bannerSlot;
    if (detailState.effectiveDeleteErrorMessage != null) {
      bannerSlot = AppStatusBanner(
        key: const Key('history_detail_delete_error_banner'),
        textKey: const Key('history_detail_delete_error_text'),
        dismissButtonKey: const Key(
          'dismiss_history_detail_delete_error_button',
        ),
        message: detailState.effectiveDeleteErrorMessage!,
        onDismiss: controller.clearDeleteError,
      );
    } else if (detailState.shareErrorMessage != null) {
      bannerSlot = AppStatusBanner(
        key: const Key('history_detail_share_error_banner'),
        textKey: const Key('history_detail_share_error_text'),
        dismissButtonKey: const Key(
          'dismiss_history_detail_share_error_button',
        ),
        message: detailState.shareErrorMessage!,
        onDismiss: controller.clearShareError,
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .ios-navbar: ‹ Tủ đồ | Chi Tiết | Xóa
            IosNavBar(
              leading: IosNavBackAction(
                buttonKey: const Key('history_detail_back_button'),
                label: 'Tủ đồ',
                onTap: () => _navigateBackToHistory(context),
              ),
              title: 'Chi Tiết',
              trailing: InkWell(
                key: const Key('history_detail_delete_button'),
                borderRadius: BorderRadius.circular(6),
                onTap: (!canActOnDetail || detailState.isDeleting)
                    ? null
                    : () => _handleConfirmAndDelete(context, controller),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Text(
                    detailState.isDeleting ? 'Đang xóa...' : 'Xóa',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: (!canActOnDetail || detailState.isDeleting)
                          ? const Color(0x4D3C3C43)
                          : AppColors.danger,
                    ),
                  ),
                ),
              ),
            ),
            // .viewport (#detail-vp)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 10,
                ),
                child: _buildMainBody(
                  context,
                  detailState: detailState,
                  controller: controller,
                  bannerSlot: bannerSlot,
                ),
              ),
            ),
            // .ios-bottom-bar (Single 50px Share CTA)
            if (detailState.loadError == null)
              AppStickyBottomBar(
                child: SizedBox(
                  height: 50,
                  child: FilledButton(
                    key: const Key('history_detail_share_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor: AppColors.fillTertiaryLight,
                      disabledForegroundColor: const Color(0x4D3C3C43),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: (!canActOnDetail || detailState.isSharing)
                        ? null
                        : () => _handleShare(context, controller),
                    child: Text(
                      detailState.isSharing
                          ? 'Đang chia sẻ...'
                          : 'Chia sẻ ảnh kết quả',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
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
    required HistoryDetailState detailState,
    required HistoryDetailController controller,
    required Widget? bannerSlot,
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
            'Mục này có thể đã bị xóa khỏi Tủ đồ.',
        errorCode: error.rawCode.isNotEmpty
            ? error.rawCode
            : error.errorCode.rawValue,
        onRetryLoad: controller.loadDetail,
        onBackToHistory: () => _navigateBackToHistory(context),
      );
    }

    final savedAt =
        detailState.item?.savedAt ??
        detailState.item?.completedAt ??
        detailState.item?.createdAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: TryOnComparisonView(
            comparisonMode: detailState.comparisonMode,
            onModeChanged: controller.setComparisonMode,
            resultImageBytes: detailState.resultImageBytes,
            personImageBytes: detailState.personImageBytes,
            garmentImageBytes: detailState.garmentImageBytes,
            bannerSlot: bannerSlot,
          ),
        ),
        const SizedBox(height: 10),
        // .ios-grouped (2-row source metadata)
        _IosSourceInfoCard(
          jobId: jobId,
          savedAt: savedAt,
        ),
      ],
    );
  }
}

/// Matches `.ios-grouped` in `06_history_detail.html` 1:1.
class _IosSourceInfoCard extends StatelessWidget {
  const _IosSourceInfoCard({
    required this.jobId,
    required this.savedAt,
  });

  final String jobId;
  final DateTime? savedAt;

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
    final scheme = Theme.of(context).colorScheme;
    final timeStr = savedAt != null ? _formatTimestamp(savedAt!) : 'Đã lưu';

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '🧍‍♀️ Ảnh của bạn',
                  style: TextStyle(fontSize: 13),
                ),
                Flexible(
                  child: Text(
                    'Đã lưu ($jobId)',
                    key: const Key('history_detail_job_id_text'),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0x993C3C43),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: AppRadius.hairline,
            color: AppColors.borderLight,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '🧥 Trang phục',
                  style: TextStyle(fontSize: 13),
                ),
                Flexible(
                  child: Text(
                    timeStr,
                    key: const Key('history_detail_saved_at_text'),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0x993C3C43),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _HistoryDetailLoadingCard extends StatelessWidget {
  const _HistoryDetailLoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('history_detail_loading_indicator'),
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
                'Đang tải chi tiết bộ trang phục...',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Matches `not-found` state in `06_history_detail.html` 1:1.
class _HistoryDetailLoadErrorCard extends StatelessWidget {
  const _HistoryDetailLoadErrorCard({
    required this.isNotFound,
    required this.errorMessage,
    required this.errorCode,
    required this.onRetryLoad,
    required this.onBackToHistory,
  });

  final bool isNotFound;
  final String errorMessage;
  final String errorCode;
  final VoidCallback onRetryLoad;
  final VoidCallback onBackToHistory;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('history_detail_error_card'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('⚠️', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 10),
            Text(
              isNotFound
                  ? 'Mục lịch sử không tồn tại hoặc đã bị xóa'
                  : 'Không thể tải chi tiết kết quả đã lưu',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              errorMessage,
              key: const Key('history_detail_error_message_text'),
              style: const TextStyle(
                fontSize: 13,
                color: Color(0x993C3C43),
              ),
              textAlign: TextAlign.center,
            ),
            if (errorCode.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Mã lỗi: $errorCode',
                key: const Key('history_detail_error_code_text'),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Color(0x993C3C43),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                key: const Key('history_detail_retry_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: isNotFound ? onBackToHistory : onRetryLoad,
                child: Text(
                  isNotFound ? 'Quay lại Tủ đồ' : 'Thử tải lại',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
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
