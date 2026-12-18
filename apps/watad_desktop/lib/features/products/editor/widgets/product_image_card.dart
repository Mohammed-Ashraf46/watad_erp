import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

/// Universal product image picker & safe preview supporting all image extensions.
class ProductImageCard extends StatelessWidget {
  const ProductImageCard({
    super.key,
    required this.imagePath,
    required this.onChanged,
  });

  final String? imagePath;
  final ValueChanged<String?> onChanged;

  static const _rasterExts = {
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'bmp',
    'ico',
  };

  static const _allowedExts = [
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'bmp',
    'ico',
    'tif',
    'tiff',
    'svg',
    'avif',
    'heic',
    'heif',
    'jfif',
    'raw',
    'psd',
  ];

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _allowedExts,
    );
    final path = result?.files.singleOrNull?.path;
    if (path != null && path.isNotEmpty) {
      onChanged(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: imagePath == null || imagePath!.isEmpty
          ? Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.borderStrong, width: 1),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: Icon(
                    Icons.image_outlined,
                    size: 24,
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('صورة الصنف', style: textTheme.labelMedium),
                      const SizedBox(height: 2),
                      Text(
                        'يدعم كافة صيغ الصور (PNG, JPG, WEBP, SVG, AVIF, TIFF...)',
                        style: textTheme.labelSmall
                            ?.copyWith(color: colors.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.upload_file_outlined, size: 16),
                  label: const Text('اختيار صورة'),
                ),
              ],
            )
          : _buildPreview(context, imagePath!),
    );
  }

  Widget _buildPreview(BuildContext context, String path) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final file = File(path);
    final fileName = path.split(Platform.pathSeparator).last;
    final dotIdx = fileName.lastIndexOf('.');
    final ext = dotIdx >= 0 ? fileName.substring(dotIdx + 1).toLowerCase() : '';
    final isNativeRaster = _rasterExts.contains(ext);
    final exists = file.existsSync();
    final sizeKb = exists ? (file.lengthSync() / 1024).toStringAsFixed(1) : null;

    return Row(
      children: [
        Container(
          width: 68,
          height: 68,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.borderStrong, width: 1),
            borderRadius: BorderRadius.circular(spacing.borderRadius),
          ),
          child: isNativeRaster && exists
              ? Image.file(
                  file,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      _FallbackExtTile(ext: ext, colors: colors),
                )
              : _FallbackExtTile(ext: ext, colors: colors),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.blue.tintBg,
                      border: Border.all(
                        color: colors.blue.tintBorder,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      ext.isEmpty ? 'FILE' : ext.toUpperCase(),
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colors.blue.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (sizeKb != null)
                    Text(
                      '$sizeKb KB',
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(color: colors.textMuted),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: _pickImage,
          child: const Text('تغيير'),
        ),
        const SizedBox(width: 6),
        IconButton(
          onPressed: () => onChanged(null),
          tooltip: 'حذف الصورة',
          icon: Icon(Icons.delete_outline, size: 17, color: colors.rose.primary),
        ),
      ],
    );
  }
}

class _FallbackExtTile extends StatelessWidget {
  const _FallbackExtTile({
    required this.ext,
    required this.colors,
  });

  final String ext;
  final WatadColors colors;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.insert_drive_file_outlined, size: 20, color: colors.indigo.primary),
          const SizedBox(height: 2),
          Text(
            ext.isEmpty ? 'IMG' : ext.toUpperCase(),
            style: context.tabularStyle(
              Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: colors.indigo.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
