import 'dart:io';
import 'dart:typed_data';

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
  if (angle != 0) {
    image = img.copyRotate(image, angle: angle);
  }
  final region = request['region'] as String? ?? 'full';
  final focus = request['focus'] as bool? ?? false;
  if (region == 'center') {
    image = _cropFraction(image, .09, .09, .91, .91);
  } else if (region == 'first' || region == 'second') {
    // Overlapping sections enlarge small print without assuming whether the
    // original was landscape or portrait.
    final first = region == 'first';
    if (image.width >= image.height) {
      image = _cropFraction(image, first ? 0 : .30, 0, first ? .70 : 1, 1);
    } else {
      image = _cropFraction(image, 0, first ? 0 : .30, 1, first ? .70 : 1);
    }
  }

  final longEdge = image.width > image.height ? image.width : image.height;
  // Keep small text readable, while limiting memory and ML Kit latency.
  // Larger, colour-preserving retries are reserved for weak recognition.
  final minimum = focus ? 2400 : 1400;
  final maximum = focus ? 3000 : 2600;
  final targetEdge = longEdge.clamp(minimum, maximum).toInt();
  if (targetEdge != longEdge) {
    image = img.copyResize(
      image,
      width: image.width >= image.height ? targetEdge : null,
      height: image.height > image.width ? targetEdge : null,
      interpolation: focus ? img.Interpolation.cubic : img.Interpolation.linear,
    );
  }
  if (enhance) {
    // Mild contrast, not destructive hard thresholding. Keep a separate
    // original colour OCR pass for logos/coloured lettering.
    image = img.adjustColor(image, saturation: 0, contrast: 1.3);
  }
  target.writeAsBytesSync(img.encodeJpg(image, quality: 96));
  return target.path;
}


/// Preview bytes and dimensions are taken from the same oriented source so
/// the crop editor's normalized coordinates align with the actual pixel crop.
class CardCropPreview {
  const CardCropPreview(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
}

CardCropPreview? loadCardCropPreview(String path) {
  final source = File(path);
  if (source.lengthSync() > 30 * 1024 * 1024) return null;
  final decoded = img.decodeImage(source.readAsBytesSync());
  if (decoded == null) return null;
  var oriented = img.bakeOrientation(decoded);
  final longest = oriented.width > oriented.height ? oriented.width : oriented.height;
  if (longest > 1600) {
    oriented = img.copyResize(
      oriented,
      width: oriented.width >= oriented.height ? 1600 : null,
      height: oriented.height > oriented.width ? 1600 : null,
      interpolation: img.Interpolation.linear,
    );
  }
  return CardCropPreview(img.encodeJpg(oriented, quality: 94), oriented.width, oriented.height);
}

img.Image _cropFraction(img.Image image, double left, double top, double right, double bottom) {
  final x = (left * image.width).floor().clamp(0, image.width - 1).toInt();
  final y = (top * image.height).floor().clamp(0, image.height - 1).toInt();
  final endX = (right * image.width).ceil().clamp(x + 1, image.width).toInt();
  final endY = (bottom * image.height).ceil().clamp(y + 1, image.height).toInt();
  return img.copyCrop(image, x: x, y: y, width: endX - x, height: endY - y);
}

/// Crop at original pixel resolution, never overwrite the source.
String? cropCardImage(Map<String, Object> request) {
  final source = File(request['source']! as String);
  final target = File(request['target']! as String);
  if (source.absolute.path == target.absolute.path) {
    throw ArgumentError('Crop output must be a separate file');
  }
  if (source.lengthSync() > 30 * 1024 * 1024) return null;
  final left = (request['left']! as num).toDouble();
  final top = (request['top']! as num).toDouble();
  final right = (request['right']! as num).toDouble();
  final bottom = (request['bottom']! as num).toDouble();
  if (![left, top, right, bottom].every((v) => v.isFinite && v >= 0 && v <= 1) ||
      right - left < .08 || bottom - top < .08) {
    throw ArgumentError('Invalid crop selection');
  }
  final decoded = img.decodeImage(source.readAsBytesSync());
  if (decoded == null) return null;
  final image = _cropFraction(img.bakeOrientation(decoded), left, top, right, bottom);
  target.writeAsBytesSync(img.encodeJpg(image, quality: 98));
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
