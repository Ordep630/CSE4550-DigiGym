import 'dart:convert';
import 'dart:io';

import 'package:digigym/config/build_identity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final flavor in [null, 'production', 'demo', 'unknown']) {
    for (final demoEntry in [false, true]) {
      for (final flag in ['', 'false', 'true', 'invalid']) {
        final valid = flavor == 'demo'
            ? demoEntry && flag == 'true'
            : (flavor == null || flavor == 'production') &&
                  !demoEntry &&
                  (flag == '' || flag == 'false');
        test('startup flavor=$flavor demoEntry=$demoEntry flag=$flag', () {
          void validate() => BuildIdentity.validateStartup(
            demoEntry: demoEntry,
            flavor: flavor,
            demoFlag: flag,
          );
          if (valid) {
            expect(validate, returnsNormally);
          } else {
            expect(validate, throwsStateError);
          }
        });
      }
    }
  }

  test('native identity, target, flag and injected flavor must agree', () {
    void validate({
      String flavor = 'demo',
      String id = BuildIdentity.demoId,
      String target = 'lib/main_demo.dart',
      String flag = 'true',
      String? injectedFlavor,
      bool debug = true,
    }) => BuildIdentity.validateNative(
      flavor: flavor,
      applicationId: id,
      target: target,
      defines: {
        'DIGIGYM_DEMO_BUILD': flag,
        'FLUTTER_APP_FLAVOR': ?injectedFlavor,
      },
      debug: debug,
    );
    validate();
    validate(debug: false);
    validate(
      flavor: 'production',
      id: BuildIdentity.productionId,
      target: 'lib/main.dart',
      flag: '',
    );
    for (final invalid in <void Function()>[
      () => validate(id: BuildIdentity.productionId),
      () => validate(id: '${BuildIdentity.demoId}.other'),
      () => validate(flavor: 'production'),
      () => validate(target: 'lib/main.dart'),
      () => validate(target: 'tool/other.dart'),
      () => validate(flag: ''),
      () => validate(flag: 'false'),
      () => validate(injectedFlavor: 'production'),
      () => validate(
        target: 'integration_test/offline_demo_test.dart',
        debug: false,
      ),
      () => validate(target: 'integration_test/production_startup_test.dart'),
    ]) {
      expect(invalid, throwsStateError);
    }
    validate(target: 'integration_test/offline_demo_test.dart');
    validate(target: '/checkout/lib/main_demo.dart');
    validate(target: r'C:\checkout\lib\main_demo.dart');
  });

  test('native command rejects bad inputs with a readable error', () async {
    final defines = base64.encode(utf8.encode('DIGIGYM_DEMO_BUILD=true'));
    final executable = Platform.resolvedExecutable;
    final marker =
        '${Platform.pathSeparator}bin${Platform.pathSeparator}cache${Platform.pathSeparator}';
    final sdkRoot =
        Platform.environment['FLUTTER_ROOT'] ??
        executable.substring(0, executable.indexOf(marker));
    final sdkDart = '$sdkRoot/bin/cache/dart-sdk/bin/dart';
    Future<ProcessResult> check(List<String> args) =>
        Process.run(sdkDart, ['tool/validate_build.dart', ...args]);
    final valid = await check([
      'demo',
      BuildIdentity.demoId,
      'lib/main_demo.dart',
      defines,
      'release',
    ]);
    expect(valid.exitCode, 0, reason: '${valid.stderr}');
    final invalid = await check([
      'demo',
      BuildIdentity.productionId,
      'lib/main_demo.dart',
      defines,
      'debug',
    ]);
    expect(invalid.exitCode, 1);
    expect(invalid.stderr, contains('DigiGym build rejected'));
    final malformed = await check([
      'demo',
      BuildIdentity.demoId,
      'lib/main_demo.dart',
      'not-base64!',
      'debug',
    ]);
    expect(malformed.exitCode, 1);
    expect(malformed.stderr, contains('DigiGym build rejected'));
  });
}
