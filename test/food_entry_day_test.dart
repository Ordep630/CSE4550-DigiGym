import 'dart:convert';
import 'dart:io';

import 'package:digigym/utils/food_entry_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temporary;
  late File probe;
  late String dart;

  setUpAll(() async {
    temporary = await Directory.systemTemp.createTemp('digigym-food-day-');
    probe = File('${temporary.path}/probe.dart');
    final helper = File('lib/utils/food_entry_day.dart').absolute.uri;
    await probe.writeAsString('''
import 'dart:convert';
import ${jsonEncode(helper.toString())};
void main(List<String> args) {
  final range = foodEntryDayRange(DateTime.parse(args.single));
  print(jsonEncode({
    'start': range.start.toIso8601String(),
    'endExclusive': range.endExclusive.toIso8601String(),
  }));
}
''');
    // Use this Flutter installation's Dart VM, with no extra test dependency.
    // Fresh processes let the OS resolve each IANA timezone independently.
    dart = 'dart';
    var directory = File(Platform.resolvedExecutable).parent;
    while (directory.parent.path != directory.path) {
      final executable = File(
        '${directory.path}/bin/cache/dart-sdk/bin/'
        'dart${Platform.isWindows ? '.exe' : ''}',
      );
      if (executable.existsSync()) {
        dart = executable.path;
        break;
      }
      directory = directory.parent;
    }
  });

  tearDownAll(() async => temporary.delete(recursive: true));

  test('equivalent UTC and local instants select the same device day', () {
    final instant = DateTime.utc(2026, 11, 20, 7, 30);
    final utcInput = foodEntryDayRange(instant);
    final localInput = foodEntryDayRange(instant.toLocal());
    expect(utcInput, localInput);
    expect(utcInput.start.isUtc, isTrue);
    expect(utcInput.endExclusive.isUtc, isTrue);
  });

  for (final (name, zone, instant, start, end) in [
    (
      'late meal remains on the preceding local date',
      'America/Los_Angeles',
      '2026-11-20T07:59:59.999999Z',
      '2026-11-19T08:00:00Z',
      '2026-11-20T08:00:00Z',
    ),
    (
      'midnight starts the next local date',
      'America/Los_Angeles',
      '2026-11-20T08:00:00Z',
      '2026-11-20T08:00:00Z',
      '2026-11-21T08:00:00Z',
    ),
    (
      'positive fractional timezone offset',
      'Asia/Kathmandu',
      '2026-11-19T18:30:00Z',
      '2026-11-19T18:15:00Z',
      '2026-11-20T18:15:00Z',
    ),
    (
      'UTC plus fourteen crosses the date line',
      'Pacific/Kiritimati',
      '2026-11-19T10:15:00Z',
      '2026-11-19T10:00:00Z',
      '2026-11-20T10:00:00Z',
    ),
    (
      'spring DST day spans 23 hours',
      'America/Los_Angeles',
      '2026-03-08T10:30:00Z',
      '2026-03-08T08:00:00Z',
      '2026-03-09T07:00:00Z',
    ),
    (
      'fall DST first repeated hour stays on the 25-hour day',
      'America/Los_Angeles',
      '2026-11-01T08:30:00Z',
      '2026-11-01T07:00:00Z',
      '2026-11-02T08:00:00Z',
    ),
    (
      'fall DST second repeated hour stays on the same day',
      'America/Los_Angeles',
      '2026-11-01T09:30:00Z',
      '2026-11-01T07:00:00Z',
      '2026-11-02T08:00:00Z',
    ),
    (
      'half-hour spring DST spans 23.5 hours',
      'Australia/Lord_Howe',
      '2026-10-04T00:00:00Z',
      '2026-10-03T13:30:00Z',
      '2026-10-04T13:00:00Z',
    ),
    (
      'half-hour fall DST spans 24.5 hours',
      'Australia/Lord_Howe',
      '2026-04-05T00:00:00Z',
      '2026-04-04T13:00:00Z',
      '2026-04-05T13:30:00Z',
    ),
    (
      'skipped midnight begins at the first instant of the local date',
      'America/Santiago',
      '2026-09-06T12:00:00Z',
      '2026-09-06T04:00:00Z',
      '2026-09-07T03:00:00Z',
    ),
    (
      'historical repeated midnight includes its first occurrence',
      'America/Havana',
      '2025-11-02T12:00:00Z',
      '2025-11-02T04:00:00Z',
      '2025-11-03T05:00:00Z',
    ),
    (
      'year boundary rolls to January first',
      'Etc/UTC',
      '2026-12-31T23:59:59Z',
      '2026-12-31T00:00:00Z',
      '2027-01-01T00:00:00Z',
    ),
  ]) {
    test(name, () async {
      final result = await Process.run(
        dart,
        [probe.path, instant],
        environment: {'TZ': zone},
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(jsonDecode('${result.stdout}'), {
        'start': DateTime.parse(start).toIso8601String(),
        'endExclusive': DateTime.parse(end).toIso8601String(),
      });
    });
  }
}
