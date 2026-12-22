import 'dart:io';

import 'package:image/image.dart' as img;

/// Top-level worker run via Flutter compute so image decoding and filtering
/// do not block the UI. Original capture is never modified.
String? prepareCardImage(Map<String, Object> request) {
  final source = File(request['source']! as String);
  final target = File(request['target']! as String);
  final angle = request['angle']! as int;
  final enhance = request['enhance']! as bool;
  // Avoid loading unexpectedly huge encoded files into memory.
  if (source.lengthSync() > 30 * 1024 * 1024) return null;
  final decoded = img.decodeImage(source.readAsBytesSync());
  if (decoded == null) return null; // e.g. unsupported HEIC; retain original OCR.
  var image = img.bakeOrientation(decoded);

  final longEdge = image.width > image.height ? image.width : image.height;
  // Keep small text readable, while limiting memory and ML Kit latency.
  final targetEdge = longEdge > 2600 ? 2600 : (longEdge < 1400 ? 1400 : longEdge);
  if (targetEdge != longEdge) {
    image = img.copyResize(
      image,
      width: image.width >= image.height ? targetEdge : null,
      height: image.height > image.width ? targetEdge : null,
      interpolation: img.Interpolation.linear,
    );
  }
  if (angle != 0) image = img.copyRotate(image, angle: angle);
  if (enhance) {
    // Mild contrast, not destructive hard thresholding. Keep a separate
    // original colour OCR pass for logos/coloured lettering.
    image = img.adjustColor(image, saturation: 0, contrast: 1.3);
  }
  target.writeAsBytesSync(img.encodeJpg(image, quality: 96));
  return target.path;
}

/// Non-blocking advisory check. A dark design or low-detail logo can trigger
/// the warning too; this is deliberately not used to reject a photo.
String? inspectCardImage(String path) {
  final file = File(path);
  if (file.lengthSync() > 30 * 1024 * 1024) return null;
  final decoded = img.decodeImage(file.readAsBytesSync());
  if (decoded == null) return null;
  if (decoded.width < 320 || decoded.height < 320) {
    return 'Low resolution: retake closer for clearer small text.';
  }
  final image = img.copyResize(
    decoded,
    width: decoded.width >= decoded.height ? 480 : null,
    height: decoded.height > decoded.width ? 480 : null,
    interpolation: img.Interpolation.linear,
  );
  int lum(int x, int y) {
    final p = image.getPixel(x, y);
    return (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
  }
  var dark = 0;
  var sum = 0.0;
  var squared = 0.0;
  var count = 0;
  for (var y = 1; y < image.height - 1; y += 2) {
    for (var x = 1; x < image.width - 1; x += 2) {
      final center = lum(x, y);
      if (center < 35) dark++;
      final edge = (4 * center - lum(x - 1, y) - lum(x + 1, y) -
          lum(x, y - 1) - lum(x, y + 1)).toDouble();
      sum += edge;
      squared += edge * edge;
      count++;
    }
  }
  if (count == 0) return null;
  if (dark / count > .9) {
    return 'Image looks very dark. Check lighting and text visibility.';
  }
  final variance = squared / count - (sum / count) * (sum / count);
  if (variance < 12) {
    return 'Text may be blurry. Zoom in to check focus or retake.';
  }
  return null;
}
