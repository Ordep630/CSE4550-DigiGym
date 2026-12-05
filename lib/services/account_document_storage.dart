import 'dart:async';
import 'dart:convert';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;

abstract interface class AccountDocumentRemote {
  String? get documentOwnerId;
  Future<AccountDocument?> readAccountDocument(String owner, String namespace);
  Future<AccountWriteResult> writeAccountDocument(
    String owner,
    String namespace,
    String payload,
    int revision,
    String operation,
  );
}

class AccountSyncConflict implements Exception {
  final String namespace;
  const AccountSyncConflict(this.namespace);
  @override
  String toString() {
    final label = switch (namespace) {
      'workout-plans' => 'workout plans',
      'workout-schedule' => 'workout schedule',
      'workout-session' => 'workout in progress',
      'meal-recipes' => 'custom recipes',
      'meal-active' => 'active meal plan',
      'nutrition-goals' => 'nutrition goals',
      'recommendation-visibility' => 'recommendation settings',
      _ =>
        namespace.startsWith('workout-checklist/')
            ? 'workout checkmarks'
            : namespace.startsWith('workout-today/')
            ? 'today’s workout'
            : 'groceries',
    };
    return 'Your saved $label differs on another device. Both versions have been kept. Review the conflict before syncing.';
  }
}

class AccountLocalQueuePending extends AccountSyncConflict {
  const AccountLocalQueuePending(super.namespace);
}

/// A read-only snapshot used for an explicit Nutrition Goals resolution.
/// Raw local copies are retained so a concurrent edit cannot be retired unseen.
class NutritionGoalsReview {
  final String accountId;
  final String key;
  final String? local;
  final String? revision;
  final String? pending;
  final String? draft;
  final AccountDocument? server;

  const NutritionGoalsReview._({
    required this.accountId,
    required this.key,
    required this.local,
    required this.revision,
    required this.pending,
    required this.draft,
    required this.server,
  });
}

/// Server-authoritative adapter for the existing account-scoped controller
/// documents. Legacy keys stay intact; an outbox is written before every request.
/// No write is silently rebased over a newer server revision.
class AccountDocumentStorage implements KeyValueStorage {
  final String accountId;
  final AccountDocumentRemote remote;
  final KeyValueStorage cache;
  final DateTime Function() clock;
  final Duration timeout;
  final Map<String, int> _revisions = {};
  final Map<String, Future<void>> _tails = {};
  final Map<String, Future<void>> _draftTails = {};
  bool _closed = false;
  String? syncError;
  AccountDocumentStorage({
    required this.accountId,
    required this.remote,
    required this.cache,
    DateTime Function()? clock,
    this.timeout = const Duration(seconds: 8),
  }) : clock = clock ?? DateTime.now;

  void close() => _closed = true;
  void _owned() {
    if (_closed || remote.documentOwnerId != accountId) {
      throw StateError('The signed-in account changed. Saved data was kept.');
    }
  }

