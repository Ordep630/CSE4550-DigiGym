import 'package:flutter/material.dart';

import 'demo/demo_app.dart';
import 'demo/demo_environment.dart';
import 'widgets/duo_layout.dart';

// This compile-time opt-in is checked in release builds too. The normal
// main.dart never selects this entry point or imports the demo composition.
const demoBuildEnabled = bool.fromEnvironment('DIGIGYM_DEMO_BUILD');

Future<void> main() async {
  if (!demoBuildEnabled) {
    throw StateError(
      'The dedicated demo entry point requires '
      '--dart-define=DIGIGYM_DEMO_BUILD=true.',
    );
  }
  WidgetsFlutterBinding.ensureInitialized();
  final device = DeviceLayoutProfile.detect();
  final environment = await DemoEnvironment.create();
  try {
    runApp(DemoApp(environment: environment, deviceProfile: await device));
  } catch (_) {
    environment.dispose();
    rethrow;
  }
}
