import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/constants/app_strings.dart';
import '../routes/app_routes.dart';

/// Manages local mock corporate authentication.
///
/// Structured with an isolated [_authenticateLocally] method so a real
/// authentication repository or API service can be swapped in later without
/// modifying any UI widgets.
class AuthController extends GetxController {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final TextEditingController identifierController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  final RxBool isPasswordObscured = true.obs;
  final RxBool isLoading = false.obs;
  final RxnString authError = RxnString();
  final RxnString currentUserIdentifier = RxnString();

  void togglePasswordVisibility() {
    isPasswordObscured.toggle();
  }

  String? validateIdentifier(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppStrings.emailOrIdRequired;
    }
    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppStrings.passwordRequired;
    }
    return null;
  }

  Future<void> signIn() async {
    authError.value = null;
    final formState = formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    isLoading.value = true;
    try {
      final identifier = identifierController.text.trim();
      final password = passwordController.text;
      final authenticated = await _authenticateLocally(identifier, password);

      if (authenticated) {
        currentUserIdentifier.value = identifier;
        Get.offAllNamed(AppRoutes.scanCard);
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// Placeholder local auth hook ready to be replaced by a real auth provider.
  Future<bool> _authenticateLocally(String identifier, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return identifier.isNotEmpty && password.isNotEmpty;
  }

  void signOut() {
    currentUserIdentifier.value = null;
    identifierController.clear();
    passwordController.clear();
    authError.value = null;
    Get.offAllNamed(AppRoutes.login);
  }

  @override
  void onClose() {
    identifierController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
