import 'package:card_scanner/core/services/ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late OcrService ocrService;

  setUp(() {
    ocrService = OcrService();
  });

  group('OcrService.parseBusinessCardText', () {
    test('extracts all structured fields from front and back card text', () {
      const frontText = '''
NEXORA TECHNOLOGIES PVT. LTD.
Priya Sharma
Senior Solutions Architect
M: +91 98765 43210 / O: +91 80 4123 9876
priya.sharma@nexora.io
www.nexora.io
''';
      const backText = '''
14th Floor, Prestige Trade Tower
Palace Road, Bengaluru 560001
''';

      final card = ocrService.parseBusinessCardText(
        frontText: frontText,
        backText: backText,
        frontImagePath: '/tmp/front.jpg',
        backImagePath: '/tmp/back.jpg',
      );

      expect(card.fullName, 'Priya Sharma');
      expect(card.designation, 'Senior Solutions Architect');
      expect(card.companyName, 'NEXORA TECHNOLOGIES PVT. LTD.');
      expect(card.primaryPhone, '+91 98765 43210');
      expect(card.secondaryPhone, '+91 80 4123 9876');
      expect(card.email, 'priya.sharma@nexora.io');
      expect(card.website, 'www.nexora.io');
      expect(
        card.address,
        '14th Floor, Prestige Trade Tower, Palace Road, Bengaluru 560001',
      );
      expect(card.rawText, contains('--- Front Side ---'));
      expect(card.rawText, contains('--- Back Side ---'));
      expect(card.frontImagePath, '/tmp/front.jpg');
      expect(card.backImagePath, '/tmp/back.jpg');
    });

    test('handles US-style single-sided card without deriving website from email',
        () {
      const frontText = '''
Marcus Vance
VP of Engineering
Vance Cloud Systems Inc.
(415) 555-0192
marcus@vancecloud.com
450 Mission Street, Suite 400
San Francisco, CA 94105
''';

      final card = ocrService.parseBusinessCardText(frontText: frontText);

      expect(card.fullName, 'Marcus Vance');
      expect(card.designation, 'VP of Engineering');
      expect(card.companyName, 'Vance Cloud Systems Inc.');
      expect(card.primaryPhone, '(415) 555-0192');
      expect(card.secondaryPhone, isEmpty);
      expect(card.email, 'marcus@vancecloud.com');
      expect(card.website, isEmpty);
      expect(
        card.address,
        '450 Mission Street, Suite 400, San Francisco, CA 94105',
      );
      expect(card.rawText, isNot(contains('--- Front Side ---')));
    });

    test('handles empty OCR output gracefully', () {
      final card = ocrService.parseBusinessCardText(
        frontText: '   ',
        backText: '',
      );

      expect(card.hasAnyStructuredField, isFalse);
      expect(card.rawText, isEmpty);
    });
  });
}
