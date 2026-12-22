import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/scanner_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/custom_loader.dart';
import 'widgets/card_side_tile.dart';
import 'widgets/scan_bottom_bar.dart';

/// Front & Back business card scanner screen backed by native edge-detection
/// cropping and on-device OCR.
class ScanCardScreen extends GetView<ScannerController> {
  const ScanCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();

    return Obx(() => PopScope(
      canPop: !controller.isBusy,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomAppBar(
          title: AppStrings.scanScreenTitle,
          subtitle: authController.currentUserIdentifier.value,
          actions: <Widget>[
            Obx(() => IconButton(
              onPressed: controller.isBusy ? null : () async {
                await controller.clearCurrentScan();
                authController.signOut();
              },
              icon: const Icon(
                Icons.logout_rounded,
                size: 20,
                color: AppColors.textSecondary,
              ),
              tooltip: AppStrings.signOut,
            )),
          ],
        ),
        body: Stack(
          children: <Widget>[
            Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Row(
                            children: <Widget>[
                              Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: AppColors.secondary,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppStrings.scanInstructions,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Obx(
                          () => CardSideTile(
                            title: AppStrings.frontSideTitle,
                            badgeLabel: AppStrings.frontSideRequired,
                            emptyLabel: AppStrings.tapToScanFront,
                            isRequired: true,
                            imagePath: controller.frontImagePath.value,
                            qualityHint: controller.frontQualityHint.value,
                            isDisabled: controller.isScanning.value ||
                                controller.isProcessingOcr.value,
                            onScanTap: controller.scanFrontSide,
                            onCropTap: controller.cropFrontSide,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Obx(
                          () => CardSideTile(
                            title: AppStrings.backSideTitle,
                            badgeLabel: AppStrings.backSideOptional,
                            emptyLabel: AppStrings.tapToScanBack,
                            isRequired: false,
                            imagePath: controller.backImagePath.value,
                            qualityHint: controller.backQualityHint.value,
                            isDisabled: controller.isScanning.value ||
                                controller.isProcessingOcr.value,
                            onScanTap: controller.scanBackSide,
                            onCropTap: controller.cropBackSide,
                            onRemoveTap: controller.removeBackSide,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Obx(
                  () => ScanBottomBar(
                    hasAnyImage:
                        controller.hasFrontImage || controller.hasBackImage,
                    canExtract: controller.canExtract,
                    isProcessing: controller.isProcessingOcr.value,
                    isBusy: controller.isBusy,
                    onClearTap: controller.clearCurrentScan,
                    onExtractTap: controller.extractAndOpenDetails,
                  ),
                ),
              ],
            ),
            Obx(
              () => controller.isProcessingOcr.value
                  ? Positioned.fill(
                      child: CustomLoader(message: controller.processingMessage.value),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    ));
  }
}
