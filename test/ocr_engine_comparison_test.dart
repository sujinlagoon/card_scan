import 'package:card_scanner/core/services/ocr_engine_comparison.dart';
import 'package:card_scanner/models/business_card_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('engine agreement ignores text case and phone order', () {
    const mlKit = BusinessCardModel(
      fullName: 'JAMES JOHNSON DEO',
      primaryPhone: '+1 234-567-8901',
      secondaryPhone: '555-123-4567',
    );
    const paddle = BusinessCardModel(
      fullName: 'James Johnson Deo',
      primaryPhone: '5551234567',
      secondaryPhone: '+12345678901',
    );
    final result = OcrEngineComparison.compare(mlKit, paddle);
    expect(result.conflicts, isEmpty);
    expect(result.agreements.keys, containsAll(['Name', 'Phone']));
    expect(result.agreementBonus(mlKit), greaterThan(0));
  });

  test('missing fields are not treated as engine agreement or conflict', () {
    const mlKit = BusinessCardModel(fullName: 'James Johnson Deo');
    const paddle = BusinessCardModel(email: 'jamesdeo@example.com');
    final result = OcrEngineComparison.compare(mlKit, paddle);
    expect(result.agreements, isEmpty);
    expect(result.conflicts, isEmpty);
  });

  test('different phone and email values require review', () {
    const mlKit = BusinessCardModel(
      primaryPhone: '1234567890', email: 'james@example.com',
    );
    const paddle = BusinessCardModel(
      primaryPhone: '1234567891', email: 'jamesd@example.com',
    );
    final result = OcrEngineComparison.compare(mlKit, paddle);
    expect(result.conflicts, containsAll(['Phone', 'Email']));
    expect(result.agreements, isEmpty);
    expect(result.agreementBonus(paddle), 0);
  });

  test('agreement rewards only a matching candidate', () {
    const card = BusinessCardModel(email: 'james@example.com');
    final result = OcrEngineComparison.compare(card, card);
    expect(result.agreementBonus(card), greaterThan(
      result.agreementBonus(card.copyWith(email: 'other@example.com')),
    ));
  });

  test('editing a field preserves OCR engine metadata', () {
    const card = BusinessCardModel(
      ocrEngineSummary: 'ML Kit + PaddleOCR Mobile',
      ocrReviewFields: ['Email'],
    );
    final edited = card.copyWith(email: 'james@example.com');
    expect(edited.ocrEngineSummary, card.ocrEngineSummary);
    expect(edited.ocrReviewFields, ['Email']);
    expect(edited.toFormattedSummary(), 'Email: james@example.com');
  });
}
