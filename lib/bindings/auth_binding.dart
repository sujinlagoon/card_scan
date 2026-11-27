import 'package:get/get.dart';

import '../controllers/auth_controller.dart';

/// Dependency binding for the Login route.
class AuthBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AuthController>(() => AuthController(), fenix: true);
  }
}
