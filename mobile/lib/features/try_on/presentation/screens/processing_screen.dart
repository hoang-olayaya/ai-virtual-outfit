import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_sticky_bottom_bar.dart';
import '../../../../core/widgets/ios_nav_bar.dart';
import '../../application/job_status_controller.dart';
import '../../data/models/job_model.dart';

/// Screen 3 (`/processing/:jobId`): Matches `03_processing.html` 1:1 (Apple iOS HIG):
/// - Top `IosNavBar`: `Đang Ghép Trang Phục` (left) | `Bước 3/4` badge (right)
/// - `.ios-banner` status card (`queued`, `processing`, `reconnect`, `failed`)
/// - `.stage-card`: `56×56` rounded square glyph (`⏳`/`✨`/`📡`/`!`), title, subtitle, `4px` slim progress bar
/// - `.ios-grouped` 3-row stepper (`1. Kiểm tra 2 ảnh đầu vào` | `2. Ghép trang phục lên dáng người` | `3. Tinh chỉnh ánh sáng & chi tiết`)
/// - Bottom bar with `Hủy & Quay lại` (or `Thử lại với 2 ảnh này` on failure).
class ProcessingScreen extends ConsumerStatefulWidget {
  const ProcessingScreen({
    required this.jobId,
    super.key,
  });

  final String jobId;

  @override
  ConsumerState<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends ConsumerState<ProcessingScreen>
    with WidgetsBindingObserver {
  bool _hasNavigatedToResult = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(
      jobStatusControllerProvider(widget.jobId).notifier,
    );
    switch (state) {
      case AppLifecycleState.resumed:
        controller.resumePolling();
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        controller.pausePolling();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _navigateToResultOnce() {
    if (_hasNavigatedToResult || !mounted) {
      return;
    }
    _hasNavigatedToResult = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.pushReplacement(AppRoutes.resultPath(widget.jobId));
    });
  }

