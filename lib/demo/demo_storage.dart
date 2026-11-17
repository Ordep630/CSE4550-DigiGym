import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;

/// Demo drafts and workout preferences never read normal application storage.
class DemoMemoryStorage implements KeyValueStorage {
  final Map<String, String> _values = {};
  bool _closed = false;

  void _ensureOpen() {
    if (_closed) throw StateError('Demo storage has closed.');
  }

  @override
  Future<String?> get(String key) async {
    _ensureOpen();
    return _values[key];
  }

  @override
  Future<void> set(String key, String? value) async {
    _ensureOpen();
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }

  void close() {
    _closed = true;
    _values.clear();
  }
}

/// Appearance may persist without touching normal appearance or auth keys,
/// even before the later platform flavors provide separate application IDs.
class DemoAppearanceStorage implements KeyValueStorage {
  static const prefix = 'digigym.demo.v1.';
  final KeyValueStorage _storage;
  DemoAppearanceStorage(this._storage);

  @override
  Future<String?> get(String key) => _storage.get('$prefix$key');

  @override
  Future<void> set(String key, String? value) =>
      _storage.set('$prefix$key', value);
}
