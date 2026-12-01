/// Startup and native-build policy, shared without importing Flutter or auth.
abstract final class BuildIdentity {
  static const productionId = 'com.example.digigym';
  static const demoId = '$productionId.demo';

  static void validateStartup({
    required bool demoEntry,
    required String? flavor,
    required String demoFlag,
  }) {
    final demo = flavor == 'demo';
    if (flavor != null && flavor != 'production' && !demo) {
      throw StateError('Unknown DigiGym flavor: $flavor.');
    }
    if (demoFlag != '' && demoFlag != 'false' && demoFlag != 'true') {
      throw StateError('DIGIGYM_DEMO_BUILD must be true or false.');
    }
    if (demoEntry != demo || (demoFlag == 'true') != demo) {
      throw StateError(
        'DigiGym build mismatch. Demo requires --flavor demo '
        '--target lib/main_demo.dart --dart-define=DIGIGYM_DEMO_BUILD=true. '
        'Normal builds require lib/main.dart and no demo opt-in.',
      );
    }
  }

  static void validateNative({
    required String flavor,
    required String applicationId,
    required String target,
    required Map<String, String> defines,
    required bool debug,
  }) {
    final path = target.replaceAll('\\', '/');
    final demo = flavor == 'demo';
    final entry =
        path == 'lib/main_demo.dart' || path.endsWith('/lib/main_demo.dart');
    final normalEntry =
        path == 'lib/main.dart' || path.endsWith('/lib/main.dart');
    // Device tests call the real entry point; never package them in release.
    final deviceTest =
        debug &&
        (path == 'integration_test/offline_demo_test.dart' ||
            path.endsWith('/integration_test/offline_demo_test.dart'));
    final productionTest =
        debug &&
        (path == 'integration_test/production_startup_test.dart' ||
            path.endsWith('/integration_test/production_startup_test.dart'));
    if (!(demo ? entry || deviceTest : normalEntry || productionTest)) {
      throw StateError('Wrong entry point for native $flavor build.');
    }
    if (applicationId != (demo ? demoId : productionId)) {
      throw StateError('Native application identity does not match $flavor.');
    }
    final definedFlavor = defines['FLUTTER_APP_FLAVOR'];
    if (definedFlavor != null && definedFlavor != flavor) {
      throw StateError('FLUTTER_APP_FLAVOR conflicts with native flavor.');
    }
    validateStartup(
      demoEntry: demo,
      flavor: flavor,
      demoFlag: defines['DIGIGYM_DEMO_BUILD'] ?? '',
    );
  }
}
