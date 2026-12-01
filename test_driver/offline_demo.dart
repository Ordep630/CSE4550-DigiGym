import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final configured = Platform.environment['DIGIGYM_DEMO_ARTIFACTS'];
  final output = configured == null
      ? await Directory.systemTemp.createTemp('digigym-demo-device-')
      : await Directory(configured).create(recursive: true);
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      await File('${output.path}/$name.png').writeAsBytes(bytes);
      return true;
    },
    responseDataCallback: (data) async {
      final summary = Map<String, dynamic>.of(data ?? {})
        ..remove('screenshots');
      await File('${output.path}/verification.json')
          .writeAsString(const JsonEncoder.withIndent('  ').convert(summary));
    },
    writeResponseOnFailure: true,
  );
}
