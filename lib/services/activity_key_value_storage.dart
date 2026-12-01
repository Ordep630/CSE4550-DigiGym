import 'dart:convert';

import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;

import 'account_document_storage.dart';

/// Uses the existing account outbox/CAS adapter. Legacy keys remain untouched
/// once the backend supports activity documents; null sessions use tombstones.
class ActivityKeyValueStorage implements KeyValueStorage {
  final AccountDocumentStorage documents;
  ActivityKeyValueStorage(this.documents);
  String get accountId => documents.accountId;
  String? get syncError => documents.syncError;
  Future<bool>? _probe;
  DateTime? _unsupportedUntil;
  String get _capabilityKey => 'digigym.activity.supported.v1.$accountId';
  Future<bool> supported() =>
      _probe ??= _supported().whenComplete(() => _probe = null);
  Future<bool> _supported() async {
    if (documents.remote.documentOwnerId != accountId) {
      throw StateError('Account changed.');
    }
    final known = await documents.cache.get(_capabilityKey);
    if (documents.remote.documentOwnerId != accountId) {
      throw StateError('Account changed.');
    }
    if (known == 'true') return true;
    if (_unsupportedUntil?.isAfter(DateTime.now()) == true) return false;
    try {
      final doc = await documents.remote
          .readAccountDocument(accountId, 'activity-capabilities')
          .timeout(documents.timeout);
      if (documents.remote.documentOwnerId != accountId) {
        throw StateError('Account changed.');
      }
      if (doc == null ||
          doc.authUserId.toString() != accountId ||
          jsonDecode(doc.payload)['activitySync'] != true) {
        return false;
      }
      await documents.cache.set(_capabilityKey, 'true');
      return true;
    } catch (_) {
      if (documents.remote.documentOwnerId != accountId) rethrow;
      // An older backend is intentionally kept running until activation.
      _unsupportedUntil = DateTime.now().add(const Duration(seconds: 30));
      return false;
    }
  }

  String _alias(String key) {
    if (key == 'digigym.workout.session.v1.$accountId') {
      return 'digigym.activity.session.v1.$accountId';
    }
    final prefix = 'digigym.workout.checklist.v1.$accountId.';
    if (key.startsWith(prefix)) {
      return 'digigym.activity.checklist.v1.$accountId.${key.substring(prefix.length)}';
    }
    if (key == 'digigym.workout.schedule.v1.$accountId') return key;
    throw ArgumentError('Unsupported workout activity key.');
  }

  String _envelope(String? value) => jsonEncode({
    'version': 1,
    'account': accountId,
    'data': value == null ? null : jsonDecode(value),
  });
  @override
  Future<String?> get(String key) async {
    if (!await supported()) return documents.cache.get(key);
    final alias = _alias(key);
    final schedule = alias == key;
    if (!schedule && await documents.cache.get(alias) == null) {
      final legacy = await documents.cache.get(key);
      if (legacy != null) await documents.cache.set(alias, _envelope(legacy));
    }
    final value = await documents.get(alias);
    if (value == null || schedule) return value;
    final envelope = jsonDecode(value);
    if (envelope['account'] != accountId || envelope['version'] != 1) {
      throw const FormatException('Activity owner mismatch.');
    }
    return envelope['data'] == null ? null : jsonEncode(envelope['data']);
  }

  @override
  Future<void> set(String key, String? value) async {
    if (!await supported()) {
      await documents.cache.set(key, value);
      return;
    }
    final alias = _alias(key);
    final payload = alias == key ? value! : _envelope(value);
    await documents.captureDraft(alias, payload);
    if (utf8.encode(payload).length > 200000) {
      throw const FormatException(
        'Activity snapshot exceeds the server limit; the local draft has been kept.',
      );
    }
    try {
      await documents.set(alias, payload);
    } on AccountLocalQueuePending {
      documents.syncError =
          'Workout changes are kept on this device and are waiting to sync.';
    } on AccountSyncConflict catch (failure) {
      documents.syncError = failure.toString();
      rethrow;
    } catch (_) {
      if (documents.remote.documentOwnerId != accountId) rethrow;
      // The existing journal is durable before the request. Keep the local
      // action usable offline; a subsequent read retries its original receipt.
      documents.syncError =
          'Workout changes are kept on this device and are waiting to sync.';
    }
  }
}
