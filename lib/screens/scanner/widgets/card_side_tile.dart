import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';

/// Compact card slot displaying either a scan trigger or a cropped card preview
/// with a Retake (and optional Remove) control.
class CardSideTile extends StatelessWidget {
  const CardSideTile({
    super.key,
    required this.title,
    required this.badgeLabel,
    required this.emptyLabel,
    required this.isRequired,
    required this.imagePath,
    required this.onScanTap,
    this.onRemoveTap,
    this.onCropTap,
    this.qualityHint,
    this.isDisabled = false,
  });

  final String title;
  final String badgeLabel;
  final String emptyLabel;
  final bool isRequired;
  final String? imagePath;
  final VoidCallback onScanTap;
  final VoidCallback? onRemoveTap;
  final VoidCallback? onCropTap;
  final bool isDisabled;
  final String? qualityHint;

  @override
  Widget build(BuildContext context) {
    final hasImage = imagePath != null && imagePath!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasImage ? AppColors.secondaryBorder : AppColors.border,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: hasImage
                      ? AppColors.successSurface
                      : (isRequired
                          ? AppColors.secondarySurface
                          : AppColors.surfaceMuted),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: hasImage
                        ? AppColors.success.withValues(alpha: 0.3)
                        : (isRequired
                            ? AppColors.secondaryBorder
                            : AppColors.border),
                  ),
                ),
                child: Text(
                  hasImage ? AppStrings.captured : badgeLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: hasImage
                        ? AppColors.success
                        : (isRequired
                            ? AppColors.secondary
                            : AppColors.textMuted),
                  ),
                ),
              ),
              const Spacer(),
              if (hasImage)
                InkWell(
                  onTap: isDisabled ? null : onScanTap,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.refresh_rounded,
                          size: 13.5,
                          color: AppColors.textPrimary,
                        ),
                        SizedBox(width: 4),
                        Text(
                          AppStrings.retake,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (hasImage && onRemoveTap != null) ...<Widget>[
                const SizedBox(width: 6),
                InkWell(
                  onTap: isDisabled ? null : onRemoveTap,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.errorSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (hasImage && qualityHint != null) ...[
            const SizedBox(height: 8),
            Text(
              qualityHint!,
              style: const TextStyle(fontSize: 11.5, color: AppColors.warning),
            ),
          ],
          const SizedBox(height: 10),
          if (hasImage)
            InkWell(
              onTap: isDisabled ? null : () => showDialog<void>(
                context: context,
                builder: (context) => Dialog(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Confirm all card text is visible'),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: MediaQuery.sizeOf(context).height * 0.42,
                          child: InteractiveViewer(
                            maxScale: 5,
                            child: Image.file(File(imagePath!), fit: BoxFit.contain),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              borderRadius: BorderRadius.circular(8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 144,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Image.file(
                    File(imagePath!),
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 28,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            InkWell(
              onTap: isDisabled ? null : onScanTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 118,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Icon(
                        Icons.document_scanner_outlined,
                        size: 18,
                        color: isRequired
                            ? AppColors.secondary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      emptyLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      AppStrings.autoCropHint,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (hasImage && onCropTap != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: isDisabled ? null : onCropTap,
                icon: const Icon(Icons.crop, size: 17),
                label: const Text('Crop card'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
