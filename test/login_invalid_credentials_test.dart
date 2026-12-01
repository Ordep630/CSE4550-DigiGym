import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart';

import 'login_screen_test.dart' show pumpLogin, email, password, loginButton;
import 'support/fake_digigym_api.dart';

void main() {
  testWidgets(
    'typed invalid credentials show Genesis message without changing generic failures',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      final api = FakeDigiGymApi()
        ..loginError = EmailAccountLoginException(
          reason: EmailAccountLoginExceptionReason.invalidCredentials,
        );
      await pumpLogin(tester, api: api, platform: TargetPlatform.iOS);
      await tester.enterText(email, 'synthetic@example.test');
      await tester.enterText(password, 'incorrect');
      await tester.ensureVisible(loginButton);
      await tester.tap(loginButton);
      await tester.pumpAndSettle();
      expect(
        find.text('Incorrect email or password. Please try again.'),
        findsOneWidget,
      );
      api.loginError = StateError('Connection failed');
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.ensureVisible(loginButton);
      await tester.tap(loginButton);
      await tester.pumpAndSettle();
      expect(
        find.text('Unable to sign in. Check your credentials and connection.'),
        findsOneWidget,
      );
      expect(api.authenticated, isFalse);
    },
  );
}
