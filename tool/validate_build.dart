import 'dart:convert';
import 'dart:io';

import 'package:digigym/config/build_identity.dart';

/// Called by Gradle and Xcode before Flutter compilation. Native identity is
/// supplied by the actual variant/configuration, never by a Dart define.
void main(List<String> arguments) {
  try {
    final env = Platform.environment;
    final ios = arguments.isEmpty;
    final configuration = env['CONFIGURATION'] ?? '';
    final flavor = ios
        ? (configuration.endsWith('-demo') ? 'demo' : 'production')
        : arguments[0];
    if (ios && env['FLAVOR'] != null && env['FLAVOR'] != flavor) {
      throw StateError(
        'Cached Flutter flavor conflicts with Xcode configuration.',
      );
    }
    final applicationId = ios
        ? env['PRODUCT_BUNDLE_IDENTIFIER']!
        : arguments[1];
    final target = ios
        ? env['FLUTTER_TARGET'] ?? 'lib/main.dart'
        : arguments[2];
    final encoded = ios ? env['DART_DEFINES'] ?? '' : arguments[3];
    final defines = <String, String>{};
    for (final item in encoded.split(',').where((item) => item.isNotEmpty)) {
      final value = utf8.decode(base64.decode(item));
      final separator = value.indexOf('=');
      if (separator < 1) throw const FormatException('Invalid Dart define.');
      final key = value.substring(0, separator);
      if (defines.containsKey(key)) {
        throw StateError('Duplicate Dart define: $key.');
      }
      defines[key] = value.substring(separator + 1);
    }
    BuildIdentity.validateNative(
      flavor: flavor,
      applicationId: applicationId,
      target: target,
      defines: defines,
      debug: ios ? configuration.startsWith('Debug') : arguments[4] == 'debug',
    );
    stdout.writeln(
      'DigiGym build identity verified: $flavor ($applicationId).',
    );
  } catch (error) {
    stderr.writeln('DigiGym build rejected: $error');
    stderr.writeln(
      'Use a checked-in DigiGym launch configuration or see docs/offline_demo.md.',
    );
    exitCode = 1;
  }
}
