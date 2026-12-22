import 'dart:io';

import 'package:card_scanner/core/services/card_image_preprocessor.dart';
import 'package:card_scanner/core/services/ocr_service.dart';
import 'package:card_scanner/models/business_card_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('header-only recognition still triggers recovery', () {
    final service = OcrService();
    expect(service.hasStrongCardEvidence(
      'BUSINESS CARD DESIGN\nPremium Business Card Template\nCreative Design',
    ), isFalse);
    expect(service.hasStrongCardEvidence(
      'JAMES JOHNSON DEO\nPROJECT MANAGER\njamesdeo@gmail.com',
    ), isTrue);
  });

  test('real noisy OCR still extracts the correctly recognized name and title', () {
    final service = OcrService();
    const raw = '''
BUSINESS CAR
JAMES JOHNSON DEO
PROJECT MAITAGER
H23455 189
jamesdes@gnani com
O wwwjameswebsite.com
9 204 S, Pacitic Ave.
Allison Park,
PA 15101
D
COMPAN
''';
    final card = service.parseBusinessCardText(frontText: raw);
    expect(card.fullName, 'JAMES JOHNSON DEO');
    expect(card.designation, 'PROJECT MANAGER');
    expect(card.companyName, isNot('BUSINESS CAR'));
    // Do not invent the actual phone/email from corrupted OCR.
    expect(card.rawText, raw.trim());
    expect(card.email, isEmpty);
    expect(service.hasStrongCardEvidence(raw), isFalse);
  });

  test('overlapping sections keep literal lines and deduplicate overlaps', () {
    final service = OcrService();
    expect(service.mergeRegionText(
      'JAMES JOHNSON DEO\nPROJECT MANAGER\nJAMESDEO@GMAIL.COM',
      '  jamesdeo@gmail.com  \nBC COMPANY\nwww.jameswebsite.com',
    ), 'JAMES JOHNSON DEO\nPROJECT MANAGER\nJAMESDEO@GMAIL.COM\nBC COMPANY\nwww.jameswebsite.com');
  });

  test('fills only missing fields with matching evidence from other OCR passes', () {
    final service = OcrService();
    const base = BusinessCardModel(primaryPhone: '+123-456-789', rawText: '+123-456-789');
    final result = service.fillMissingFromCandidates(base, const [
      BusinessCardModel(fullName: 'JAMES JOHNSON DEO', email: 'a@example.com', rawText: 'JAMES JOHNSON DEO\na@example.com'),
      BusinessCardModel(fullName: 'JAMES JOHNSON DEO', email: 'b@example.com', rawText: 'JAMES JOHNSON DEO\nb@example.com'),
    ]);
    expect(result.primaryPhone, '+123-456-789');
    expect(result.fullName, 'JAMES JOHNSON DEO');
    expect(result.email, isEmpty);
    expect(result.rawText, contains('Supplemental OCR pass'));
  });

  test('manual crop leaves original untouched and uses original pixels', () {
    final dir = Directory.systemTemp.createTempSync('cardvault_crop_test_');
    try {
      final source = File('${dir.path}/source.png');
      final result = File('${dir.path}/crop.jpg');
      final bitmap = img.Image(width: 800, height: 500);
      img.fill(bitmap, color: img.ColorRgb8(120, 180, 230));
      source.writeAsBytesSync(img.encodePng(bitmap));
      final original = source.readAsBytesSync();
      final preview = loadCardCropPreview(source.path)!;
      expect(preview.width, 800);
      expect(preview.height, 500);

      final output = cropCardImage({
        'source': source.path, 'target': result.path,
        'left': .10, 'top': .20, 'right': .80, 'bottom': .80,
      });
      expect(output, result.path);
      expect(source.readAsBytesSync(), orderedEquals(original));
      final cropped = img.decodeImage(result.readAsBytesSync())!;
      expect(cropped.width, 560);
      expect(cropped.height, 300);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test('large focus pass zooms overlapping sections independently', () {
    final dir = Directory.systemTemp.createTempSync('cardvault_focus_test_');
    try {
      final source = File('${dir.path}/source.png');
      final result = File('${dir.path}/part.jpg');
      final bitmap = img.Image(width: 1000, height: 500);
      img.fill(bitmap, color: img.ColorRgb8(220, 220, 220));
      source.writeAsBytesSync(img.encodePng(bitmap));
      final output = prepareCardImage({
        'source': source.path, 'target': result.path, 'angle': 0,
        'enhance': false, 'region': 'first', 'focus': true,
      });
      expect(output, result.path);
      final cropped = img.decodeImage(result.readAsBytesSync())!;
      expect(cropped.width, 2400);
      expect(cropped.height, closeTo(2400 * 500 / 700, 2));
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
