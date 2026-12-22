import 'dart:io';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/business_card_model.dart';
import 'business_card_parser.dart';
import 'card_image_preprocessor.dart';

enum CardCaptureSource { autoCrop, camera, gallery }

/// Offline document scanner and OCR. Every OCR candidate comes from actual
/// recognized text; no cloud calls or inferred contact details.
class OcrService {
  final _parser = BusinessCardParser();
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
      var bestScore = -1.0;
      // Score whole front/back combinations. Do not concatenate multiple OCR
      // passes of the same side (which can introduce duplicated/corrupt fields).
      for (final f in front) {
        for (final b in back) {
          final parsed = parseBusinessCardText(
            frontText: f, backText: b,
            frontImagePath: frontImagePath, backImagePath: backImagePath,
          );
          final score = scoreCandidate(parsed);
          if (score > bestScore) {
            best = parsed;
            bestScore = score;
          }
        }
      }
      return best ?? BusinessCardModel(frontImagePath: frontImagePath, backImagePath: backImagePath);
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

    Future<void> recognize(String imagePath) async {
      try {
        final result = await recognizer.processImage(InputImage.fromFilePath(imagePath));
        successfulPasses++;
        final text = result.text.trim();
        if (!candidates.contains(text)) candidates.add(text);
      } catch (e) {
        lastError = e;
      }
    }

    Future<void> variant(int angle, bool enhance) async {
      try {
        final processed = await compute(prepareCardImage, <String, Object>{
          'source': path, 'target': '${work.path}/${side}_${angle}_$enhance.jpg',
          'angle': angle, 'enhance': enhance,
        });
        if (processed != null) await recognize(processed);
      } catch (e) {
        // One unsupported format/filter must not discard a valid original.
        lastError = e;
      }
    }

    progress?.call('Reading $side side...');
    await recognize(path);
    progress?.call('Enhancing $side text...');
    await variant(0, true);

    // Rotate only on weak text, avoiding unnecessary work on clear cards.
    bool hasUsefulText() {
      return candidates.any((s) {
        final parsed = parseBusinessCardText(frontText: s);
        final letters = RegExp(r'[A-Za-z0-9]').allMatches(s).length;
        return letters >= 24 || parsed.email.isNotEmpty || parsed.primaryPhone.isNotEmpty;
      });
    }
    if (!hasUsefulText()) {
      for (final angle in [90, 180, 270]) {
        progress?.call('Trying $side orientation ($angle°)...');
        await variant(angle, true);
        if (hasUsefulText()) break;
      }
    }
    if (successfulPasses == 0) {
      throw StateError('OCR could not read the $side image (${lastError.runtimeType}).');
    }
    return candidates.isEmpty ? [''] : candidates;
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
  }) => _parser.parse(
    frontText: frontText, backText: backText,
    frontImagePath: frontImagePath, backImagePath: backImagePath,
  );
}
