import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/job_status_controller.dart';
import '../../application/try_on_draft_controller.dart';
import '../../data/models/job_model.dart';

/// Processing Screen (`/processing/:jobId`): Polls Backend job status
/// (`queued` -> `processing` -> `succeeded` / `failed`).
///
/// Implements FR-07, FR-08, FR-10, FR-16, NFR-02, NFR-05, and Scenario T09
/// (UI-03 AI Synthesis Studio Stage upgrade):
/// - Runs a single-flight status polling loop via [JobStatusController].
/// - Pauses polling when app enters background and resumes immediately on foreground.
/// - Preserves `jobId` and shows a non-blocking warning banner when transient network
///   failures occur (`network failure != job failed`).
/// - Navigates automatically to `ResultScreen` (`/result/:jobId`) when `status == succeeded`.
/// - Displays a structured error card with retry/recovery actions when `status == failed`
///   or a terminal error occurs.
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
    final draft = ref.watch(tryOnDraftControllerProvider);

    if (statusState.isSucceeded && !_hasNavigatedToResult) {
      _navigateToResultOnce();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đang tạo ảnh thử đồ'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: statusState.isFailed
              ? _ProcessingFailureView(
                  jobId: widget.jobId,
                  statusState: statusState,
                  onRetryPoll: controller.refreshNow,
                  onBackToPreview: _returnToPreviewOrUpload,
                )
              : _ProcessingActiveView(
                  jobId: widget.jobId,
                  statusState: statusState,
                  personImage: draft.personImage,
                  garmentImage: draft.garmentImage,
                  onRetryPoll: controller.refreshNow,
                  onOpenResult: () => context.pushReplacement(
                    AppRoutes.resultPath(widget.jobId),
                  ),
                ),
        ),
      ),
    );
  }
}

class _ProcessingActiveView extends StatelessWidget {
  const _ProcessingActiveView({
    required this.jobId,
    required this.statusState,
    required this.personImage,
    required this.garmentImage,
    required this.onRetryPoll,
    required this.onOpenResult,
  });

  final String jobId;
  final JobStatusState statusState;
  final SelectedDraftImage? personImage;
  final SelectedDraftImage? garmentImage;
  final VoidCallback onRetryPoll;
  final VoidCallback onOpenResult;

  static double _stageProgress(JobStatus status) {
    switch (status) {
      case JobStatus.queued:
        return 0.35;
      case JobStatus.processing:
        return 0.75;
      case JobStatus.succeeded:
        return 1.00;
      case JobStatus.failed:
        return 0.00;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = statusState.effectiveStatus;
    final targetProgress = _stageProgress(status);
    final hasDraftPreview = personImage != null || garmentImage != null;

    final String statusBadgeLabel;
    final String headline;
    final String subtitle;

    switch (status) {
      case JobStatus.queued:
        statusBadgeLabel = 'Đang xếp hàng chờ xử lý (Queued)';
        headline = 'Yêu cầu thử đồ đã được tiếp nhận...';
        subtitle =
            'Hệ thống đang chuẩn bị tài nguyên AI để xử lý hai bức ảnh của bạn.';
      case JobStatus.processing:
        statusBadgeLabel = 'AI đang ghép trang phục (Processing)';
        headline = 'Đang tạo ảnh thử trang phục...';
        subtitle =
            'Mô hình AI đang mô phỏng trang phục lên hình ảnh của bạn. Quá trình này có thể mất vài giây.';
      case JobStatus.succeeded:
        statusBadgeLabel = 'Hoàn tất tạo ảnh (Succeeded)';
        headline = 'Tạo ảnh thử trang phục thành công!';
        subtitle = 'Đang mở màn hình hiển thị kết quả...';
      case JobStatus.failed:
        statusBadgeLabel = 'Xử lý thất bại';
        headline = 'Không thể hoàn tất tạo ảnh';
        subtitle = '';
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AiSynthesisProgressCard(
          jobId: jobId,
          status: status,
          isSucceeded: statusState.isSucceeded,
          targetProgress: targetProgress,
          statusBadgeLabel: statusBadgeLabel,
          headline: headline,
          subtitle: subtitle,
        ),
        if (hasDraftPreview) ...[
          const SizedBox(height: AppSpacing.md),
          _DraftPairMiniPreview(
            personImage: personImage,
            garmentImage: garmentImage,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        _ProcessingStepsCard(status: status),
        if (statusState.hasTransientNetworkIssue) ...[
          const SizedBox(height: AppSpacing.md),
          _TransientNetworkWarningBanner(
            message: statusState.transientError!.userFriendlyMessage,
            consecutiveErrors: statusState.consecutiveTransientErrors,
            isFetching: statusState.isFetching,
            onRetryNow: onRetryPoll,
          ),
        ],
        if (statusState.isSucceeded) ...[
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            key: const Key('processing_to_result_button'),
            onPressed: onOpenResult,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Xem kết quả ngay'),
          ),
        ],
      ],
    );
  }
}

class _AiSynthesisProgressCard extends StatelessWidget {
  const _AiSynthesisProgressCard({
    required this.jobId,
    required this.status,
    required this.isSucceeded,
    required this.targetProgress,
    required this.statusBadgeLabel,
    required this.headline,
    required this.subtitle,
  });