  void _returnToPreviewOrUpload() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.preview);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<JobStatusState>(
      jobStatusControllerProvider(widget.jobId),
      (previous, next) {
        if (next.isSucceeded && (previous == null || !previous.isSucceeded)) {
          _navigateToResultOnce();
        }
      },
    );

    final statusState = ref.watch(jobStatusControllerProvider(widget.jobId));
    final controller = ref.read(
      jobStatusControllerProvider(widget.jobId).notifier,
    );

    if (statusState.isSucceeded && !_hasNavigatedToResult) {
      _navigateToResultOnce();
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .ios-navbar: Đang Ghép Trang Phục — Bước 3/4
            IosNavBar(
              title: 'Đang Ghép Trang Phục',
              trailing: Container(
                key: const Key('processing_status_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Bước 3/4',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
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
                    // 1. #status-banner
                    _ProcessingBanner(
                      statusState: statusState,
                      onRetryNow: controller.refreshNow,
                    ),
                    const SizedBox(height: 12),
                    // 2. .stage-card
                    _IosStageCard(
                      jobId: widget.jobId,
                      statusState: statusState,
                    ),
                    const SizedBox(height: 12),
                    // 3. .ios-grouped (3-row stepper)
                    _IosGroupedStepper(status: statusState.effectiveStatus),
                    if (statusState.isFailed) ...[
                      const SizedBox(height: 12),
                      _FailureMetadataCard(
                        jobId: widget.jobId,
                        statusState: statusState,
                        onRetryPoll: controller.refreshNow,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // .ios-bottom-bar
            AppStickyBottomBar(
              child: statusState.isFailed
                  ? SizedBox(
                      height: 48,
                      child: FilledButton(
                        key: const Key('processing_back_to_preview_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _returnToPreviewOrUpload,
                        child: const Text(
                          'Thử lại với 2 ảnh này',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  : SizedBox(
                      height: 44,
                      child: TextButton(
                        key: const Key('processing_cancel_button'),
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.fillTertiaryLight,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _returnToPreviewOrUpload,
                        child: const Text(
                          'Hủy & Quay lại',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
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

class _ProcessingBanner extends StatelessWidget {
  const _ProcessingBanner({
    required this.statusState,
    required this.onRetryNow,
  });

  final JobStatusState statusState;
  final VoidCallback onRetryNow;

  @override
  Widget build(BuildContext context) {
    if (statusState.isFailed) {
      final errorMsg =
          statusState.effectiveErrorMessage ??
          'Không thể hoàn tất ghép ảnh. Hai ảnh gốc vẫn được giữ nguyên để bạn thử lại ngay.';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF2F2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('⚠️', style: TextStyle(fontSize: 13)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                errorMsg,
                key: const Key('processing_error_message_text'),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.38,
                  color: Color(0xFFD70015),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (statusState.hasTransientNetworkIssue) {
      final msg = statusState.transientError!.userFriendlyMessage;
      return Container(
        key: const Key('processing_network_warning_banner'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF9EB),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📡', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mạng chập chờn — Đang tự kết nối lại ($msg). Lượt thử đồ vẫn đang chạy ngầm, không bị hủy.',
                    key: const Key('processing_network_warning_text'),
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.38,
                      color: Color(0xFFB25000),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('processing_retry_poll_button'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFFB25000),
                ),
                onPressed: statusState.isFetching ? null : onRetryNow,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text(
                  'Thử kết nối lại ngay',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isQueued = statusState.effectiveStatus == JobStatus.queued;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '●',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isQueued
                  ? 'Đã nhận yêu cầu, đang chuẩn bị xử lý...'
                  : 'Hệ thống đang căn chỉnh trang phục theo dáng người của bạn (khoảng 10–20 giây).',
              style: TextStyle(
                fontSize: 13,
                height: 1.38,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Matches `.stage-card` in `03_processing.html` 1:1.
class _IosStageCard extends StatelessWidget {
  const _IosStageCard({
    required this.jobId,
    required this.statusState,
  });

  final String jobId;
  final JobStatusState statusState;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = statusState.effectiveStatus;
    final hasNetworkIssue = statusState.hasTransientNetworkIssue;

    final String glyph;
    final String title;
    final String subtitle;
    final double progress;
    final Color barColor;

    if (statusState.isFailed) {
      glyph = '!';
      title = 'Ghép trang phục gián đoạn';
      subtitle = 'Bạn không cần chọn lại 2 ảnh từ đầu';
      progress = 1.0;
      barColor = AppColors.danger;
    } else if (hasNetworkIssue) {
      glyph = '📡';
      title = 'Đang đồng bộ lại kết nối...';
      subtitle = 'Tự động kiểm tra lại sau 2 giây';
      progress = 0.68;
      barColor = AppColors.warning;
    } else if (status == JobStatus.queued) {
      glyph = '⏳';
      title = 'Đang trong hàng đợi';
      subtitle = 'Sẽ bắt đầu ghép trong giây lát';
      progress = 0.25;
      barColor = AppColors.primary;
    } else {
      glyph = '✨';
      title = 'Đang tổng hợp hình ảnh...';
      subtitle = 'Tự động mở kết quả ngay khi hoàn tất';
      progress = 0.68;
      barColor = AppColors.primary;
    }

    return Container(
      key: const Key('ui03_progress_card'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.canvasLight,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: Text(
              glyph,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: statusState.isFailed ? AppColors.danger : null,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            key: const Key('processing_headline_text'),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: scheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0x993C3C43),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FractionallySizedBox(
            widthFactor: 0.8,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: AppColors.fillTertiaryLight,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Matches `.ios-grouped` 3-row stepper in `03_processing.html` 1:1.
class _IosGroupedStepper extends StatelessWidget {
  const _IosGroupedStepper({required this.status});

  final JobStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDone = status == JobStatus.succeeded;
    final isProcessing = status == JobStatus.processing || isDone;

    return Container(
      key: const Key('processing_steps_card'),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          _StepperRow(
            title: '1. Kiểm tra 2 ảnh đầu vào',
            badge: 'Hoàn tất',
            badgeColor: AppColors.success,
            isBold: false,
            isMuted: false,
            showDivider: true,
          ),
          _StepperRow(
            title: '2. Ghép trang phục lên dáng người',
            badge: isDone
                ? 'Hoàn tất'
                : isProcessing
                ? 'Đang xử lý'
                : 'Chuẩn bị',
            badgeColor: isDone ? AppColors.success : AppColors.primary,
            isBold: !isDone,
            isMuted: false,
            showDivider: true,
          ),
          _StepperRow(
            title: '3. Tinh chỉnh ánh sáng & chi tiết',
            badge: isDone ? 'Hoàn tất' : 'Chờ',
            badgeColor: isDone ? AppColors.success : const Color(0x993C3C43),
            isBold: false,
            isMuted: !isDone,
            showDivider: false,
          ),
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.isBold,
    required this.isMuted,
    required this.showDivider,
  });

  final String title;
  final String badge;
  final Color badgeColor;
  final bool isBold;
  final bool isMuted;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isBold ? FontWeight.w600 : FontWeight.w400,
                    color: isMuted ? const Color(0x993C3C43) : Colors.black,
                  ),
                ),
              ),
              Text(
                badge,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: badgeColor,
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Container(
            height: AppRadius.hairline,
            color: AppColors.borderLight,
          ),
      ],
    );
  }
}

class _FailureMetadataCard extends StatelessWidget {
  const _FailureMetadataCard({
    required this.jobId,
    required this.statusState,
    required this.onRetryPoll,
  });

  final String jobId;
  final JobStatusState statusState;
  final VoidCallback onRetryPoll;

  @override
  Widget build(BuildContext context) {
    final errorCode = statusState.effectiveErrorCode;
    final canRetryStatusCheck =
        statusState.fatalError != null && statusState.job?.isFailed != true;

    return Container(
      key: const Key('processing_error_card'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (errorCode != null && errorCode.isNotEmpty)
            Text(
              'Mã lỗi: $errorCode',
              key: const Key('processing_error_code_text'),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          if (canRetryStatusCheck) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('processing_retry_poll_button'),
              onPressed: statusState.isFetching ? null : onRetryPoll,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Kiểm tra lại trạng thái'),
            ),
          ],
        ],
      ),
    );
  }
}