  String _day() {
    final now = clock().toLocal();
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).toIso8601String().split('T').first;
  }

  String _namespace(String key, [String? value]) {
    final hash = const Uuid().v5(Namespace.url.value, accountId);
    if (key == 'digigym.workout.schedule.v1.$accountId') {
      return 'workout-schedule';
    }
    if (key == 'digigym.activity.session.v1.$accountId') {
      return 'workout-session';
    }
    final prefix = 'digigym.activity.checklist.v1.$accountId.';
    if (key.startsWith(prefix)) {
      final day = key.substring(prefix.length);
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) {
        throw ArgumentError('Invalid checklist date.');
      }
      return 'workout-checklist/$day';
    }
    if (key == 'digigym.customWorkouts.v1.$hash') return 'workout-plans';
    if (key == 'digigym.mealRecipes.v1.$hash') return 'meal-recipes';
    if (key == 'digigym.activeMealPlan.v1.$hash') return 'meal-active';
    if (key == 'digigym.groceries.v1.$hash') return 'groceries';
    if (key == 'digigym.nutritionGoals.v1.$hash') return 'nutrition-goals';
    if (key == 'digigym.recommendationVisibility.v1.$hash') {
      return 'recommendation-visibility';
    }
    if (key == 'digigym.workout.today.v1.$accountId') {
      final day = value == null ? _day() : (jsonDecode(value) as Map)['day'];
      if (day is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) {
        throw const FormatException('Invalid workout snapshot date');
      }
      return 'workout-today/$day';
    }
    throw ArgumentError('Unsupported account storage key.');
  }

  String _meta(String key, String scope) => '$key.server.v1.$scope';
  String _pending(String key, String scope) => '$key.pending.v1.$scope';
  Future<T> _serial<T>(String scope, Future<T> Function() action) {
    final future = (_tails[scope] ?? Future<void>.value()).then(
      (_) => action(),
    );
    _tails[scope] = future.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return future;
  }

  String _draftKey(String key, String scope) => '$key.draft.v1.$scope';
  Future<T> _draftSerial<T>(String scope, Future<T> Function() action) {
    final future = (_draftTails[scope] ?? Future<void>.value()).then(
      (_) => action(),
    );
    _draftTails[scope] = future.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return future;
  }

  /// Journal rapid grocery edits immediately, independently of network latency.
  Future<void> captureDraft(String key, String value) async {
    _owned();
    final scope = _namespace(key, value);
    await _draftSerial(scope, () => cache.set(_draftKey(key, scope), value));
  }

  Future<void> flushDrafts() async => Future.wait(_draftTails.values.toList());
  Future<String?> _draft(String key, String scope) =>
      _draftSerial(scope, () => cache.get(_draftKey(key, scope)));
  Future<void> _clearDraft(String key, String scope, String confirmed) =>
      _draftSerial(scope, () async {
        final raw = await cache.get(_draftKey(key, scope));
        if (raw != null && _same(raw, confirmed)) {
          await cache.set(_draftKey(key, scope), null);
        }
      });

  void _nutritionKey(String key) {
    _owned();
    if (_namespace(key) != 'nutrition-goals') {
      throw ArgumentError('Only Nutrition Goals can be resolved here.');
    }
  }

  /// Reads the retained draft/outbox/cache without retrying a server mutation.
  Future<String?> retainedNutritionGoals(String key) async {
    _nutritionKey(key);
    final pending = await _outbox(key, 'nutrition-goals');
    final value =
        await _draft(key, 'nutrition-goals') ??
        pending?['payload'] as String? ??
        await cache.get(key);
    _owned();
    return value;
  }

  Future<NutritionGoalsReview> _nutritionSnapshot(
    String key,
    AccountDocument? server,
  ) async => NutritionGoalsReview._(
    accountId: accountId,
    key: key,
    local: await cache.get(key),
    revision: await cache.get(_meta(key, 'nutrition-goals')),
    pending: await cache.get(_pending(key, 'nutrition-goals')),
    draft: await cache.get(_draftKey(key, 'nutrition-goals')),
    server: server,
  );

  bool _unchanged(NutritionGoalsReview a, NutritionGoalsReview b) =>
      a.accountId == b.accountId &&
      a.key == b.key &&
      a.local == b.local &&
      a.revision == b.revision &&
      a.pending == b.pending &&
      a.draft == b.draft;

  /// No outbox replay or backend write is performed while reviewing a conflict.
  Future<NutritionGoalsReview> reviewNutritionGoals(String key) =>
      _serial('nutrition-goals', () async {
        _nutritionKey(key);
        final before = await _draftSerial(
          'nutrition-goals',
          () => _nutritionSnapshot(key, null),
        );
        final server = await remote
            .readAccountDocument(accountId, 'nutrition-goals')
            .timeout(timeout);
        _owned();
        if (server != null) _verify('nutrition-goals', server);
        final reviewed = await _draftSerial(
          'nutrition-goals',
          () => _nutritionSnapshot(key, server),
        );
        _owned();
        if (!_unchanged(before, reviewed)) {
          throw StateError(
            'Goals changed during review. Refresh to review them again.',
          );
        }
        return reviewed;
      });

  /// Explicit local-only adoption. Preserve every reviewed version before retiring
  /// this namespace's exact outbox. Other queued account documents are untouched.
  Future<String> useServerNutritionGoals(
    String key,
    NutritionGoalsReview reviewed, {
    String? formDraft,
  }) => _serial(
    'nutrition-goals',
    () => _draftSerial('nutrition-goals', () async {
      _nutritionKey(key);
      if (reviewed.accountId != accountId ||
          reviewed.key != key ||
          reviewed.server == null) {
        throw StateError('Refresh Nutrition Goals before choosing a version.');
      }
      final before = await _nutritionSnapshot(key, null);
      if (!_unchanged(before, reviewed)) {
        throw StateError(
          'Local goals changed. Review them before choosing again.',
        );
      }
      final server = await remote
          .readAccountDocument(accountId, 'nutrition-goals')
          .timeout(timeout);
      _owned();
      if (server == null) throw const AccountSyncConflict('nutrition-goals');
      _verify('nutrition-goals', server);
      if (server.revision != reviewed.server!.revision ||
          !_same(server.payload, reviewed.server!.payload) ||
          server.revision < (int.tryParse(before.revision ?? '') ?? 0)) {
        throw StateError(
          'Server goals changed. Review them before choosing again.',
        );
      }
      final backup = jsonEncode({
        'account': accountId,
        'namespace': 'nutrition-goals',
        'local': before.local,
        'revision': before.revision,
        'pending': before.pending,
        'draft': before.draft,
        'formDraft': formDraft,
        'server': server.toJson(),
      });
      await cache.set('$key.reconciliation.v1.${const Uuid().v4()}', backup);
      _owned();
      if (!_unchanged(before, await _nutritionSnapshot(key, null))) {
        throw StateError('Local goals changed. Both versions have been kept.');
      }
      await _remember(key, 'nutrition-goals', server);
      _owned();
      // Per-namespace and draft queues are held throughout adoption.
      if (before.pending != null) {
        await cache.set(_pending(key, 'nutrition-goals'), null);
        _owned();
      }
      if (before.draft != null) {
        await cache.set(_draftKey(key, 'nutrition-goals'), null);
        _owned();
      }
      syncError = null;
      return server.payload;
    }),
  );

  @override
  Future<String?> get(String key) {
    final scope = _namespace(key);
    return _serial(scope, () => _read(key, scope));
  }

  Future<Map<String, dynamic>?> _outbox(String key, String scope) async {
    final raw = await cache.get(_pending(key, scope));
    if (raw == null || raw.isEmpty) return null;
    final pending = jsonDecode(raw) as Map<String, dynamic>;
    if (pending['account'] != accountId ||
        pending['namespace'] != scope ||
        pending['payload'] is! String ||
        pending['revision'] is! int ||
        pending['operation'] is! String) {
      throw const FormatException('Invalid account outbox');
    }
    return pending;
  }

  Future<void> _remember(String key, String scope, AccountDocument doc) async {
    _verify(scope, doc);
    // The outbox, if present, remains a separate durable copy during these writes.
    await cache.set(key, doc.payload);
    await cache.set(_meta(key, scope), '${doc.revision}');
    _revisions[scope] = doc.revision;
  }

  void _verify(String scope, AccountDocument doc) {
    _owned();
    if (doc.authUserId.toString() != accountId ||
        doc.namespace != scope ||
        doc.revision <= 0) {
      throw StateError('Invalid account document response.');
    }
  }

  Future<String?> _read(String key, String scope) async {
    _owned();
    final local = await cache.get(key);
    final cachedRevision = int.tryParse(
      await cache.get(_meta(key, scope)) ?? '',
    );
    final pending = await _outbox(key, scope);
    final draft = await _draft(key, scope);
    _revisions[scope] = cachedRevision ?? 0;
    try {
      final server = await remote
          .readAccountDocument(accountId, scope)
          .timeout(timeout);
      _owned();
      if (server != null) {
        _verify(scope, server);
        if (cachedRevision != null &&
            (server.revision < cachedRevision ||
                (pending == null &&
                    server.revision == cachedRevision &&
                    local != null &&
                    !_same(server.payload, local)))) {
          throw AccountSyncConflict(scope);
        }
      }
      if (pending != null) {
        final saved = await _send(key, scope, pending);
        final remaining = await _draft(key, scope);
        if (remaining != null && !_same(remaining, saved.payload)) {
          // Advance only our own confirmed revision, never another device's.
          if (saved.revision != _revisions[scope]) {
            throw AccountSyncConflict(scope);
          }
          return (await _enqueue(key, scope, remaining)).payload;
        }
        return saved.payload;
      }
      if (draft != null) {
        if (server != null && _same(draft, server.payload)) {
          await _remember(key, scope, server);
          await _clearDraft(key, scope, server.payload);
          return server.payload;
        }
        if (server == null && (cachedRevision ?? 0) == 0) {
          return (await _enqueue(key, scope, draft)).payload;
        }
        throw AccountSyncConflict(scope);
      }
      if (server == null) {
        if ((cachedRevision ?? 0) > 0) throw AccountSyncConflict(scope);
        // Do not adopt a previous day's override into today's namespace.
        final sameDay =
            !scope.startsWith('workout-today/') ||
            local == null ||
            (jsonDecode(local) as Map)['day'] == scope.split('/').last;
        if (local != null && sameDay) {
          final saved = await _enqueue(key, scope, local);
          return saved.payload;
        }
        syncError = null;
        return null;
      }
      if (local != null &&
          cachedRevision == null &&
          !_same(local, server.payload)) {
        // Never silently discard a legacy device document during adoption.
        final backup = '$key.legacy.v1';
        if (await cache.get(backup) == null) {
          await cache.set(backup, local);
        } else if (await cache.get(backup) != local) {
          await cache.set('$key.legacy.${const Uuid().v4()}', local);
        }
        throw AccountSyncConflict(scope);
      }
      await _remember(key, scope, server);
      syncError = null;
      return server.payload;
    } on AccountSyncConflict catch (error) {
      syncError = error.toString();
      rethrow;
    } catch (_) {
      _owned();
      syncError = 'Account synchronization is unavailable. Unconfirmed changes are kept on this device.';
      // Offline fallback never clears the primary document or its outbox.
      return await _draft(key, scope) ??
          pending?['payload'] as String? ??
          local;
    }
  }

  @override
  Future<void> set(String key, String? value) {
    // Controllers represent deletions inside their versioned document. A null
    // storage write must never erase an entire account's server document.
    if (value == null) {
      throw ArgumentError('Use the existing document deletion operation.');
    }
    final scope = _namespace(key, value);
    return _serial(scope, () async {
      _owned();
      if (!_revisions.containsKey(scope)) await _read(key, scope);
      final pending = await _outbox(key, scope);
      final AccountDocument saved;
      if (pending != null) {
        if (!_same(pending['payload'] as String, value)) {
          // Preserve this attempted edit too, without replacing the first outbox.
          await cache.set('$key.conflict.${const Uuid().v4()}', value);
          await captureDraft(key, value);
          throw AccountLocalQueuePending(scope);
        }
        saved = await _send(key, scope, pending);
      } else {
        saved = await _enqueue(key, scope, value);
      }
      if (!_same(saved.payload, value)) {
        // This mutation was committed, but another device has since advanced it.
        // Require a fresh read instead of treating the stale form as a new base.
        throw AccountSyncConflict(scope);
      }
    });
  }

  Future<AccountDocument> _enqueue(
    String key,
    String scope,
    String value,
  ) async {
    final pending = <String, dynamic>{
      'account': accountId,
      'namespace': scope,
      'payload': value,
      'revision': _revisions[scope] ?? 0,
      'operation': const Uuid().v4(),
    };
    await cache.set(_pending(key, scope), jsonEncode(pending));
    return _send(key, scope, pending);
  }

  Future<AccountDocument> _send(
    String key,
    String scope,
    Map<String, dynamic> pending,
  ) async {
    _owned();
    final result = await remote
        .writeAccountDocument(
          accountId,
          scope,
          pending['payload'] as String,
          pending['revision'] as int,
          pending['operation'] as String,
        )
        .timeout(timeout);
    _owned();
    if (!result.accepted || result.document == null) {
      throw AccountSyncConflict(scope);
    }
    final doc = result.document!;
    _verify(scope, doc);
    final committed = result.mutationRevision;
    if (committed == null ||
        committed <= (pending['revision'] as int) ||
        doc.revision < committed) {
      throw StateError('Invalid account mutation receipt.');
    }
    await _remember(key, scope, doc);
    await cache.set(_pending(key, scope), null);
    await _clearDraft(key, scope, doc.payload);
    // Retain the reviewed base until the controller explicitly reads again.
    _revisions[scope] = committed;
    syncError = null;
    return doc;
  }

  static Object? _canonical(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return {for (final key in keys) key: _canonical(value[key])};
    }
    if (value is List) return value.map(_canonical).toList();
    return value;
  }

  static bool _same(String a, String b) {
    if (a == b) return true;
    try {
      return jsonEncode(_canonical(jsonDecode(a))) ==
          jsonEncode(_canonical(jsonDecode(b)));
    } catch (_) {
      return false;
    }
  }
}
