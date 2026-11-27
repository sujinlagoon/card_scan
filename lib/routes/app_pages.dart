import 'package:get/get.dart';

import '../bindings/auth_binding.dart';
import '../bindings/scanner_binding.dart';
import '../screens/details/card_details_screen.dart';
import '../screens/login/login_screen.dart';
import '../screens/scanner/scan_card_screen.dart';
import 'app_routes.dart';

/// Centralized GetX route definitions and bindings.
abstract final class AppPages {
  static final List<GetPage<dynamic>> routes = <GetPage<dynamic>>[
    GetPage<dynamic>(
      name: AppRoutes.login,
      page: () => const LoginScreen(),
      binding: AuthBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.scanCard,
      page: () => const ScanCardScreen(),
      binding: ScannerBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.cardDetails,
      page: () => const CardDetailsScreen(),
      binding: ScannerBinding(),
    ),
  ];
}
