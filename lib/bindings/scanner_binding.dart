import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/scanner_controller.dart';
import '../core/services/ocr_service.dart';

/// Dependency binding for Scanner and Card Details routes.
class ScannerBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AuthController>()) {
      Get.lazyPut<AuthController>(() => AuthController(), fenix: true);
    }
    Get.lazyPut<OcrService>(() => OcrService(), fenix: true);
    Get.lazyPut<ScannerController>(
      () => ScannerController(ocrService: Get.find<OcrService>()),
      fenix: true,
    );
  }
}
