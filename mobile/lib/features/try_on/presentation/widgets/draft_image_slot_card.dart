import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/fashion_badge.dart';
import '../../application/try_on_draft_controller.dart';

/// Reusable card widget displaying either an empty image selection slot or the
/// currently selected draft image preview with Replace / Remove controls.
class DraftImageSlotCard extends StatelessWidget {
  const DraftImageSlotCard({
    required this.slotKey,
    required this.pickGalleryButtonKey,
    required this.pickCameraButtonKey,
    required this.removeButtonKey,
    required this.previewImageKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selectedImage,
    required this.isPicking,
    required this.onPickFromGallery,
    required this.onPickFromCamera,
    required this.onRemove,
    super.key,
  });

  final Key slotKey;
  final Key pickGalleryButtonKey;
  final Key pickCameraButtonKey;
  final Key removeButtonKey;
  final Key previewImageKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final SelectedDraftImage? selectedImage;
  final bool isPicking;
  final VoidCallback onPickFromGallery;
  final VoidCallback onPickFromCamera;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasImage = selectedImage != null;

    return Card(
      key: slotKey,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: hasImage ? colorScheme.primary : colorScheme.outlineVariant,
          width: hasImage ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: hasImage
                      ? colorScheme.primary
                      : colorScheme.primaryContainer,
                  child: Icon(
                    hasImage ? Icons.check_rounded : icon,
                    color: hasImage
                        ? colorScheme.onPrimary
                        : colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (hasImage)
                            const FashionBadge(
                              label: 'Đã chọn',
                              color: AppColors.success,
                              icon: Icons.check_circle_rounded,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasImage
                            ? '${selectedImage!.fileName} (${selectedImage!.formattedSize})'
                            : subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (hasImage)
              _SelectedPreview(
                image: selectedImage!,
                previewImageKey: previewImageKey,
                removeButtonKey: removeButtonKey,
                isPicking: isPicking,
                onRemove: onRemove,
              )
            else
              _EmptyDropzone(
                icon: icon,
                enabled: !isPicking,
                onTap: onPickFromGallery,
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: pickGalleryButtonKey,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: isPicking ? null : onPickFromGallery,
                  icon: isPicking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          hasImage
                              ? Icons.swap_horiz_rounded
                              : Icons.photo_library_outlined,
                        ),
                  label: Text(
                    hasImage ? 'Đổi ảnh từ Thư viện' : 'Chọn từ Thư viện',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                OutlinedButton.icon(
                  key: pickCameraButtonKey,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: isPicking ? null : onPickFromCamera,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(
                    hasImage ? 'Chụp lại' : 'Chụp ảnh mới',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyDropzone extends StatelessWidget {
  const _EmptyDropzone({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        key: const Key('ui02_empty_dropzone'),
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: enabled ? onTap : null,
        child: Container(
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, size: 20, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: 10),
              Text(
                'Chạm để chọn ảnh',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedPreview extends StatelessWidget {
  const _SelectedPreview({
    required this.image,
    required this.previewImageKey,
    required this.removeButtonKey,
    required this.isPicking,
    required this.onRemove,
  });

  final SelectedDraftImage image;
  final Key previewImageKey;
  final Key removeButtonKey;
  final bool isPicking;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 260),
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Container(
                  color: colorScheme.surfaceContainerHighest,
                  child: Image.memory(
                    image.bytes,
                    key: previewImageKey,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            size: 36,
                            color: colorScheme.error,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Không thể hiển thị bản xem trước ảnh',
                            style: Theme.of(context).textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton.filledTonal(
                  key: removeButtonKey,
                  tooltip: 'Xóa ảnh đã chọn',
                  visualDensity: VisualDensity.compact,
                  onPressed: isPicking ? null : onRemove,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal bottom sheet helper to let the user choose between Gallery and Camera.
Future<ImageSource?> showImageSourceSheet(
  BuildContext context, {
  required String title,
}) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final scheme = Theme.of(sheetContext).colorScheme;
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
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ListTile(
                key: const Key('sheet_pick_gallery_option'),
                leading: CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.photo_library_outlined,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                title: const Text('Chọn từ Thư viện ảnh'),
                subtitle: const Text('Sử dụng ảnh JPEG, PNG hoặc WebP có sẵn'),
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
              ),
              ListTile(
                key: const Key('sheet_pick_camera_option'),
                leading: CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.photo_camera_outlined,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                title: const Text('Chụp ảnh bằng Camera'),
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
