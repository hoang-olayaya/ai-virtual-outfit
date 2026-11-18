import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_status_banner.dart';
import '../../../../core/widgets/ios_modals.dart';
import '../../../../core/widgets/ios_nav_bar.dart';
import '../../application/history_controller.dart';
import '../../data/models/history_item_model.dart';

/// Screen 5 (`/history`): Matches `05_history.html` 1:1 (Apple iOS HIG):
/// - Top `IosNavBar`: `‹ Thử đồ` (left) | `X mục` badge (right)
/// - Large Title: `Tủ Đồ Đã Lưu` (`28px` bold) + subtitle
/// - `.history-grid`: 2-column iOS Photos grid of `.ios-item-card` (`16px` radius, `8px` padding, `card-thumb` + `pill-overlay` `🧍‍♀️+🧥` + title + timestamp).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  static const String sampleHistoryJobId =
      '00000000-0000-0000-0000-000000000001';

  Future<void> _confirmAndDeleteItem(
    BuildContext context,
    HistoryController controller,
    HistoryItemModel item,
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

    final deleted = await controller.deleteItem(item.jobId);
    if (deleted && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            key: Key('history_delete_success_snackbar'),
            content: Text('Đã xóa kết quả khỏi Tủ đồ.'),
            duration: Duration(seconds: 2),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyState = ref.watch(historyControllerProvider);
    final controller = ref.read(historyControllerProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .ios-navbar: ‹ Thử đồ (left) — X mục (right)
            IosNavBar(
              leading: IosNavBackAction(
                label: 'Thử đồ',
                onTap: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.upload);
                  }
                },
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!historyState.isLoadingInitial &&
                      historyState.loadError == null)
                    Container(
                      key: const Key('history_total_count_badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${historyState.total} mục',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      key: const Key('history_refresh_button'),
                      padding: EdgeInsets.zero,
                      tooltip: 'Làm mới lịch sử',
                      onPressed: historyState.isLoadingInitial
                          ? null
                          : () => controller.refresh(),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // .viewport
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (historyState.effectiveDeleteErrorMessage != null) ...[
                      AppStatusBanner(
                        key: const Key('history_delete_error_banner'),
                        textKey: const Key('history_delete_error_text'),
                        dismissButtonKey: const Key(
                          'dismiss_history_delete_error_button',
                        ),
                        message: historyState.effectiveDeleteErrorMessage!,
                        onDismiss: controller.clearDeleteError,
                      ),
                      const SizedBox(height: 10),
                    ],
                    Expanded(
                      child: _buildMainBody(
                        context,
                        historyState: historyState,
                        controller: controller,
                      ),
                    ),
                  ],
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
    required HistoryListState historyState,
    required HistoryController controller,
  }) {
    if (historyState.isLoadingInitial && historyState.items.isEmpty) {
      return const _HistoryLoadingView();
    }

    if (historyState.loadError != null && historyState.items.isEmpty) {
      final error = historyState.loadError!;
      return _HistoryLoadErrorView(
        errorMessage:
            historyState.effectiveLoadErrorMessage ??
            'Kiểm tra kết nối mạng của bạn và thử lại.',
        errorCode: error.rawCode.isNotEmpty
            ? error.rawCode
            : error.errorCode.rawValue,
        onRetry: () => controller.loadInitial(),
      );
    }

    if (historyState.items.isEmpty) {
      return _HistoryEmptyView(
        onTryNow: () => context.go(AppRoutes.upload),
      );
    }

    final items = historyState.items;
    final rowCount = (items.length + 1) ~/ 2;
    final hasFooter =
        historyState.hasMore ||
        historyState.isLoadingMore ||
        historyState.loadMoreError != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // .ios-large-title + subtitle
        Text(
          'Tủ Đồ Đã Lưu',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Mới nhất lên đầu • Chạm để xem đối chiếu Trước/Sau',
          style: TextStyle(
            fontSize: 13,
            color: Color(0x993C3C43),
          ),
        ),
        const SizedBox(height: 12),
        // .history-grid
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.pixels >=
                      notification.metrics.maxScrollExtent - 160 &&
                  historyState.hasMore &&
                  !historyState.isLoadingMore &&
                  historyState.loadMoreError == null) {
                controller.loadMore();
              }
              return false;
            },
            child: RefreshIndicator(
              onRefresh: () => controller.refresh(),
              child: ListView.separated(
                key: const Key('history_list_view'),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: rowCount + (hasFooter ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, rowIndex) {
                  if (rowIndex >= rowCount) {
                    return _HistoryPaginationFooter(
                      isLoadingMore: historyState.isLoadingMore,
                      errorMessage: historyState.effectiveLoadMoreErrorMessage,
                      onLoadMore: controller.loadMore,
                    );
                  }

                  final leftIndex = rowIndex * 2;
                  final rightIndex = leftIndex + 1;
                  final leftItem = items[leftIndex];
                  final rightItem = rightIndex < items.length
                      ? items[rightIndex]
                      : null;

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildGridItemCard(
                          context,
                          item: leftItem,
                          index: leftIndex,
                          historyState: historyState,
                          controller: controller,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: rightItem != null
                            ? _buildGridItemCard(
                                context,
                                item: rightItem,
                                index: rightIndex,
                                historyState: historyState,
                                controller: controller,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGridItemCard(
    BuildContext context, {
    required HistoryItemModel item,
    required int index,
    required HistoryListState historyState,
    required HistoryController controller,
  }) {
    final thumbnailBytes = historyState.thumbnailFor(item.jobId);
    final isLoadingThumb = historyState.isLoadingThumbnail(item.jobId);
    final isDeleting = historyState.isDeletingJob(item.jobId);

    return _HistoryItemCard(
      item: item,
      index: index,
      isFirstItem: index == 0,
      thumbnailBytes: thumbnailBytes,
      isLoadingThumbnail: isLoadingThumb,
      isDeleting: isDeleting,
      onOpenDetail: () => context.push(
        AppRoutes.historyDetailPath(item.jobId),
      ),
      onDelete: () => _confirmAndDeleteItem(
        context,
        controller,
        item,
      ),
    );
  }
}

/// Matches `.ios-item-card` in `05_history.html` 1:1.
class _HistoryItemCard extends StatelessWidget {
  const _HistoryItemCard({
    required this.item,
    required this.index,
    required this.isFirstItem,
    required this.thumbnailBytes,
    required this.isLoadingThumbnail,
    required this.isDeleting,
    required this.onOpenDetail,
    required this.onDelete,
  });

  final HistoryItemModel item;
  final int index;
  final bool isFirstItem;
  final Uint8List? thumbnailBytes;
  final bool isLoadingThumbnail;
  final bool isDeleting;
  final VoidCallback onOpenDetail;
  final VoidCallback onDelete;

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
    final displayTime = item.savedAt ?? item.completedAt ?? item.createdAt;

    return Container(
      key: Key('history_item_card_${item.jobId}'),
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
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: Key('history_open_detail_button_${item.jobId}'),
          borderRadius: BorderRadius.circular(16),
          onTap: isDeleting ? null : onOpenDetail,
          child: Padding(
            key: isFirstItem ? const Key('history_open_detail_button') : null,
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // .card-thumb
                Container(
                  height: 148,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFE5F1FF), Color(0xFFF5E8FF)],
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildThumbnail(colorScheme),
                      // Subtle delete button in top-right corner
                      Positioned(
                        top: 6,
                        right: 6,
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: IconButton(
                            key: Key('history_delete_button_${item.jobId}'),
                            padding: EdgeInsets.zero,
                            tooltip: 'Xóa khỏi Tủ đồ',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.85,
                              ),
                            ),
                            onPressed: isDeleting ? null : onDelete,
                            icon: isDeleting
                                ? const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 14,
                                    color: AppColors.danger,
                                  ),
                          ),
                        ),
                      ),
                      // .pill-overlay at bottom-right
                      Positioned(
                        bottom: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            '🧍‍♀️+🧥',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Bộ trang phục #${index + 1}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _formatTimestamp(displayTime),
                  key: Key('history_item_timestamp_${item.jobId}'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0x993C3C43),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(ColorScheme colorScheme) {
    final bytes = thumbnailBytes;
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        key: Key('history_item_thumbnail_${item.jobId}'),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) => Icon(
          Icons.broken_image_outlined,
          color: colorScheme.error,
        ),
      );
    }

    if (isLoadingThumbnail) {
      return const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return const Center(
      child: Text('🧍‍♀️🧥', style: TextStyle(fontSize: 28)),
    );
  }
}

