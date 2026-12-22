import 'dart:io';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/business_card_model.dart';
import 'business_card_parser.dart';
import 'card_image_preprocessor.dart';
import 'ocr_text_recovery.dart';

enum CardCaptureSource { autoCrop, camera, gallery }

/// Offline document scanner and OCR. Every OCR candidate comes from actual
/// recognized text; no cloud calls or inferred contact details.
class OcrService {
  final _parser = BusinessCardParser();
  final _recovery = OcrTextRecovery();
  final _picker = ImagePicker();
  Directory? _importDirectory;

  /// The native scanner is preferred for edge detection and perspective
  /// correction. Camera and gallery bypass the native document UI when it
  /// is unavailable or its automatic crop cuts off a small business card.
  Future<String?> scanCardSide({CardCaptureSource source = CardCaptureSource.autoCrop}) async {
    if (source != CardCaptureSource.autoCrop) {
      final picked = await _picker.pickImage(
        source: source == CardCaptureSource.camera ? ImageSource.camera : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (picked == null) return null;
      return _copyImportedFile(picked);
    }
    final result = await CunningDocumentScanner.scanDocuments(
      noOfPages: 1,
      scannerSource: ScannerSource.cameraAndGallery,
      output: ScanOutput.images,
      androidScannerMode: AndroidScannerMode.full,
      iosScannerOptions: IosScannerOptions(
        imageFormat: IosImageFormat.jpg,
        jpgCompressionQuality: 0.98,
      ),
    );
    if (result == null || result.images.isEmpty) return null;
    final path = result.images.first;
    if (!await File(path).exists() || await File(path).length() == 0) {
      throw const FileSystemException('Scanner did not return a usable image');
    }
    return path;
  }

  Future<String> _copyImportedFile(XFile picked) async {
    final dir = _importDirectory ??= await Directory.systemTemp.createTemp('cardvault_import_');
    final name = picked.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final target = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}_$name';
    await picked.saveTo(target);
    if (await File(target).length() == 0) {
      throw const FileSystemException('Selected image is empty');
    }
    return target;
  }

