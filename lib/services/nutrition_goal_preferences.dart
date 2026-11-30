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

/// Observable, device-local goals for one immutable authenticated account UUID.
/// Contains no food-history, meal-plan, or recommendation operations.
class NutritionGoalPreferences extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage _storage;
  late final String storageKey =
      'digigym.nutritionGoals.v1.${const Uuid().v5(Namespace.url.value, accountId)}';
  NutritionGoalValues _values = const NutritionGoalValues();
  NutritionGoalValues get values => _values;
  bool ready = false;
  bool busy = false;
  String? error;
  bool _closed = false;
  Future<void>? _loading;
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

  Future<void> initialize() => _loading ??= _load();

  Future<void> retryLoading() {
    if (_closed) return Future.value();
    _loading = null;
    return initialize();
  }

  Future<void> _load() async {
    try {
      final raw = await _storage.get(storageKey);
      final loaded = raw == null
          ? const NutritionGoalValues()
          : NutritionGoalValues.fromJson(jsonDecode(raw));
      if (_closed) return;
      _values = loaded;
      ready = true;
      error = null;
    } catch (failure) {
      if (_closed) return;
      ready = false;
      error = failure is AccountSyncConflict
          ? failure.toString()
          : 'Could not load nutrition goals on this device. Please retry.';
    }
    _notify();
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
      if (_closed || !ready) return false;
      busy = true;
      _notify();
      try {
        await _storage.set(storageKey, jsonEncode(next.toJson()));
        if (_closed) return false;
        _values = next;
        error = null;
        return true;
      } catch (failure) {
        if (!_closed) {
          error = failure is AccountSyncConflict ? failure.toString() : 'Could not save nutrition goals. Your saved goals are unchanged. Please retry.';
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