  final String jobId;
  final JobStatus status;
  final bool isSucceeded;
  final double targetProgress;
  final String statusBadgeLabel;
  final String headline;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final activeAccent = isSucceeded ? AppColors.success : colorScheme.primary;
    final IconData stageIcon;
    switch (status) {
      case JobStatus.queued:
        stageIcon = Icons.hourglass_top_rounded;
      case JobStatus.processing:
        stageIcon = Icons.auto_awesome_rounded;
      case JobStatus.succeeded:
        stageIcon = Icons.check_circle_rounded;
      case JobStatus.failed:
        stageIcon = Icons.error_outline_rounded;
    }

    return Card(
      key: const Key('ui03_progress_card'),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: targetProgress, end: targetProgress),
          duration: AppDurations.normal,
          curve: Curves.easeOutCubic,
          builder: (context, animatedProgress, _) {
            final percent = (animatedProgress * 100).round();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 108,
                    height: 108,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: activeAccent.withValues(alpha: 0.08),
                    ),
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: 88,
                      height: 88,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 88,
                            height: 88,
                            child: CircularProgressIndicator(
                              value: animatedProgress,
                              strokeWidth: 6,
                              backgroundColor:
                                  colorScheme.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                activeAccent,
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                stageIcon,
                                size: 26,
                                color: activeAccent,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$percent%',
                                key: const Key('ui03_progress_percentage_text'),
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: activeAccent,
                                    ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Container(
                    key: const Key('processing_status_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSucceeded
                          ? AppColors.success.withValues(alpha: 0.14)
                          : colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: isSucceeded
                            ? AppColors.success
                            : colorScheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      statusBadgeLabel,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: isSucceeded
                            ? AppColors.success
                            : colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  headline,
                  key: const Key('processing_headline_text'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: animatedProgress,
                    minHeight: 6,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(activeAccent),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'Job ID: $jobId',
                      key: const Key('processing_job_id_text'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DraftPairMiniPreview extends StatelessWidget {
  const _DraftPairMiniPreview({
    required this.personImage,
    required this.garmentImage,
  });

  final SelectedDraftImage? personImage;
  final SelectedDraftImage? garmentImage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      key: const Key('ui03_draft_pair_preview'),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: _MiniInputThumbnail(
                thumbKey: const Key('ui03_person_mini_thumb'),
                label: 'Ảnh của bạn',
                icon: Icons.person_outline_rounded,
                image: personImage,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppGradients.primary,
                      boxShadow: AppShadows.soft,
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                ],
              ),
            ),
            Expanded(
              child: _MiniInputThumbnail(
                thumbKey: const Key('ui03_garment_mini_thumb'),
                label: 'Trang phục',
                icon: Icons.checkroom_rounded,
                image: garmentImage,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniInputThumbnail extends StatelessWidget {
  const _MiniInputThumbnail({
    required this.thumbKey,
    required this.label,
    required this.icon,
    required this.image,
  });

  final Key thumbKey;
  final String label;
  final IconData icon;
  final SelectedDraftImage? image;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      key: thumbKey,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Container(
            width: 48,
            height: 60,
            color: colorScheme.surfaceContainerHighest,
            child: image != null
                ? Image.memory(
                    image!.bytes,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      icon,
                      size: 22,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  )
                : Icon(
                    icon,
                    size: 22,
                    color: colorScheme.onSurfaceVariant,
                  ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ProcessingStepsCard extends StatelessWidget {
  const _ProcessingStepsCard({required this.status});

  final JobStatus status;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isProcessingOrDone =
        status == JobStatus.processing || status == JobStatus.succeeded;
    final isDone = status == JobStatus.succeeded;

    return Card(
      key: const Key('processing_steps_card'),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TimelineStepTile(
              icon: Icons.check_circle_rounded,
              label: '1. Xác thực & tải 2 ảnh lên máy chủ',
              isActive: status == JobStatus.queued,
              isCompleted: isProcessingOrDone,
              showBottomConnector: true,
              isBottomConnectorCompleted: isProcessingOrDone,
            ),
            _TimelineStepTile(
              icon: isDone
                  ? Icons.check_circle_rounded
                  : Icons.auto_awesome_rounded,
              label: '2. AI tổng hợp hình ảnh thử trang phục',
              isActive: status == JobStatus.processing,
              isCompleted: isDone,
              showBottomConnector: true,
              isBottomConnectorCompleted: isDone,
            ),
            _TimelineStepTile(
              icon: isDone
                  ? Icons.check_circle_rounded
                  : Icons.photo_library_outlined,
              label: '3. Lưu ảnh kết quả & sẵn sàng hiển thị',
              isActive: false,
              isCompleted: isDone,
              showBottomConnector: false,
              isBottomConnectorCompleted: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineStepTile extends StatelessWidget {
  const _TimelineStepTile({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.isCompleted,
    required this.showBottomConnector,
    required this.isBottomConnectorCompleted,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final bool isCompleted;
  final bool showBottomConnector;
  final bool isBottomConnectorCompleted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color foregroundColor;
    final Color badgeBgColor;

    if (isCompleted) {
      foregroundColor = AppColors.success;
      badgeBgColor = AppColors.success.withValues(alpha: 0.14);
    } else if (isActive) {
      foregroundColor = colorScheme.primary;
      badgeBgColor = colorScheme.primary.withValues(alpha: 0.14);
    } else {
      foregroundColor = colorScheme.onSurfaceVariant;
      badgeBgColor = colorScheme.surfaceContainerHighest;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: badgeBgColor,
                  border: Border.all(
                    color: (isCompleted || isActive)
                        ? foregroundColor
                        : colorScheme.outlineVariant,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 16, color: foregroundColor),
              ),
              if (showBottomConnector)
                Expanded(
                  child: Container(
                    width: 2,
                    constraints: const BoxConstraints(minHeight: 16),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: isBottomConnectorCompleted
                        ? AppColors.success
                        : colorScheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: showBottomConnector ? AppSpacing.sm : 0,
              ),
              child: AnimatedContainer(
                duration: AppDurations.normal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? colorScheme.primary.withValues(alpha: 0.08)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: isActive
                        ? colorScheme.primary.withValues(alpha: 0.4)
                        : Colors.transparent,
                  ),
                ),
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: foregroundColor,
                    fontWeight: (isActive || isCompleted)
                        ? FontWeight.w600
                        : FontWeight.normal,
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

class _TransientNetworkWarningBanner extends StatelessWidget {
  const _TransientNetworkWarningBanner({
    required this.message,
    required this.consecutiveErrors,
    required this.isFetching,
    required this.onRetryNow,
  });

  final String message;
  final int consecutiveErrors;
  final bool isFetching;
  final VoidCallback onRetryNow;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      key: const Key('processing_network_warning_banner'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.warning.withValues(alpha: 0.2),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.wifi_off_rounded,
                  size: 18,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Kết nối mạng đang chập chờn ($consecutiveErrors lần): $message\n'
                  'Hệ thống vẫn giữ nguyên Job ID và tự động thử kết nối lại.',
                  key: const Key('processing_network_warning_text'),
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              key: const Key('processing_retry_poll_button'),
              onPressed: isFetching ? null : onRetryNow,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Thử kết nối lại ngay'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProcessingFailureView extends StatelessWidget {
  const _ProcessingFailureView({
    required this.jobId,
    required this.statusState,
    required this.onRetryPoll,
    required this.onBackToPreview,
  });

  final String jobId;
  final JobStatusState statusState;
  final VoidCallback onRetryPoll;
  final VoidCallback onBackToPreview;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final errorMessage =
        statusState.effectiveErrorMessage ??
        'Quá trình tạo ảnh thử đồ không thành công. Vui lòng thử lại.';
    final errorCode = statusState.effectiveErrorCode;
    final canRetryStatusCheck =
        statusState.fatalError != null && statusState.job?.isFailed != true;

    return Card(
      key: const Key('processing_error_card'),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colorScheme.error),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.error.withValues(alpha: 0.12),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 38,
                  color: colorScheme.error,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Không thể hoàn tất tạo ảnh thử đồ',
              key: const Key('processing_error_title_text'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.error,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              errorMessage,
              key: const Key('processing_error_message_text'),
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Column(
                children: [
                  if (errorCode != null && errorCode.isNotEmpty) ...[
                    Text(
                      'Mã lỗi: $errorCode',
                      key: const Key('processing_error_code_text'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w600,
                        color: colorScheme.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    'Job ID: $jobId',
                    key: const Key('processing_job_id_text'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            if (canRetryStatusCheck) ...[
              OutlinedButton.icon(
                key: const Key('processing_retry_poll_button'),
                onPressed: statusState.isFetching ? null : onRetryPoll,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Kiểm tra lại trạng thái'),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton.icon(
              key: const Key('processing_back_to_preview_button'),
              onPressed: onBackToPreview,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Thử lại với ảnh đã chọn'),
            ),
          ],
        ),
      ),
    );
  }
}
