import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_strings.dart';
import '../core/services/ocr_service.dart';
import '../models/business_card_model.dart';
import '../routes/app_routes.dart';
import '../screens/scanner/card_crop_editor.dart';

/// Coordinates front/back card scanning, on-device OCR extraction, and
/// review/editing of extracted contact fields.
class ScannerController extends GetxController {
  ScannerController({OcrService? ocrService})
      : _ocrService = ocrService ?? Get.find<OcrService>();

  final OcrService _ocrService;

  final RxnString frontImagePath = RxnString();
  final RxnString backImagePath = RxnString();
  final RxnString frontQualityHint = RxnString();
  final RxnString backQualityHint = RxnString();
  final RxBool isScanning = false.obs;
  final RxBool isProcessingOcr = false.obs;
  final RxBool isRawTextExpanded = false.obs;
  final RxString processingMessage = AppStrings.processingCard.obs;
  bool get isBusy => isScanning.value || isProcessingOcr.value;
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
    if (isBusy) return;
    isScanning.value = true;
    try {
      final source = await _chooseCaptureSource(isFront);
      if (source == null || isClosed) return;
      final capturedPath = await _ocrService.scanCardSide(source: source);
      if (isClosed) return;
      if (capturedPath == null) {
        _showToast(AppStrings.scanCancelledMessage);
        return;
      }

      // A gallery image may be an entire screenshot rather than the card.
      // Let the user remove headers, borders and surrounding screen content.
      final path = source == CardCaptureSource.autoCrop
          ? capturedPath
          : await _reviewCrop(capturedPath);
      if (isClosed) return;
      final hint = await _ocrService.inspectCapture(path);
      if (isClosed) return;
      if (isFront) {
        frontImagePath.value = path;
        frontQualityHint.value = hint;
      } else {
        backImagePath.value = path;
        backQualityHint.value = hint;
      }
      _showToast('Card captured. Check that all text is visible.');
    } catch (error) {
      debugPrint('Card capture failed: ${error.runtimeType}');
      _showToast(AppStrings.scanFailedMessage, isError: true);
    } finally {
      isScanning.value = false;
    }
  }

  Future<String> _reviewCrop(String original) async {
    if (Get.testMode || isClosed) return original;
    final selection = await Get.dialog<Rect>(
      Dialog.fullscreen(child: CardCropEditor(imagePath: original)),
      barrierDismissible: false,
    );
    if (selection == null || selection == const Rect.fromLTRB(0, 0, 1, 1) || isClosed) {
      return original;
    }
    try {
      return await _ocrService.cropCapture(
        original, left: selection.left, top: selection.top,
        right: selection.right, bottom: selection.bottom,
      ) ?? original;
    } catch (error) {
      debugPrint('Card crop failed: ${error.runtimeType}');
      _showToast('Crop unavailable. The original image was kept.', isError: true);
      return original;
    }
  }

  Future<void> cropFrontSide() => _cropSide(isFront: true);

  Future<void> cropBackSide() => _cropSide(isFront: false);

  Future<void> _cropSide({required bool isFront}) async {
    if (isBusy) return;
    final original = isFront ? frontImagePath.value : backImagePath.value;
    if (original == null || original.isEmpty) return;
    isScanning.value = true;
    try {
      final path = await _reviewCrop(original);
      if (isClosed || path == original) return;
      final hint = await _ocrService.inspectCapture(path);
      if (isClosed) return;
      if (isFront) {
        frontImagePath.value = path;
        frontQualityHint.value = hint;
      } else {
        backImagePath.value = path;
        backQualityHint.value = hint;
      }
      _showToast('Card cropped. Check the full text before extracting.');
    } catch (error) {
      debugPrint('Card crop failed: ${error.runtimeType}');
      _showToast('Crop unavailable. The original image was kept.', isError: true);
    } finally {
      isScanning.value = false;
    }
  }

  Future<CardCaptureSource?> _chooseCaptureSource(bool isFront) {
    return Get.bottomSheet<CardCaptureSource>(
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isFront ? 'Capture front side' : 'Capture back side',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text('Use a flat surface, even light, and keep every edge in frame.'),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.document_scanner_outlined),
                title: const Text('Auto-crop scanner'),
                subtitle: const Text('Recommended · adjust the crop before confirming'),
                onTap: () => Get.back(result: CardCaptureSource.autoCrop),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                subtitle: const Text('Use if automatic edge detection fails'),
                onTap: () => Get.back(result: CardCaptureSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                subtitle: const Text('Best with a sharp, tightly cropped photo'),
                onTap: () => Get.back(result: CardCaptureSource.gallery),
              ),
            ],
          ),
        ),
      ),
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    );
  }

  @override
  void onReady() {
    super.onReady();
    _recoverImage();
  }

  Future<void> _recoverImage() async {
    if (isBusy || Get.testMode) return;
    isScanning.value = true;
    try {
      final recovered = await _ocrService.recoverLostImage();
      if (!isClosed && recovered != null && !hasFrontImage) {
        frontImagePath.value = recovered;
        _showToast('Recovered a photo. Confirm the front side or retake it.');
      }
    } catch (error) {
      debugPrint('Could not recover a selected image: ${error.runtimeType}');
    } finally {
      isScanning.value = false;
    }
  }

  void removeBackSide() {
    if (isBusy) return;
    backImagePath.value = null;
    backQualityHint.value = null;
  }

  Future<void> clearCurrentScan() async {
    if (isBusy) return;
    isScanning.value = true;
    try {
      frontImagePath.value = null;
      backImagePath.value = null;
      frontQualityHint.value = null;
      backQualityHint.value = null;
      isRawTextExpanded.value = false;
      currentCard.value = const BusinessCardModel();
      _clearFormControllers();
      await _ocrService.cleanScannerCache();
    } finally {
      isScanning.value = false;
    }
  }

  Future<void> extractAndOpenDetails() async {
    final frontPath = frontImagePath.value;
    if (frontPath == null || frontPath.isEmpty) {
      _showToast(AppStrings.scanFrontFirstError, isError: true);
      return;
    }

    if (isBusy) return;
    processingMessage.value = AppStrings.processingCard;
    isProcessingOcr.value = true;

    try {
      final extracted = await _ocrService.processCardImages(
        frontImagePath: frontPath,
        backImagePath: backImagePath.value,
        onProgress: (message) {
          if (!isClosed) processingMessage.value = message;
        },
      );
      if (isClosed) return;

      currentCard.value = extracted;
      isRawTextExpanded.value = !extracted.hasAnyStructuredField;
      _populateFormControllers(extracted);

      if (extracted.rawText.isEmpty) {
        _showToast(AppStrings.noTextDetectedMessage);
      }

      Get.toNamed(AppRoutes.cardDetails);
    } catch (error) {
      debugPrint('Contact extraction failed: ${error.runtimeType}');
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
    if (isBusy) return;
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
