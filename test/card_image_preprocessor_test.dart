import 'dart:io';

import 'package:card_scanner/core/services/card_image_preprocessor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('preprocessing leaves original untouched and writes a rotated copy', () {
    final dir = Directory.systemTemp.createTempSync('card_image_test_');
    try {
      final original = File('${dir.path}/original.jpg');
      final target = File('${dir.path}/enhanced.jpg');
      final source = img.Image(width: 800, height: 400);
      img.fill(source, color: img.ColorRgb8(220, 220, 220));
      original.writeAsBytesSync(img.encodeJpg(source));
      final before = original.readAsBytesSync();

      final path = prepareCardImage({
        'source': original.path,
        'target': target.path,
        'angle': 90,
        'enhance': true,
      });

      expect(path, target.path);
      expect(original.readAsBytesSync(), orderedEquals(before));
      final decoded = img.decodeImage(target.readAsBytesSync())!;
      expect(decoded.height, 1400);
      expect(decoded.width, 700);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test('low resolution produces a helpful warning', () {
    final dir = Directory.systemTemp.createTempSync('card_quality_test_');
    try {
      final original = File('${dir.path}/small.jpg');
      original.writeAsBytesSync(img.encodeJpg(img.Image(width: 250, height: 180)));
      expect(inspectCardImage(original.path), contains('Low resolution'));
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
