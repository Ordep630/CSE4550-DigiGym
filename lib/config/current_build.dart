import 'package:flutter/services.dart' show appFlavor;

import 'build_identity.dart';

void validateCurrentBuild({required bool demoEntry}) {
  BuildIdentity.validateStartup(
    demoEntry: demoEntry,
    flavor: appFlavor,
    demoFlag: const String.fromEnvironment('DIGIGYM_DEMO_BUILD'),
  );
}
