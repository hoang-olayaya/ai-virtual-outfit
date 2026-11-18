import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Choice returned by the Apple iOS Try-Again Action Sheet (`D02` / `C10`).
enum IosTryAgainAction {
  keepPersonImage,
  resetBothImages,
}

/// Shows a native-styled iOS Action Sheet (`UIAlertController.actionSheet`)
/// allowing the user to keep their person photo or reset both photos (`D02`).
Future<IosTryAgainAction?> showIosTryAgainActionSheet(BuildContext context) {
  return showCupertinoModalPopup<IosTryAgainAction>(
    context: context,
    builder: (sheetContext) => CupertinoActionSheet(
      key: const Key('ios_try_again_action_sheet'),
      title: const Text(
        'Thử bộ trang phục khác',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      message: const Text(
        'Bạn muốn giữ lại ảnh cá nhân hiện tại để thử nhanh món đồ mới hay chọn lại từ đầu?',
      ),
      actions: [
        CupertinoActionSheetAction(
          key: const Key('sheet_try_again_keep_person_action'),
          isDefaultAction: true,
          onPressed: () =>
              Navigator.of(sheetContext).pop(IosTryAgainAction.keepPersonImage),
          child: const Text(
            'Giữ ảnh của bạn & đổi trang phục',
            style: TextStyle(color: AppColors.primary, fontSize: 17),
          ),
        ),
        CupertinoActionSheetAction(
          key: const Key('sheet_try_again_reset_both_action'),
          isDestructiveAction: true,
          onPressed: () =>
              Navigator.of(sheetContext).pop(IosTryAgainAction.resetBothImages),
          child: const Text(
            'Chọn mới cả 2 ảnh',
            style: TextStyle(color: AppColors.danger, fontSize: 17),
          ),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        key: const Key('sheet_try_again_cancel_action'),
        onPressed: () => Navigator.of(sheetContext).pop(),
        child: const Text(
          'Hủy',
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
            fontSize: 17,
          ),
        ),
      ),
    ),
  );
}

/// Shows an Apple iOS-styled Alert Confirmation Dialog (`270px` style) for deleting
/// a saved try-on result while preserving all test contract keys (`C12` / `FR-14`).
Future<bool?> showIosDeleteConfirmDialog(
  BuildContext context, {
  required String titleText,
  required String contentText,
}) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      final isLight = scheme.brightness == Brightness.light;
      final dividerColor =
          isLight ? AppColors.borderLight : AppColors.borderDark;

      return Dialog(
        key: const Key('history_delete_confirm_dialog'),
        elevation: 0,
        backgroundColor: scheme.surface.withValues(alpha: 0.96),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titleText,
                      style: Theme.of(dialogContext).textTheme.titleMedium
                          ?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.4,
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      contentText,
                      style: Theme.of(dialogContext).textTheme.bodySmall
                          ?.copyWith(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              Container(height: AppRadius.hairline, color: dividerColor),
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        key: const Key('history_delete_cancel_button'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: const RoundedRectangleBorder(),
                        ),
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: const Text(
                          'Hủy',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    Container(width: AppRadius.hairline, color: dividerColor),
                    Expanded(
                      child: FilledButton(
                        key: const Key('history_delete_confirm_button'),
                        style: FilledButton.styleFrom(
                          elevation: 0,
                          minimumSize: const Size(0, 44),
                          backgroundColor: Colors.transparent,
                          foregroundColor: AppColors.danger,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: const RoundedRectangleBorder(),
                        ),
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: const Text(
                          'Xóa kết quả',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
