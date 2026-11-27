import 'package:card_scanner/core/constants/app_strings.dart';
import 'package:card_scanner/main.dart';
import 'package:card_scanner/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('Login screen validates empty fields and navigates on sign in',
      (WidgetTester tester) async {
    await tester.pumpWidget(const CardScannerApp());
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.loginTitle), findsOneWidget);
    expect(find.text(AppStrings.signIn), findsOneWidget);

    // Submit with empty fields triggers local validation errors.
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.emailOrIdRequired), findsOneWidget);
    expect(find.text(AppStrings.passwordRequired), findsOneWidget);

    // Fill both inputs and sign in.
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));

    await tester.enterText(fields.at(0), 'alex.mercer@company.com');
    await tester.enterText(fields.at(1), 'secret123');
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));

    expect(Get.currentRoute, AppRoutes.scanCard);
    expect(find.text(AppStrings.scanScreenTitle), findsOneWidget);
    expect(find.text(AppStrings.frontSideTitle), findsOneWidget);
    expect(find.text(AppStrings.backSideTitle), findsOneWidget);
  });
}
