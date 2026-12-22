import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/scanner_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/custom_button.dart';
import 'widgets/extracted_field_tile.dart';
import 'widgets/raw_text_accordion.dart';

/// Displays parsed business card fields for offline verification, editing,
/// and 1-tap clipboard copying.
class CardDetailsScreen extends GetView<ScannerController> {
  const CardDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: AppStrings.detailsScreenTitle,
        showBackButton: true,
        onBackPressed: () => Get.back(),
        actions: <Widget>[
          TextButton.icon(
            onPressed: controller.copyAllSummary,
            icon: const Icon(
              Icons.copy_all_rounded,
              size: 17,
              color: AppColors.secondary,
            ),
            label: const Text(
              AppStrings.copyAll,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.secondary,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Obx(() {
                    final card = controller.currentCard.value;
                    final hasFront = card.frontImagePath != null &&
                        card.frontImagePath!.isNotEmpty;
                    final hasBack = card.backImagePath != null &&
                        card.backImagePath!.isNotEmpty;

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          if (hasFront)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                width: 52,
                                height: 34,
                                child: Image.file(
                                  File(card.frontImagePath!),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const ColoredBox(
                                    color: AppColors.surfaceMuted,
                                    child: Icon(
                                      Icons.credit_card_outlined,
                                      size: 18,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (hasBack) ...<Widget>[
                            const SizedBox(width: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                width: 52,
                                height: 34,
                                child: Image.file(
                                  File(card.backImagePath!),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const ColoredBox(
                                    color: AppColors.surfaceMuted,
                                    child: Icon(
                                      Icons.credit_card_outlined,
                                      size: 18,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (hasFront || hasBack) const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  AppStrings.detailsHeaderTitle,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  AppStrings.detailsHeaderSubtitle,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  Obx(() {
                    final card = controller.currentCard.value;
                    if (card.ocrEngineSummary.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.document_scanner_outlined,
                              size: 19, color: AppColors.secondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  card.ocrEngineSummary,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5,
                                  ),
                                ),
                                if (card.ocrReviewFields.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Engines disagree: ${card.ocrReviewFields.join(', ')}. '
                                    'Verify these fields against the original card. '
                                    'Compare both outputs under Raw Scanned Text.',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  Obx(() {
                    final card = controller.currentCard.value;
                    final missing = <String>[
                      if (card.fullName.isEmpty) 'name',
                      if (card.companyName.isEmpty) 'company',
                      if (card.primaryPhone.isEmpty && card.email.isEmpty) 'phone/email',
                    ];
                    final hasContact = card.primaryPhone.isNotEmpty ||
                        card.email.isNotEmpty || card.website.isNotEmpty;
                    if (card.rawText.isNotEmpty && missing.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline, color: AppColors.secondary, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    card.rawText.isEmpty
                                        ? 'No text recognized. Crop closely or retake in good light.'
                                        : !hasContact
                                            ? 'Text was read, but no phone, email, or website was recognized. Crop the card tightly and try again.'
                                            : 'Not detected: ${missing.join(', ')}. Check the original card; not every card contains every field.',
                                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                                  ),
                                  if (!hasContact) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: () => Get.back(),
                                          icon: const Icon(Icons.crop, size: 16),
                                          label: const Text('Crop / retake'),
                                        ),
                                        TextButton(
                                          onPressed: () => showDialog<void>(
                                            context: context,
                                            builder: (dialogContext) => AlertDialog(
                                              title: const Text('Raw scanned text'),
                                              content: SingleChildScrollView(
                                                child: SelectableText(card.rawText.isEmpty
                                                    ? 'No raw text was captured.'
                                                    : card.rawText),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: card.rawText.isEmpty ? null : () =>
                                                      controller.copyField('Raw text', card.rawText),
                                                  child: const Text('Copy'),
                                                ),
                                                TextButton(
                                                  onPressed: () => Navigator.of(dialogContext).pop(),
                                                  child: const Text('Close'),
                                                ),
                                              ],
                                            ),
                                          ),
                                          child: const Text('View OCR text'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  Obx(() {
                    final card = controller.currentCard.value;
                    final title = card.designation.trim();
                    if (title.isEmpty || card.rawText.isEmpty ||
                        card.rawText.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')
                            .contains(title.toLowerCase().replaceAll(RegExp(r'\s+'), ' '))) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'The job title was normalized or edited. Verify it against the original card.',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                      ),
                    );
                  }),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        ExtractedFieldTile(
                          label: AppStrings.fullNameLabel,
                          controller: controller.fullNameController,
                          icon: Icons.person_outline_rounded,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.fullNameLabel,
                            controller.fullNameController.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ExtractedFieldTile(
                          label: AppStrings.designationLabel,
                          controller: controller.designationController,
                          icon: Icons.work_outline_rounded,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.designationLabel,
                            controller.designationController.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ExtractedFieldTile(
                          label: AppStrings.companyLabel,
                          controller: controller.companyNameController,
                          icon: Icons.business_outlined,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.companyLabel,
                            controller.companyNameController.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ExtractedFieldTile(
                          label: AppStrings.primaryPhoneLabel,
                          controller: controller.primaryPhoneController,
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.primaryPhoneLabel,
                            controller.primaryPhoneController.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ExtractedFieldTile(
                          label: AppStrings.secondaryPhoneLabel,
                          controller: controller.secondaryPhoneController,
                          icon: Icons.phone_in_talk_outlined,
                          keyboardType: TextInputType.phone,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.secondaryPhoneLabel,
                            controller.secondaryPhoneController.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ExtractedFieldTile(
                          label: AppStrings.emailLabel,
                          controller: controller.emailController,
                          icon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.emailLabel,
                            controller.emailController.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ExtractedFieldTile(
                          label: AppStrings.websiteLabel,
                          controller: controller.websiteController,
                          icon: Icons.language_rounded,
                          keyboardType: TextInputType.url,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.websiteLabel,
                            controller.websiteController.text,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ExtractedFieldTile(
                          label: AppStrings.addressLabel,
                          controller: controller.addressController,
                          icon: Icons.location_on_outlined,
                          keyboardType: TextInputType.streetAddress,
                          textInputAction: TextInputAction.newline,
                          maxLines: 2,
                          onChanged: (_) =>
                              controller.syncModelFromControllers(),
                          onCopyTap: () => controller.copyField(
                            AppStrings.addressLabel,
                            controller.addressController.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Obx(
                    () => RawTextAccordion(
                      rawText: controller.currentCard.value.rawText,
                      isExpanded: controller.isRawTextExpanded.value,
                      onToggleTap: controller.toggleRawTextExpanded,
                      onCopyRawTap: () => controller.copyField(
                        AppStrings.rawTextTitle,
                        controller.currentCard.value.rawText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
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
                child: CustomButton(
                  label: AppStrings.doneScanNext,
                  icon: Icons.check_circle_outline_rounded,
                  onPressed: controller.doneAndScanNext,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
