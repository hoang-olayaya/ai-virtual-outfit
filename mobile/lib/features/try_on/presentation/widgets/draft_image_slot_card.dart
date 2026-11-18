import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/try_on_draft_controller.dart';

/// Matches `.ios-card` in `01_upload.html` 1:1:
/// - Card header (`Ảnh của bạn` / `Trang phục` + subtle status/remove action)
/// - Center `.photo-well` (`#F2F2F7` when empty with `＋`, soft gradient/image when filled)
/// - Bottom `.ios-btn-row` with 2 equal columns: `Ảnh` | `Camera` (`#7676801F` fill, `#007AFF` text).
class DraftImageSlotCard extends StatelessWidget {
  const DraftImageSlotCard({
    required this.slotKey,
    required this.pickGalleryButtonKey,
    required this.pickCameraButtonKey,
    required this.removeButtonKey,
    required this.previewImageKey,
    required this.icon,
    required this.title,
    required this.emptyTitle,
    required this.subtitle,
    required this.selectedImage,
    required this.isPicking,
    required this.onPickFromGallery,
    required this.onPickFromCamera,
    required this.onRemove,
    this.isPersonSlot = true,
    super.key,
  });

  final Key slotKey;
  final Key pickGalleryButtonKey;
  final Key pickCameraButtonKey;
  final Key removeButtonKey;
  final Key previewImageKey;
  final IconData icon;
  final String title;
  final String emptyTitle;
  final String subtitle;
  final SelectedDraftImage? selectedImage;
  final bool isPicking;
  final VoidCallback onPickFromGallery;
  final VoidCallback onPickFromCamera;
  final VoidCallback onRemove;
  final bool isPersonSlot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isLight = colorScheme.brightness == Brightness.light;
    final hasImage = selectedImage != null;

    return Container(
      key: slotKey,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLight
              ? Colors.black.withValues(alpha: 0.04)
              : AppColors.borderDark,
          width: AppRadius.hairline,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // .card-header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (hasImage)
                SizedBox(
                  width: 22,
                  height: 22,
                  child: IconButton(
                    key: removeButtonKey,
                    padding: EdgeInsets.zero,
                    tooltip: 'Xóa ảnh đã chọn',
                    onPressed: isPicking ? null : onRemove,
                    icon: const Icon(
                      Icons.cancel_rounded,
                      size: 16,
                      color: Color(0x993C3C43),
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isPersonSlot ? '3:4' : '≤10M',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // .photo-well
          if (hasImage)
            _SelectedPhotoWell(
              image: selectedImage!,
              previewImageKey: previewImageKey,
              isPersonSlot: isPersonSlot,
            )
          else
            _EmptyPhotoWell(
              emptyTitle: emptyTitle,
              subtitle: subtitle,
              enabled: !isPicking,
              onTap: onPickFromGallery,
            ),
          const SizedBox(height: 8),
          // .ios-btn-row (2 equal columns: Ảnh | Camera)
          Row(
            children: [
              Expanded(
                child: _IosPillButton(
                  buttonKey: pickGalleryButtonKey,
                  label: 'Ảnh',
                  onPressed: isPicking ? null : onPickFromGallery,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _IosPillButton(
                  buttonKey: pickCameraButtonKey,
                  label: 'Camera',
                  onPressed: isPicking ? null : onPickFromCamera,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IosPillButton extends StatelessWidget {
  const _IosPillButton({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final fill = isLight
        ? AppColors.fillTertiaryLight
        : AppColors.fillTertiaryDark;

    return SizedBox(
      height: 32,
      child: TextButton(
        key: buttonKey,
        style: TextButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(0, 32),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        onPressed: onPressed,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _EmptyPhotoWell extends StatelessWidget {
  const _EmptyPhotoWell({
    required this.emptyTitle,
    required this.subtitle,
    required this.enabled,
    required this.onTap,
  });

  final String emptyTitle;
  final String subtitle;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLight = scheme.brightness == Brightness.light;

    return Material(
      color: isLight ? AppColors.canvasLight : scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: const Key('ui02_empty_dropzone'),
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: Container(
          height: 165,
          padding: const EdgeInsets.all(8),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '＋',
                style: TextStyle(
                  fontSize: 26,
                  height: 1.0,
                  fontWeight: FontWeight.w400,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                emptyTitle,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: scheme.onSurface,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedPhotoWell extends StatelessWidget {
  const _SelectedPhotoWell({
    required this.image,
    required this.previewImageKey,
    required this.isPersonSlot,
  });

  final SelectedDraftImage image;
  final Key previewImageKey;
  final bool isPersonSlot;

  @override
  Widget build(BuildContext context) {
    final gradientColors = isPersonSlot
        ? const [Color(0xFFE5F1FF), Color(0xFFD6E8FF)]
        : const [Color(0xFFF5E8FF), Color(0xFFEBD4FF)];
    final titleColor = isPersonSlot
        ? const Color(0xFF0040DD)
        : const Color(0xFF5E2B97);

    return Container(
      height: 165,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            image.bytes,
            key: previewImageKey,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => const Center(
              child: Icon(Icons.broken_image_outlined, size: 28),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    image.fileName,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: titleColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${image.formattedSize} • Hợp lệ',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0x993C3C43),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

/// Apple iOS Action Sheet style modal helper to choose between Gallery and Camera.
Future<ImageSource?> showImageSourceSheet(
  BuildContext context, {
  required String title,
}) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Text(
                  title,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const Divider(height: 1, thickness: AppRadius.hairline),
              ListTile(
                key: const Key('sheet_pick_gallery_option'),
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.12),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Chọn từ Thư viện ảnh',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Sử dụng ảnh JPEG, PNG hoặc WebP có sẵn'),
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
              ),
              ListTile(
                key: const Key('sheet_pick_camera_option'),
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.12),
                  ),
                  child: const Icon(
                    Icons.photo_camera_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Chụp ảnh bằng Camera',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Chụp trực tiếp bằng máy ảnh thiết bị'),
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
              ),
            ],
          ),
        ),
      );
    },
  );
}
