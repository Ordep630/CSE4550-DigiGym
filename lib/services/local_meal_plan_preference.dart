import 'account_document_storage.dart';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage, FlutterSecureKeyValueStorage;
import 'package:uuid/uuid.dart';

/// An account-scoped selection referencing existing backend-owned meal plans.
/// This service cannot log food, copy a plan, or change planned nutrition.
class LocalMealPlanPreference extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage _storage;
  LocalMealPlanPreference({required this.accountId, KeyValueStorage? storage})
    : _storage = storage ?? FlutterSecureKeyValueStorage(null);
  String get storageKey =>
      'digigym.activeMealPlan.v1.${const Uuid().v5(Namespace.url.value, accountId)}';
  int? planId;
  bool ready = false;
  bool busy = false;
  bool _closed = false;
  String? error;
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<void> initialize() => _loading ??= _load();
  Future<void> retry() {
    _loading = null;
    return initialize();
  }

  Future<void> _load() async {
    try {
      final raw = await _storage.get(storageKey);
      final id = raw == null || raw.isEmpty ? null : int.tryParse(raw);
      // Zero is the built-in DigiGym schedule; positive IDs remain backend plans.
      if (raw != null && raw.isNotEmpty && (id == null || id < 0)) {
        throw const FormatException('Invalid plan preference');
      }
      if (_closed) return;
      planId = id;
      ready = true;
      error = null;
    } catch (failure) {
      if (_closed) return;
      ready = false;
      error = failure is AccountSyncConflict ? failure.toString() : 'Could not load the active meal plan on this device. Saved meal plans are unchanged.';
    }
    _notify();
  }

  Future<bool> select(int? id) {
    final result = _writes.then((_) async {
      await initialize();
      if (_closed || !ready || (id != null && id < 0)) return false;
      busy = true;
      _notify();
      try {
        await _storage.set(storageKey, id == null ? '' : '$id');
        if (_closed) return false;
        planId = id;
        error = null;
        return true;
      } catch (failure) {
        if (!_closed) {
          error = failure is AccountSyncConflict ? failure.toString() : 'Could not save the active meal plan on this device. Please retry.';
        }
        return false;
      } finally {
        busy = false;
        _notify();
      }
    });
    _writes = result.then((_) {});
    return result;
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
