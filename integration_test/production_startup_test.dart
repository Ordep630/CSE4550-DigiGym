import 'dart:io';

import 'package:digigym/client.dart' as real;
import 'package:digigym/demo/demo_app.dart';
import 'package:digigym/main.dart' as production;
import 'package:digigym/screens/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';

import 'nutrition_workflow.dart';
import 'nutrition_visual_review.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  if (const bool.fromEnvironment('NUTRITION_VISUAL_REVIEW')) {
    registerNutritionVisualReview(binding);
    return;
  }
  if (const bool.fromEnvironment('NUTRITION_VERIFY')) {
    registerNutritionWorkflow(binding);
    return;
  }
  testWidgets('normal native identity retains real login startup', (
    tester,
  ) async {
    await production.main();
    for (
      var i = 0;
      i < 30 && find.byType(LoginScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(DemoApp), findsNothing);
    expect(real.client.auth.isAuthenticated, isFalse);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
    }
    await binding.takeScreenshot('production_real_login');
    binding.reportData!['verification'] = {
      'realClientInitialized': true,
      'realLoginVisible': true,
      'demoRootAbsent': true,
    };
  });
}
