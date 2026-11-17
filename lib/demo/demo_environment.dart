import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;

import '../models/user_profile.dart';
import '../theme/appearance_controller.dart';
import 'demo_clock.dart';
import 'demo_storage.dart';
import 'offline_demo_repository.dart';

/// One local presentation session. Home keeps its existing ownership of the
/// workout/schedule/grocery controllers and disposes them with its subtree.
class DemoEnvironment extends ChangeNotifier {
  static const defaultAppearance = ThemeMode.dark;
  final DemoClock clock;
  OfflineDemoRepository _repository;
  final AppearanceController appearance;
  DemoMemoryStorage _sessionStorage = DemoMemoryStorage();
  DemoMemoryStorage _preferenceStorage = DemoMemoryStorage();
  int _generation = 0;
  Future<void>? _resetInFlight;
  bool _disposed = false;

  DemoEnvironment._(this.clock, this._repository, this.appearance);

  OfflineDemoRepository get repository => _repository;
  DemoMemoryStorage get sessionStorage => _sessionStorage;
  DemoMemoryStorage get preferenceStorage => _preferenceStorage;
  int get generation => _generation;
  bool get resetting => _resetInFlight != null;

  bool isCurrent(int generation) => !_disposed && _generation == generation;

  static Future<DemoEnvironment> create({
    DemoClock? clock,
    KeyValueStorage? appearanceStorage,
  }) async {
    final demoClock = clock ?? DemoClock.fromEnvironment();
    final repository = OfflineDemoRepository(clock: demoClock);
    final appearance = AppearanceController(
      storage: DemoAppearanceStorage(
        appearanceStorage ?? FlutterSecureKeyValueStorage(null),
      ),
    );
    final environment = DemoEnvironment._(demoClock, repository, appearance);
    try {
      await appearance.initialize();
      return environment;
    } catch (_) {
      environment.dispose();
      rethrow;
    }
  }

  UserProfile get profile => repository.profile;

  void updateProfile(UserProfile value) {
    if (_disposed) throw StateError('The demo environment has closed.');
    repository.replaceProfile(value);
    notifyListeners();
  }

  /// Retire the old run before yielding. Old controllers and queued writes
  /// retain only closed repositories/storage, never the replacement state.
  Future<void> reset() {
    if (_disposed) throw StateError('The demo environment has closed.');
    final pending = _resetInFlight;
    if (pending != null) return pending;
    final completion = Completer<void>();
    _resetInFlight = completion.future;
    _repository.close();
    _sessionStorage.close();
    _preferenceStorage.close();
    clock.reset();
    _repository = OfflineDemoRepository(clock: clock);
    _sessionStorage = DemoMemoryStorage();
    _preferenceStorage = DemoMemoryStorage();
    _generation++;
    final appearanceWrite = appearance.select(defaultAppearance);
    notifyListeners();
    appearanceWrite.then(
      (_) {
        _resetInFlight = null;
        if (!_disposed) notifyListeners();
        completion.complete();
      },
      onError: (Object error, StackTrace trace) {
        _resetInFlight = null;
        if (!_disposed) notifyListeners();
        completion.completeError(error, trace);
      },
    );
    return completion.future;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    repository.close();
    sessionStorage.close();
    preferenceStorage.close();
    appearance.dispose();
    clock.dispose();
    super.dispose();
  }
}
