import 'dart:convert';
import 'dart:io';

import 'package:digigym/client.dart' as app;
import 'package:digigym/services/serverpod_digigym_data_source.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serverpod_auth_idp_client/serverpod_auth_idp_client.dart'
    show AuthSuccess, ClientAuthSuccessStorage;
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterAuthSessionManager, FlutterAuthSessionManagerExtension;

class _MemorySession implements ClientAuthSuccessStorage {
  AuthSuccess? value;
  @override
  Future<AuthSuccess?> get() async => value;
  @override
  Future<void> set(AuthSuccess? data) async => value = data;
}

void main() {
  late HttpServer server;
  final requests = <Map<String, dynamic>>[];
  const source = ServerpodDigiGymDataSource();

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    app.client = Client('http://127.0.0.1:${server.port}/');
    app.client.authSessionManager = FlutterAuthSessionManager(
      storage: _MemorySession(),
    );
    server.listen((request) async {
      expect(request.uri.path, '/foodEntry/findFoodEntries');
      requests.add(
        jsonDecode(await utf8.decoder.bind(request).join())
            as Map<String, dynamic>,
      );
      request.response.headers.contentType = ContentType.json;
      request.response.write('[]');
      await request.response.close();
    });
  });

  setUp(() async {
    await app.client.auth.updateSignedInUser(
      AuthSuccess(
        authStrategy: 'session',
        token: 'synthetic-food-date-test',
        authUserId: UuidValue.fromString(
          '00000000-0000-4000-8000-000000000108',
        ),
        scopeNames: {'user'},
      ),
    );
    requests.clear();
  });

  tearDownAll(() async {
    app.client.close();
    await server.close(force: true);
  });

  for (final day in [
    DateTime(2026, 11, 19, 23, 59),
    DateTime(2026, 3, 8, 12),
    DateTime(2026, 11, 1, 12),
    DateTime.utc(2026, 11, 20, 7, 30),
  ]) {
    test('adapter sends both device calendar boundaries for $day', () async {
      expect(await source.findFoodEntries(day), isEmpty);
      final local = day.toLocal();
      expect(requests.single, {
        'day': DateTime(
          local.year,
          local.month,
          local.day,
        ).toUtc().toIso8601String(),
        'endExclusive': DateTime(
          local.year,
          local.month,
          local.day + 1,
        ).toUtc().toIso8601String(),
      });
    });
  }

  test('legacy generated request still accepts a day without an end', () async {
    final day = DateTime.utc(2026, 11, 19);
    expect(await app.client.foodEntry.findFoodEntries(day), isEmpty);
    expect(requests.single['day'], day.toIso8601String());
    expect(requests.single['endExclusive'], isNull);
  });

  test('signed-out daily query is rejected before any request', () async {
    await app.client.auth.updateSignedInUser(null);
    expect(() => source.findFoodEntries(DateTime.now()), throwsStateError);
    expect(requests, isEmpty);
  });

  test(
    'history uses SQL-compatible UTC bounds covering the supported calendar',
    () async {
      expect(await source.foodHistory(), isEmpty);
      final request = requests.single;
      expect(request.keys, unorderedEquals(['day', 'endExclusive']));
      for (final key in ['day', 'endExclusive']) {
        final value = request[key] as String;
        // PostgreSQL rejects the signed six-digit ISO year emitted for 10000.
        expect(value, matches(r'^\d{4}-\d{2}-\d{2}T.*Z$'));
        expect(DateTime.parse(value).isUtc, isTrue);
      }
      expect(
        DateTime.parse(request['day'] as String).isBefore(DateTime.utc(1900)),
        isTrue,
      );
      expect(
        DateTime.parse(request['endExclusive'] as String)
            .isAfter(DateTime.utc(2201)),
        isTrue,
      );
    },
  );

  test('signed-out history is rejected before any request', () async {
    await app.client.auth.updateSignedInUser(null);
    expect(source.foodHistory, throwsStateError);
    expect(requests, isEmpty);
  });
}
