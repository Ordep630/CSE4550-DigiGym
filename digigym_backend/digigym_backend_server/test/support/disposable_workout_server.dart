import 'dart:io';

import 'package:serverpod/serverpod.dart';

/// Never loads private project passwords or uses the project's runtime PGDATA.
/// Each invocation owns a fresh temporary embedded PostgreSQL cluster.
class DisposableWorkoutServer {
  final Directory root = Directory('/private/tmp').createTempSync(
    'digigym-workout-test-',
  );
  late final Directory server;
  DisposableWorkoutServer() {
    server = Directory('${root.path}/server')..createSync();
    final config = Directory('${server.path}/config')..createSync();
    File('${config.path}/test.yaml').writeAsStringSync('''
apiServer:
  port: 0
  publicHost: localhost
  publicPort: 0
  publicScheme: http
insightsServer:
  port: 0
  publicHost: localhost
  publicPort: 0
  publicScheme: http
webServer:
  port: 0
  publicHost: localhost
  publicPort: 0
  publicScheme: http
database:
  host: localhost
  port: 5432
  name: synthetic_workout_test
  user: postgres
sessionLogs:
  persistentEnabled: false
  consoleEnabled: false
''');
    File('${config.path}/passwords.yaml').writeAsStringSync(
      'test:\n  database: synthetic-workout-tests-only\n',
    );
    Link(
      '${server.path}/migrations',
    ).createSync(Directory('migrations').absolute.path);
  }
  ServerpodConfig configure(ServerpodConfig base) => base.copyWith(
    database: PostgresDatabaseConfig.embedded(
      dataPath: '${root.path}/pgdata',
      name: 'synthetic_workout_test',
      maxConnectionCount: 12,
    ),
  );
}
