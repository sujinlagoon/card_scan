import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_strings.dart';
import '../core/services/ocr_service.dart';
import '../models/business_card_model.dart';
import '../routes/app_routes.dart';

/// Coordinates front/back card scanning, on-device OCR extraction, and
/// review/editing of extracted contact fields.
class ScannerController extends GetxController {
  ScannerController({OcrService? ocrService})
      : _ocrService = ocrService ?? Get.find<OcrService>();

  final OcrService _ocrService;

  final RxnString frontImagePath = RxnString();
  final RxnString backImagePath = RxnString();
  final RxBool isScanning = false.obs;
  final RxBool isProcessingOcr = false.obs;
  final RxBool isRawTextExpanded = false.obs;
  final Rx<BusinessCardModel> currentCard = const BusinessCardModel().obs;

  // Editable form controllers for CardDetailsScreen
  final TextEditingController fullNameController = TextEditingController();
  final TextEditingController designationController = TextEditingController();
  final TextEditingController companyNameController = TextEditingController();
  final TextEditingController primaryPhoneController = TextEditingController();
  final TextEditingController secondaryPhoneController =
      TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController websiteController = TextEditingController();
  final TextEditingController addressController = TextEditingController();

  bool get hasFrontImage =>
      frontImagePath.value != null && frontImagePath.value!.isNotEmpty;

  bool get hasBackImage =>
      backImagePath.value != null && backImagePath.value!.isNotEmpty;

  bool get canExtract =>
      hasFrontImage && !isScanning.value && !isProcessingOcr.value;

  Future<void> scanFrontSide() async {
    await _scanSide(isFront: true);
  }

  Future<void> scanBackSide() async {
    await _scanSide(isFront: false);
  }

  Future<void> _scanSide({required bool isFront}) async {
    if (isScanning.value || isProcessingOcr.value) return;

    isScanning.value = true;
    try {
      final path = await _ocrService.scanCardSide();
      if (path == null) {
        _showToast(AppStrings.scanCancelledMessage);
        return;
      }

      if (isFront) {
        frontImagePath.value = path;
      } else {
        backImagePath.value = path;
      }
    } catch (_) {
      _showToast(AppStrings.scanFailedMessage, isError: true);
    } finally {
      isScanning.value = false;
    }
  }

  void removeBackSide() {
    backImagePath.value = null;
  }

  Future<void> clearCurrentScan() async {
    frontImagePath.value = null;
    backImagePath.value = null;
    isRawTextExpanded.value = false;
    currentCard.value = const BusinessCardModel();
    _clearFormControllers();
    await _ocrService.cleanScannerCache();
  }

  Future<void> extractAndOpenDetails() async {
    final frontPath = frontImagePath.value;
    if (frontPath == null || frontPath.isEmpty) {
      _showToast(AppStrings.scanFrontFirstError, isError: true);
      return;
    }

    if (isProcessingOcr.value) return;
    isProcessingOcr.value = true;

    try {
      final extracted = await _ocrService.processCardImages(
        frontImagePath: frontPath,
        backImagePath: backImagePath.value,
      );

      currentCard.value = extracted;
      isRawTextExpanded.value = false;
      _populateFormControllers(extracted);

      if (extracted.rawText.isEmpty) {
        _showToast(AppStrings.noTextDetectedMessage);
      }

      Get.toNamed(AppRoutes.cardDetails);
    } catch (_) {
      _showToast(AppStrings.ocrFailedMessage, isError: true);
    } finally {
      isProcessingOcr.value = false;
    }
  }

  void toggleRawTextExpanded() {
    isRawTextExpanded.toggle();
  }

  void syncModelFromControllers() {
    currentCard.value = currentCard.value.copyWith(
      fullName: fullNameController.text.trim(),
      designation: designationController.text.trim(),
      companyName: companyNameController.text.trim(),
      primaryPhone: primaryPhoneController.text.trim(),
      secondaryPhone: secondaryPhoneController.text.trim(),
      email: emailController.text.trim(),
      website: websiteController.text.trim(),
      address: addressController.text.trim(),
    );
  }

  Future<void> copyField(String label, String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _showToast(AppStrings.nothingToCopy);
      return;
    }

    await Clipboard.setData(ClipboardData(text: trimmed));
    _showToast('$label ${AppStrings.copiedSuffix}');
  }

  Future<void> copyAllSummary() async {
    syncModelFromControllers();
    final summary = currentCard.value.toFormattedSummary();
    if (summary.isEmpty) {
      _showToast(AppStrings.nothingToCopy);
      return;
    }

    await Clipboard.setData(ClipboardData(text: summary));
    _showToast('Contact summary ${AppStrings.copiedSuffix}');
  }

  Future<void> doneAndScanNext() async {
    await clearCurrentScan();
    if (Get.currentRoute == AppRoutes.cardDetails) {
      Get.back();
    } else {
      Get.offNamed(AppRoutes.scanCard);
    }
  }

  void _populateFormControllers(BusinessCardModel card) {
    fullNameController.text = card.fullName;
    designationController.text = card.designation;
    companyNameController.text = card.companyName;
    primaryPhoneController.text = card.primaryPhone;
    secondaryPhoneController.text = card.secondaryPhone;
    emailController.text = card.email;
    websiteController.text = card.website;
    addressController.text = card.address;
  }

  void _clearFormControllers() {
    fullNameController.clear();
    designationController.clear();
    companyNameController.clear();
    primaryPhoneController.clear();
    secondaryPhoneController.clear();
    emailController.clear();
    websiteController.clear();
    addressController.clear();
  }

  void _showToast(String message, {bool isError = false}) {
    if (Get.testMode || Get.context == null) return;
    Get.rawSnackbar(
      messageText: Text(
        message,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      backgroundColor: isError ? AppColors.error : AppColors.primary,
      borderRadius: 8,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
      animationDuration: const Duration(milliseconds: 180),
    );
  }

  @override
  void onClose() {
    fullNameController.dispose();
    designationController.dispose();
    companyNameController.dispose();
    primaryPhoneController.dispose();
    secondaryPhoneController.dispose();
    emailController.dispose();
    websiteController.dispose();
    addressController.dispose();
    super.onClose();
  }
}
