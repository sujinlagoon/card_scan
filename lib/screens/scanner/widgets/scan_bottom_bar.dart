import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../widgets/custom_button.dart';

/// Docked bottom action bar for triggering OCR extraction or clearing scans.
class ScanBottomBar extends StatelessWidget {
  const ScanBottomBar({
    super.key,
    required this.hasAnyImage,
    required this.canExtract,
    required this.isProcessing,
    required this.isBusy,
    required this.onClearTap,
    required this.onExtractTap,
  });

  final bool hasAnyImage;
  final bool canExtract;
  final bool isProcessing;
  final bool isBusy;
  final VoidCallback onClearTap;
  final VoidCallback onExtractTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: <Widget>[
              if (hasAnyImage) ...<Widget>[
                SizedBox(
                  width: 92,
                  child: CustomButton(
                    label: AppStrings.resetScan,
                    variant: CustomButtonVariant.outlined,
                    onPressed: isBusy ? null : onClearTap,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: CustomButton(
                  label: AppStrings.extractDetails,
                  icon: Icons.text_snippet_outlined,
                  variant: CustomButtonVariant.secondary,
                  isLoading: isProcessing,
                  onPressed: canExtract ? onExtractTap : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
