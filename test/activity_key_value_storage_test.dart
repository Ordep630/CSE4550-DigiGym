import 'dart:convert';

import 'package:digigym/services/account_document_storage.dart';
import 'package:digigym/services/activity_key_value_storage.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_document_storage_test.dart' show MemoryRemote, owner;
import 'support/memory_schedule_storage.dart';

class Remote extends MemoryRemote {
  bool enabled = true;
  @override
  Future<AccountDocument?> readAccountDocument(String account, String scope) {
    if (scope == 'activity-capabilities' && enabled && !offline) {
      return Future.value(
        AccountDocument(
          authUserId: UuidValue.fromString(account),
          namespace: scope,
          revision: 1,
          updatedAt: DateTime.utc(2026),
          payload: '{"activitySync":true}',
        ),
      );
    }
    return super.readAccountDocument(account, scope);
  }
}

ActivityKeyValueStorage bridge(Remote remote, MemoryScheduleStorage cache) =>
    ActivityKeyValueStorage(
      AccountDocumentStorage(accountId: owner, remote: remote, cache: cache),
    );
const key = 'digigym.workout.session.v1.$owner';
String value(int n) => jsonEncode({'phase': 'paused', 'progress': n});

void main() {
  test(
    'older backend keeps existing local session behavior; no activity writes',
    () async {
      final remote = Remote()..enabled = false;
      final cache = MemoryScheduleStorage();
      cache.values[key] = value(1);
      final storage = bridge(remote, cache);
      expect(await storage.supported(), isFalse);
      expect(await storage.get(key), value(1));
      await storage.set(key, value(2));
      expect(cache.values[key], value(2));
      expect(remote.writes, 0);
    },
  );
  test(
    'legacy adoption preserves original; tombstone cannot resurrect session',
    () async {
      final remote = Remote(), cache = MemoryScheduleStorage();
      cache.values[key] = value(1);
      final storage = bridge(remote, cache);
      expect(await storage.get(key), value(1));
      expect(cache.values[key], value(1));
      await storage.set(key, null);
      expect(cache.values[key], value(1));
      expect(await bridge(remote, MemoryScheduleStorage()).get(key), isNull);
    },
  );
  test('offline multiple edits survive storage recreation and retry only own confirmed revision', () async {
    final remote = Remote(), cache = MemoryScheduleStorage();
    var storage = bridge(remote, cache);
    await storage.get(key);
    await storage.set(key, value(0));
    remote.offline = true;
    await storage.set(key, value(1));
    await storage.set(key, value(2));
    expect(remote.writes, 1);
    expect(cache.values.keys.any((k) => k.contains('.pending.')), isTrue);
    remote.offline = false;
    storage = bridge(remote, cache);
    expect(await storage.get(key), value(2));
    expect(remote.writes, 3);
    expect(
      cache.values.keys.where(
        (k) => k.contains('.pending.') || k.contains('.draft.'),
      ),
      isEmpty,
    );
    expect(await storage.get(key), value(2));
    expect(remote.writes, 3);
  });
  test(
    'lost acknowledgment replays original receipt without a second mutation',
    () async {
      final remote = Remote(), cache = MemoryScheduleStorage();
      var storage = bridge(remote, cache);
      await storage.get(key);
      remote.loseReply = true;
      await storage.set(key, value(1));
      expect(remote.writes, 1);
      storage = bridge(remote, cache);
      expect(await storage.get(key), value(1));
      expect(remote.writes, 1);
    },
  );
  test(
    'stale revision preserves both versions; no automatic remote overwrite',
    () async {
      final remote = Remote();
      final a = bridge(remote, MemoryScheduleStorage());
      await a.get(key);
      await a.set(key, value(1));
      final cache = MemoryScheduleStorage(),
          b = bridge(remote, MemoryScheduleStorage());
      await b.get(key);
      await a.set(key, value(2));
      await expectLater(
        b.set(key, value(3)),
        throwsA(isA<AccountSyncConflict>()),
      );
      expect(await bridge(remote, cache).get(key), value(2));
      expect(remote.writes, 2);
    },
  );
  test('account change cannot adopt or send another account draft', () async {
    final remote = Remote(), cache = MemoryScheduleStorage();
    final a = bridge(remote, cache);
    await a.get(key);
    remote.offline = true;
    await a.set(key, value(1));
    final original = Map.of(cache.values);
    remote.documentOwnerId = '00000000-0000-4000-8000-000000000999';
    await expectLater(a.get(key), throwsStateError);
    await expectLater(a.set(key, value(2)), throwsStateError);
    expect(cache.values, original);
  });
  test(
    'oversized activity remains in durable draft and is never silently dropped',
    () async {
      final remote = Remote(), cache = MemoryScheduleStorage();
      final a = bridge(remote, cache);
      await a.get(key);
      final oversized = jsonEncode({'notes': 'x' * 210000});
      await expectLater(a.set(key, oversized), throwsFormatException);
      expect(
        cache.values.entries.any(
          (e) => e.key.contains('.draft.') && e.value.contains('x' * 100),
        ),
        isTrue,
      );
      expect(remote.writes, 0);
    },
  );
}
