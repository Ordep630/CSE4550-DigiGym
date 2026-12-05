import 'account_document_storage.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;
import 'package:uuid/uuid.dart';

/// Overrides only; the profile-derived calorie suggestion is never persisted.
@immutable
class NutritionGoalValues {
  // Keep persisted numbers exactly representable across supported platforms.
  // This is a numeric storage limit, not a nutrition recommendation.
  static const maximum = 9007199254740991;
  final int? calories;
  final double? proteinGrams;
  final double? carbohydrateGrams;
  final double? fatGrams;

  const NutritionGoalValues({
    this.calories,
    this.proteinGrams,
    this.carbohydrateGrams,
    this.fatGrams,
  });

  static bool validTarget(num value) =>
      value.isFinite && value > 0 && value <= maximum;

  bool get isValid =>
      (calories == null || validTarget(calories!)) &&
      [
        proteinGrams,
        carbohydrateGrams,
        fatGrams,
      ].every((value) => value == null || validTarget(value));

  int effectiveCalories(int suggested) => calories ?? suggested;

  Map<String, Object?> toJson() => {
    'version': 1,
    'calories': calories,
    'proteinGrams': proteinGrams,
    'carbohydrateGrams': carbohydrateGrams,
    'fatGrams': fatGrams,
  };

  factory NutritionGoalValues.fromJson(Object? json) {
    if (json is! Map<String, dynamic> ||
        json['version'] != 1 ||
        (json['calories'] != null && json['calories'] is! int)) {
      throw const FormatException('Invalid nutrition goals');
    }
    double? grams(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! num) throw const FormatException('Invalid macro target');
      return value.toDouble();
    }

    final result = NutritionGoalValues(
      calories: json['calories'] as int?,
      proteinGrams: grams('proteinGrams'),
      carbohydrateGrams: grams('carbohydrateGrams'),
      fatGrams: grams('fatGrams'),
    );
    if (!result.isValid) throw const FormatException('Invalid nutrition goals');
    return result;
  }
}

/// Observable goals for one immutable authenticated account UUID.
/// Contains no food-history, meal-plan, or recommendation operations.
class NutritionGoalPreferences extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage _storage;
  late final String storageKey =
      'digigym.nutritionGoals.v1.${const Uuid().v5(Namespace.url.value, accountId)}';
  NutritionGoalValues _values = const NutritionGoalValues();
  NutritionGoalValues get values => _values;
  bool ready = false;
  bool hasValues = false;
  bool hasConflict = false;
  bool refreshing = false;
  NutritionGoalsReview? _review;
  NutritionGoalValues? serverValues;
  int? get serverRevision => _review?.server?.revision;
  bool busy = false;
  String? error;
  bool _closed = false;
  Future<void>? _loading;
  Future<void>? _refreshing;
  Future<void> _writes = Future.value();

  NutritionGoalPreferences({required this.accountId, KeyValueStorage? storage})
    : _storage = storage ?? FlutterSecureKeyValueStorage(null) {
    if (!isAccountId(accountId)) {
      throw ArgumentError.value(
        accountId,
        'accountId',
        'An auth UUID is required',
      );
    }
  }

  static bool isAccountId(String? value) =>
      value != null &&
      RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$')
          .hasMatch(value);

  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<void> initialize() => _loading ??= refresh();

  Future<void> retryLoading() => refresh();

  /// Reopening or resuming the form requests a current base; the screen guards
  /// this call while it contains unsaved text. Known conflicts never replay Retry.
  Future<void> refresh() {
    if (_closed || busy) return Future.value();
    return _refreshing ??= _load().whenComplete(() => _refreshing = null);
  }

  Future<void> _reviewConflict(AccountDocumentStorage storage) async {
    // Populate the retained attempted values even if the server is unavailable.
    final retained = await storage.retainedNutritionGoals(storageKey);
    if (_closed) return;
    if (retained != null) {
      _values = NutritionGoalValues.fromJson(jsonDecode(retained));
      hasValues = true;
    }
    _notify();
    final reviewed = await storage.reviewNutritionGoals(storageKey);
    final server = reviewed.server;
    final goals = server == null
        ? null
        : NutritionGoalValues.fromJson(jsonDecode(server.payload));
    if (_closed) return;
    _review = reviewed;
    serverValues = goals;
    if (!hasValues && goals != null) {
      _values = goals;
      hasValues = true;
    }
  }

  Future<void> _load() async {
    // Listeners can belong to a parent currently building this form.
    await Future<void>.value();
    if (_closed) return;
    refreshing = true;
    _notify();
    try {
      // A version conflict requires an explicit choice, not an outbox retry.
      if (hasConflict) throw const AccountSyncConflict('nutrition-goals');
      final raw = await _storage.get(storageKey);
      final loaded = raw == null
          ? const NutritionGoalValues()
          : NutritionGoalValues.fromJson(jsonDecode(raw));
      if (_closed) return;
      _values = loaded;
      hasValues = true;
      ready = true;
      error = null;
    } catch (failure) {
      if (_closed) return;
      ready = false;
      error = failure is AccountSyncConflict
          ? failure.toString()
          : 'Could not load nutrition goals on this device. Please retry.';
      if (failure is AccountSyncConflict &&
          _storage is AccountDocumentStorage) {
        hasConflict = true;
        _review = null;
        serverValues = null;
        try {
          await _reviewConflict(_storage);
        } catch (_) {
          // Existing local/outbox copies stay intact when a review cannot finish.
        }
      }
    } finally {
      refreshing = false;
      _notify();
    }
  }

  /// Explicit user choice only. This never writes PostgreSQL.
  Future<bool> useServerGoals({String? formDraft}) async {
    final storage = _storage;
    final reviewed = _review;
    if (_closed ||
        busy ||
        refreshing ||
        storage is! AccountDocumentStorage ||
        reviewed == null ||
        serverValues == null) {
      return false;
    }
    busy = true;
    _notify();
    try {
      final raw = await storage.useServerNutritionGoals(
        storageKey,
        reviewed,
        formDraft: formDraft,
      );
      if (_closed) return false;
      _values = NutritionGoalValues.fromJson(jsonDecode(raw));
      hasValues = true;
      ready = true;
      hasConflict = false;
      _review = null;
      serverValues = null;
      error = null;
      return true;
    } catch (_) {
      if (_closed) return false;
      error = 'Could not use server goals. Both versions have been kept. Review the latest values and try again.';
      _review = null;
      serverValues = null;
      try {
        await _reviewConflict(storage);
      } catch (_) {}
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<bool> save(NutritionGoalValues next) {
    if (!next.isValid) {
      return Future.error(
        ArgumentError('Enter supported positive nutrition targets.'),
      );
    }
    final result = _writes.then((_) async {
      if (_closed) return false;
      await initialize();
      if (_closed || !ready || refreshing) return false;
      busy = true;
      _notify();
      try {
        await _storage.set(storageKey, jsonEncode(next.toJson()));
        if (_closed) return false;
        _values = next;
        hasValues = true;
        error = null;
        return true;
      } catch (failure) {
        if (!_closed) {
          error = failure is AccountSyncConflict ? failure.toString() : 'Could not save nutrition goals. Your saved goals are unchanged. Please retry.';
          if (failure is AccountSyncConflict &&
              _storage is AccountDocumentStorage) {
            hasConflict = true;
            ready = false;
            try {
              await _reviewConflict(_storage);
            } catch (_) {}
          }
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

  Future<bool> restoreSuggestedGoals() => save(const NutritionGoalValues());

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
