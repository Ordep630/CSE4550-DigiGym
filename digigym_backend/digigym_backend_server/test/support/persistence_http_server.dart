import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:digigym_backend_server/src/generated/serverpod.dart';
import 'package:digigym_backend_server/src/generated/protocol.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_idp_server/providers/email.dart';

/// Test-only HTTP backend. It refuses any root outside a marked disposable
/// /private/tmp/digigym-persistence-* directory and never loads private config.
Future<void> main(List<String> args) async {
  final root = Directory(args.first).absolute;
  if (!root.path.startsWith('/private/tmp/digigym-persistence-') ||
      !File('${root.path}/DISPOSABLE_TEST_ONLY').existsSync()) {
    throw StateError('A marked disposable test directory is required.');
  }
  final baseline = args.contains('--baseline');
  final server = Directory('${root.path}/server')..createSync();
  final config = Directory('${server.path}/config')..createSync();
  File('${config.path}/test.yaml').writeAsStringSync('''apiServer:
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
  name: synthetic_persistence_test
  user: postgres
sessionLogs:
  persistentEnabled: false
  consoleEnabled: false
''');
  File(
    '${config.path}/passwords.yaml',
  ).writeAsStringSync('test:\n  database: disposable-persistence-only\n');
  final migrationLink = Link('${server.path}/migrations');
  if (migrationLink.existsSync()) migrationLink.deleteSync();
  migrationLink.createSync(
    baseline
        ? '${root.path}/baseline-migrations'
        : Directory('migrations').absolute.path,
  );
  final signingKey = File('${root.path}/synthetic-signing-key');
  if (!signingKey.existsSync()) {
    signingKey.writeAsStringSync(
      base64Encode(List.generate(64, (_) => Random.secure().nextInt(256))),
    );
  }
  final pod = Serverpod(
    ['--mode=test', '--apply-migrations'],
    serverDirectory: server,
    configOverride: (base) => base.copyWith(
      database: PostgresDatabaseConfig.embedded(
        dataPath: '${root.path}/pgdata',
        name: 'synthetic_persistence_test',
        maxConnectionCount: 12,
      ),
    ),
  );
  pod.initializeAuthServices(
    tokenManagerBuilders: [
      JwtConfig(
        algorithm: JwtAlgorithm.hmacSha256(
          SecretKey(signingKey.readAsStringSync()),
        ),
        refreshTokenHashPepper: 'synthetic-refresh-pepper-only',
      ),
    ],
    identityProviderBuilders: [
      EmailIdpConfig(
        secretHashPepper: 'synthetic-email-pepper-only',
        sendRegistrationVerificationCode:
            (
              session, {
              required email,
              required accountRequestId,
              required verificationCode,
              required transaction,
            }) async {
              // Test verification codes stay in the marked fixture directory, never stdout.
              File(
                '${root.path}/registration-$accountRequestId',
              ).writeAsStringSync(verificationCode);
            },
      ),
    ],
    authUsersConfig: AuthUsersConfig(
      onAfterAuthUserCreated: (session, user, {required transaction}) async {
        await DigiGymUser.db.insertRow(
          session,
          DigiGymUser(
            authUserId: user.id,
            name: '',
            age: 20,
            height: 170,
            weight: 70,
            fitnessLevel: FitnessLevel.beginner,
            fitnessGoal: FitnessGoal.buildMuscle,
            workoutTime: 30,
            dietaryPreference: 'No Preference',
            bodyType: 'Average',
          ),
          transaction: transaction,
        );
      },
    ),
  );
  await pod.start(runInGuardedZone: false);
  final session = await pod.createSession();
  final started = await session.db.unsafeQuery(
    'SELECT pg_postmaster_start_time()',
  );
  final versions = await session.db.unsafeQuery(
    "SELECT version FROM serverpod_migrations WHERE module = 'digigym_backend'",
  );
  final tables = await session.db.unsafeQuery(
    "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public'",
  );
  await session.close();
  File('${root.path}/ready.json').writeAsStringSync(
    jsonEncode({
      'url': 'http://127.0.0.1:${pod.server.port}/',
      'postgresStartedAt': started.first.first.toString(),
      'version': versions.first.first,
      'tableCount': tables.first.first,
    }),
  );
  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line == 'stop') {
      await pod.shutdown(exitProcess: false);
      exit(0);
    }
    if (line.startsWith('seed-baseline:') && baseline) {
      final owner = UuidValue.fromString(
        line.substring('seed-baseline:'.length),
      );
      final s = await pod.createSession();
      final plan = await s.db.unsafeQuery(
        'INSERT INTO meal_plan ("authUserId", name, "createdAt", "updatedAt") '
        'VALUES (CAST(@owner AS uuid), @name, now(), now()) RETURNING id',
        parameters: QueryParameters.named({
          'owner': owner.toString(),
          'name': 'Existing plan before upgrade',
        }),
      );
      final portion = FoodPortion(
        quantity: 1,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: 200,
        referenceProtein: 3,
        sourceType: 'custom',
      );
      final item = await s.db.unsafeQuery(
        'INSERT INTO meal_plan_item ("planId", "dayOfWeek", "mealCategory", name, portion) '
        'VALUES (@plan, 1, @category, @name, CAST(@portion AS json)) RETURNING id',
        parameters: QueryParameters.named({
          'plan': plan.first.first,
          'category': 'Lunch',
          'name': 'Existing planned meal',
          'portion': jsonEncode(portion.toJson()),
        }),
      );
      await s.close();
      File('${root.path}/seeded.json').writeAsStringSync(
        jsonEncode({'planId': plan.first.first, 'itemId': item.first.first}),
      );
    }
    if (line == 'audit') {
      final s = await pod.createSession();
      final accounts = await s.db.unsafeQuery(
        'SELECT count(*) FROM serverpod_auth_idp_email_account',
      );
      await s.close();
      File(
        '${root.path}/audit.json',
      ).writeAsStringSync(jsonEncode({'emailAccounts': accounts.first.first}));
    }
  }
  await pod.shutdown(exitProcess: false);
}
