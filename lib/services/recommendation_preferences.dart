import '../config/platform_features.dart';
import 'account_document_storage.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;
import 'package:uuid/uuid.dart';

import '../widgets/duo_layout.dart';

/// Visibility only. This store never changes recommendations or plan data.
class RecommendationPreferences extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage _storage;
  late final String storageKey =
      'digigym.recommendationVisibility.v1.${const Uuid().v5(Namespace.url.value, accountId)}';
  bool showWorkouts = true;
  bool showMeals = true;
  bool ready = false;
  bool busy = false;
  String? error;
  bool _closed = false;
  Future<void>? _loading;
  Future<void> _writes = Future.value();

  RecommendationPreferences({required this.accountId, KeyValueStorage? storage})
    : _storage = storage ?? FlutterSecureKeyValueStorage(null) {
    if (!isAccountId(accountId)) {
      throw ArgumentError('An account UUID is required');
    }
  }

  static bool isAccountId(String? value) =>
      value != null &&
      RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')
          .hasMatch(value);

  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<void> initialize() => _loading ??= _load();
  Future<void> retryLoading() {
    if (_closed) return Future.value();
    _loading = null;
    return initialize();
  }

  Future<void> _load() async {
    try {
      final raw = await _storage.get(storageKey);
      final value = raw == null
          ? <String, dynamic>{'version': 1}
          : jsonDecode(raw);
      if (value is! Map<String, dynamic> ||
          value['version'] != 1 ||
          (value['workouts'] != null && value['workouts'] is! bool) ||
          (value['meals'] != null && value['meals'] is! bool)) {
        throw const FormatException('Invalid recommendation settings');
      }
      if (_closed) return;
      showWorkouts = value['workouts'] as bool? ?? true;
      showMeals = value['meals'] as bool? ?? true;
      ready = true;
      error = null;
    } catch (failure) {
      if (_closed) return;
      ready = false;
      error = failure is AccountSyncConflict
          ? failure.toString()
          : 'Could not load recommendation settings. Please retry.';
    }
    _notify();
  }

  Future<bool> setShowWorkouts(bool value) => _save(workouts: value);
  Future<bool> setShowMeals(bool value) => _save(meals: value);

  Future<bool> _save({bool? workouts, bool? meals}) {
    final result = _writes.then((_) async {
      await initialize();
      if (_closed || !ready) return false;
      busy = true;
      _notify();
      final nextWorkouts = workouts ?? showWorkouts;
      final nextMeals = meals ?? showMeals;
      try {
        await _storage.set(
          storageKey,
          jsonEncode({
            'version': 1,
            'workouts': nextWorkouts,
            'meals': nextMeals,
          }),
        );
        if (_closed) return false;
        showWorkouts = nextWorkouts;
        showMeals = nextMeals;
        error = null;
        return true;
      } catch (failure) {
        if (!_closed) {
          error = failure is AccountSyncConflict ? failure.toString() : 'Could not save recommendation settings. Your previous settings remain.';
        }
        return false;
      } finally {
        busy = false;
        _notify();
      }
    });
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

/// Shared by the existing Duo pages, including coordinated Profile details.
class RecommendationPreferencesScope
    extends InheritedNotifier<RecommendationPreferences> {
  const RecommendationPreferencesScope({
    super.key,
    required RecommendationPreferences? preferences,
    required super.child,
  }) : super(notifier: preferences);

  static RecommendationPreferences? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<RecommendationPreferencesScope>()
      ?.notifier;

  static bool isNativeDuo(BuildContext context) =>
      !kIsWeb &&
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.regionsOf(context) != null;
  static bool workoutsVisible(BuildContext context) =>
      !DigiGymFeatures.currentWorkflows(context) ||
      maybeOf(context)?.showWorkouts != false;
  static bool mealsVisible(BuildContext context) =>
      !DigiGymFeatures.currentWorkflows(context) ||
      maybeOf(context)?.showMeals != false;
}
