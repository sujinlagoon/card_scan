import 'dart:io';

import 'package:flutter/services.dart';

/// Local Android PaddleOCR bridge. Never sends a card image to a network
/// service. Missing assets or an unavailable platform leave ML Kit usable.
class PaddleOcrService {
  const PaddleOcrService();

  static const _channel = MethodChannel('cardvault/paddle_ocr');

  Future<bool> isAvailable() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<String> recognize(String imagePath) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'recognize',
      {'imagePath': imagePath},
    );
    final text = result?['text'];
    if (text is! String) {
      throw const FormatException('PaddleOCR returned an invalid result.');
    }
    return text.trim();
  }
}