class _HistoryPaginationFooter extends StatelessWidget {
  const _HistoryPaginationFooter({
    required this.isLoadingMore,
    required this.errorMessage,
    required this.onLoadMore,
  });

  final bool isLoadingMore;
  final String? errorMessage;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (isLoadingMore) {
      return const Padding(
        key: Key('history_load_more_indicator'),
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (errorMessage != null) {
      return Container(
        key: const Key('history_load_more_error_banner'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              errorMessage!,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onErrorContainer,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('history_load_more_retry_button'),
              onPressed: onLoadMore,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: const Text('Thử tải thêm lại'),
            ),
          ],
        ),
      );
    }

    return Center(
      child: OutlinedButton.icon(
        key: const Key('history_load_more_button'),
        onPressed: onLoadMore,
        icon: const Icon(Icons.expand_more_rounded),
        label: const Text('Tải thêm lịch sử'),
      ),
    );
  }
}

class _HistoryLoadingView extends StatelessWidget {
  const _HistoryLoadingView();

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('history_loading_indicator'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Tủ Đồ Đã Lưu',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildSkeletonCard(context)),
            const SizedBox(width: 12),
            Expanded(child: _buildSkeletonCard(context)),
          ],
        ),
      ],
    );
  }

  Widget _buildSkeletonCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Container(
            height: 148,
            decoration: BoxDecoration(
              color: AppColors.fillTertiaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.fillTertiaryLight,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Matches `.empty-state` in `05_history.html` 1:1.
class _HistoryEmptyView extends StatelessWidget {
  const _HistoryEmptyView({required this.onTryNow});

  final VoidCallback onTryNow;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('history_empty_state'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🧥', style: TextStyle(fontSize: 42)),
            const SizedBox(height: 10),
            const Text(
              'Chưa có kết quả nào được lưu',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Các bộ đồ bạn bấm Lưu vào Tủ đồ sau khi thử sẽ xuất hiện tại đây.',
              style: TextStyle(
                fontSize: 14,
                color: Color(0x993C3C43),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                key: const Key('history_empty_try_now_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onTryNow,
                child: const Text(
                  'Thử bộ trang phục đầu tiên',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryLoadErrorView extends StatelessWidget {
  const _HistoryLoadErrorView({
    required this.errorMessage,
    required this.errorCode,
    required this.onRetry,
  });

  final String errorMessage;
  final String errorCode;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('history_error_card'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('⚠️', style: TextStyle(fontSize: 38)),
            const SizedBox(height: 10),
            const Text(
              'Không thể tải Tủ đồ',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              errorMessage,
              key: const Key('history_error_message_text'),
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
                key: const Key('history_error_code_text'),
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
                key: const Key('history_retry_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onRetry,
                child: const Text(
                  'Thử lại',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