  /// Android may kill the app while external camera/gallery activity is open.
  /// Recover any pending picker result so the user can review it again.
  Future<String?> recoverLostImage() async {
    if (!Platform.isAndroid) return null;
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) return null;
    final files = response.files;
    if (files != null && files.isNotEmpty) return _copyImportedFile(files.first);
    final error = response.exception;
    if (error != null) throw error;
    return null;
  }

  Future<String?> inspectCapture(String path) async {
    try {
      return await compute(inspectCardImage, path);
    } catch (_) {
      // Quality checking is advisory; never fail the scan on this basis.
      return null;
    }
  }

  Future<String?> cropCapture(String path, {
    required double left, required double top,
    required double right, required double bottom,
  }) async {
    final dir = _importDirectory ??= await Directory.systemTemp.createTemp('cardvault_import_');
    return compute(cropCardImage, <String, Object>{
      'source': path,
      'target': '${dir.path}/crop_${DateTime.now().microsecondsSinceEpoch}.jpg',
      'left': left, 'top': top, 'right': right, 'bottom': bottom,
    });
  }

  Future<void> cleanScannerCache() async {
    try {
      await CunningDocumentScanner.cleanCache();
    } catch (_) {
      debugPrint('Card scanner cache cleanup was unavailable.');
    }
    final dir = _importDirectory;
    _importDirectory = null;
    if (dir != null) {
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
      } catch (_) {
        debugPrint('Imported card cache cleanup was unavailable.');
      }
    }
  }

  Future<BusinessCardModel> processCardImages({
    required String frontImagePath,
    String? backImagePath,
    void Function(String message)? onProgress,
  }) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    Directory? work;
    try {
      work = await Directory.systemTemp.createTemp('cardvault_ocr_');
      final front = await _recognizeSide(recognizer, work, frontImagePath, 'front', onProgress);
      final back = backImagePath == null || backImagePath.trim().isEmpty
          ? <String>['']
          : await _recognizeSide(recognizer, work, backImagePath, 'back', onProgress);
      onProgress?.call('Organizing contact details...');
      BusinessCardModel? best;
      final parsedCandidates = <BusinessCardModel>[];
      var bestScore = -1.0;
      // Score whole front/back combinations. No concatenation of separate
      // whole-image OCR passes, only overlapping regions from one image.
      for (final f in front) {
        for (final b in back) {
          final parsed = parseBusinessCardText(
            frontText: f, backText: b,
            frontImagePath: frontImagePath, backImagePath: backImagePath,
          );
          parsedCandidates.add(parsed);
          final score = scoreCandidate(parsed);
          if (score > bestScore) {
            best = parsed;
            bestScore = score;
          }
        }
      }
      if (best == null) {
        return BusinessCardModel(frontImagePath: frontImagePath, backImagePath: backImagePath);
      }
      return fillMissingFromCandidates(best, parsedCandidates);
    } finally {
      try {
        await recognizer.close();
      } finally {
        if (work != null) {
          try {
            await work.delete(recursive: true);
          } catch (_) {
            debugPrint('OCR working file cleanup was unavailable.');
          }
        }
      }
    }
  }

  Future<List<String>> _recognizeSide(
    TextRecognizer recognizer,
    Directory work,
    String path,
    String side,
    void Function(String)? progress,
  ) async {
    final source = File(path);
    if (!await source.exists() || await source.length() == 0) {
      throw const FileSystemException('Captured card image is unavailable');
    }
    final candidates = <String>[];
    Object? lastError;
    var successfulPasses = 0;

    Future<String> recognize(String imagePath) async {
      try {
        final result = await recognizer.processImage(InputImage.fromFilePath(imagePath));
        successfulPasses++;
        final text = result.text.trim();
        if (!candidates.contains(text)) candidates.add(text);
        return text;
      } catch (e) {
        lastError = e;
        return '';
      }
    }

    Future<String> variant(int angle, bool enhance, {
      String region = 'full', bool focus = false,
    }) async {
      try {
        final processed = await compute(prepareCardImage, <String, Object>{
          'source': path,
          'target': '${work.path}/${side}_${angle}_${enhance}_${region}_$focus.jpg',
          'angle': angle, 'enhance': enhance, 'region': region, 'focus': focus,
        });
        if (processed != null) return recognize(processed);
      } catch (e) {
        // One unsupported format/filter must not discard a valid original.
        lastError = e;
      }
      return '';
    }

    bool hasStrongText() => candidates.any(hasStrongCardEvidence);

    progress?.call('Reading $side side...');
    await recognize(path);
    progress?.call('Enhancing $side text...');
    await variant(0, true);

    // A long heading/advertising banner is not evidence of readable contact
    // details. Try larger colour text and targeted overlapping sections.
    if (!hasStrongText()) {
      progress?.call('Retrying small text on $side side...');
      await variant(0, false, focus: true);
    }
    if (!hasStrongText()) {
      progress?.call('Checking the center of the $side image...');
      await variant(0, true, region: 'center', focus: true);
    }
    if (!hasStrongText()) {
      progress?.call('Reading the $side card in sections...');
      final first = await variant(0, false, region: 'first', focus: true);
      final second = await variant(0, false, region: 'second', focus: true);
      // Combine only complementary sections of the same oriented image,
      // keeping literal recognized lines and removing exact overlap.
      if (first.isNotEmpty && second.isNotEmpty) {
        final merged = mergeRegionText(first, second);
        if (!candidates.contains(merged)) candidates.add(merged);
      }
    }
    if (!hasStrongText()) {
      for (final angle in [90, 180, 270]) {
        progress?.call('Trying $side orientation ($angle°)...');
        await variant(angle, true, focus: true);
        if (hasStrongText()) break;
      }
    }
    if (successfulPasses == 0) {
      throw StateError('OCR could not read the $side image (${lastError.runtimeType}).');
    }
    return candidates.isEmpty ? [''] : candidates;
  }

  /// Trigger recovery when OCR contains only a title, logo or noise. This
  /// does not claim to measure accuracy; it is a bounded retry policy.
  @visibleForTesting
  bool hasStrongCardEvidence(String text) {
    final model = parseBusinessCardText(frontText: text);
    final contactCount = [
      model.email, model.primaryPhone,
    ].where((value) => value.isNotEmpty).length;
    // A visible but unreadable email should trigger recovery, even if the
    // name or website was parsed correctly.
    if (text.contains('@') && model.email.isEmpty) return false;
    final identityCount = [
      model.fullName, model.companyName, model.designation, model.address,
    ].where((value) => value.isNotEmpty).length;
    return contactCount >= 2 || (contactCount >= 1 && identityCount >= 1);
  }

  @visibleForTesting
  String mergeRegionText(String first, String second) {
    final seen = <String>{};
    final lines = <String>[];
    for (final line in '$first\n$second'.split(RegExp(r'[\r\n]+'))) {
      final value = line.trim();
      final key = value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (key.isNotEmpty && seen.add(key)) lines.add(value);
    }
    return lines.join('\n');
  }

  /// Keep the highest-ranked whole-card result. Fill only blank fields when
  /// other OCR passes agree, and retain the supporting OCR text for review.
  /// Conflicting candidate values are never used to fill a missing field.
  @visibleForTesting
  BusinessCardModel fillMissingFromCandidates(
    BusinessCardModel base, List<BusinessCardModel> candidates,
  ) {
    final evidence = <String>{};
    String normalize(String value) => value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    String phoneKey(String value) => value.replaceAll(RegExp(r'[^0-9+]'), '');
    String fill(
      String current, String Function(BusinessCardModel) field, {
      String Function(String)? key, String exclude = '',
    }) {
      if (current.isNotEmpty) return current;
      final canonical = key ?? normalize;
      final choices = <String, (String, BusinessCardModel)>{};
      for (final model in candidates) {
        final value = field(model).trim();
        if (value.isEmpty) continue;
        final normalized = canonical(value);
        if (normalized.isEmpty || (exclude.isNotEmpty && normalized == canonical(exclude))) {
          continue;
        }
        choices.putIfAbsent(normalized, () => (value, model));
      }
      if (choices.length != 1) return current;
      final choice = choices.values.single;
      if (choice.$2.rawText.isNotEmpty && choice.$2.rawText != base.rawText) {
        evidence.add(choice.$2.rawText);
      }
      return choice.$1;
    }
    final primary = fill(base.primaryPhone, (m) => m.primaryPhone, key: phoneKey);
    final secondary = fill(base.secondaryPhone, (m) => m.secondaryPhone,
        key: phoneKey, exclude: primary);
    final contact = base.copyWith(
      fullName: fill(base.fullName, (m) => m.fullName),
      designation: fill(base.designation, (m) => m.designation),
      companyName: fill(base.companyName, (m) => m.companyName),
      primaryPhone: primary,
      secondaryPhone: secondary,
      email: fill(base.email, (m) => m.email),
      website: fill(base.website, (m) => m.website),
      address: fill(base.address, (m) => m.address),
    );
    if (evidence.isEmpty) return contact;
    return contact.copyWith(rawText: [
      base.rawText,
      for (final raw in evidence) '--- Supplemental OCR pass (verify against card) ---\n$raw',
    ].where((text) => text.isNotEmpty).join('\n\n'));
  }

  /// Preference is based on validated contact fields, then bounded text
  /// coverage. This is a ranking heuristic, not a calibrated accuracy score.
  @visibleForTesting
  double scoreCandidate(BusinessCardModel card) {
    var score = 0.0;
    if (card.email.isNotEmpty) score += 7;
    if (card.primaryPhone.isNotEmpty) score += 6;
    if (card.secondaryPhone.isNotEmpty) score += 3;
    if (card.website.isNotEmpty) score += 4;
    if (card.fullName.isNotEmpty) score += 3;
    if (card.companyName.isNotEmpty) score += 3;
    if (card.designation.isNotEmpty) score += 2;
    if (card.address.isNotEmpty) score += 2;
    final chars = RegExp(r'[A-Za-z0-9]').allMatches(card.rawText).length;
    return score + (chars > 300 ? 300 : chars) / 300;
  }

  BusinessCardModel parseBusinessCardText({
    required String frontText,
    String backText = '',
    String? frontImagePath,
    String? backImagePath,
  }) {
    final original = _parser.parse(
      frontText: frontText, backText: backText,
      frontImagePath: frontImagePath, backImagePath: backImagePath,
    );
    final front = _recovery.repairIdentityText(frontText);
    final back = _recovery.repairIdentityText(backText);
    if (front == frontText.trim() && back == backText.trim()) {
      return original;
    }
    final repaired = _parser.parse(
      frontText: front, backText: back,
      frontImagePath: frontImagePath, backImagePath: backImagePath,
    );
    // Keep the exact recognizer output, not the cleaned parsing input.
    return repaired.copyWith(rawText: original.rawText);
  }
}
