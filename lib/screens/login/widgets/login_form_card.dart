import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/auth_controller.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/custom_text_field.dart';

/// Compact bordered card containing the local corporate sign-in form.
class LoginFormCard extends StatelessWidget {
  const LoginFormCard({
    super.key,
    required this.controller,
  });

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Form(
        key: controller.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CustomTextField(
              label: AppStrings.emailOrIdLabel,
              controller: controller.identifierController,
              hintText: AppStrings.emailOrIdHint,
              prefixIcon: Icons.badge_outlined,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: controller.validateIdentifier,
              autofillHints: const <String>[AutofillHints.username],
            ),
            const SizedBox(height: 12),
            Obx(
              () => CustomTextField(
                label: AppStrings.passwordLabel,
                controller: controller.passwordController,
                hintText: AppStrings.passwordHint,
                prefixIcon: Icons.lock_outline_rounded,
                obscureText: controller.isPasswordObscured.value,
                textInputAction: TextInputAction.done,
                validator: controller.validatePassword,
                onFieldSubmitted: (_) => controller.signIn(),
                autofillHints: const <String>[AutofillHints.password],
                suffixWidget: IconButton(
                  onPressed: controller.togglePasswordVisibility,
                  icon: Icon(
                    controller.isPasswordObscured.value
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  tooltip: controller.isPasswordObscured.value
                      ? 'Show password'
                      : 'Hide password',
                ),
              ),
            ),
            const SizedBox(height: 16),
            Obx(
              () => CustomButton(
                label: controller.isLoading.value
                    ? AppStrings.signingIn
                    : AppStrings.signIn,
                icon: Icons.login_rounded,
                isLoading: controller.isLoading.value,
                onPressed: controller.signIn,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
