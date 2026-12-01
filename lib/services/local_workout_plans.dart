import 'account_document_storage.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;
import 'package:uuid/uuid.dart';

import '../models/custom_workout_plan.dart';
import '../models/exercise.dart';

enum WorkoutPlanCopyResult { saved, destinationChanged, unavailable, failed }

/// One serialized account document; the injected storage handles synchronization.
class LocalWorkoutPlans extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage _storage;
  LocalWorkoutPlans({required this.accountId, KeyValueStorage? storage})
    : assert(accountId.trim().isNotEmpty),
      _storage = storage ?? FlutterSecureKeyValueStorage(null);
  String get storageKey =>
      'digigym.customWorkouts.v1.${const Uuid().v5(Namespace.url.value, accountId)}';
  List<CustomWorkoutPlan> plans = const [];
  String? _activePlanId;
  CustomWorkoutPlan? get activePlan =>
      plans.where((plan) => plan.id == _activePlanId).firstOrNull;
  String? get activePlanId => activePlan?.id;
  bool ready = false;
  bool busy = false;
  bool _closed = false;
  String? error;
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  void _changed() {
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
      final next = <CustomWorkoutPlan>[];
      String? activeId;
      if (raw != null) {
        if (raw.length > 1000000) {
          throw const FormatException('Document too large');
        }
        final data = jsonDecode(raw);
        if (data is! Map<String, dynamic> ||
            data['version'] != 1 ||
            data['plans'] is! List ||
            (data['plans'] as List).length > 50) {
          throw const FormatException('Invalid saved plans');
        }
        next.addAll((data['plans'] as List).map(CustomWorkoutPlan.fromJson));
        // Old v1 documents have no selection. A stale/malformed selection
        // falls back without discarding any valid saved routines.
        if (data['activePlanId'] is String &&
            next.any((plan) => plan.id == data['activePlanId'])) {
          activeId = data['activePlanId'] as String;
        }
        if (next.map((p) => p.id).toSet().length != next.length) {
          throw const FormatException('Duplicate plans');
        }
      }
      if (_closed) return;
      plans = List.unmodifiable(next);
      _activePlanId = activeId;
      ready = true;
      error = null;
    } catch (failure) {
      if (_closed) return;
      ready = false;
      error = failure is AccountSyncConflict ? failure.toString() : 'Could not read saved workouts on this device. Your saved data has been kept. Please retry.';
    }
    _changed();
  }

  Future<bool> _write(
    List<CustomWorkoutPlan> Function() update, {
    bool select = false,
    String? selectedId,
    bool Function()? canUpdate,
  }) {
    final result = _writes.then((_) async {
      await initialize();
      if (_closed || !ready || (canUpdate != null && !canUpdate())) {
        return false;
      }
      busy = true;
      _changed();
      try {
        final next = update();
        final requestedId = select ? selectedId : _activePlanId;
        if (select &&
            requestedId != null &&
            !next.any((plan) => plan.id == requestedId)) {
          throw const FormatException('Plan unavailable');
        }
        final nextActiveId = next.any((plan) => plan.id == requestedId)
            ? requestedId
            : null;
        if (next.length > 50) throw const FormatException('Plan limit');
        final raw = jsonEncode({
          'version': 1,
          'activePlanId': nextActiveId,
          'plans': next.map((p) => p.toJson()).toList(),
        });
        if (raw.length > 1000000) throw const FormatException('Storage limit');
        await _storage.set(storageKey, raw);
        if (_closed) return false;
        plans = List.unmodifiable(next);
        _activePlanId = nextActiveId;
        error = null;
        return true;
      } catch (failure) {
        error = failure is AccountSyncConflict ? failure.toString() : 'Could not save workouts on this device. Your previous saved plans remain unchanged.';
        return false;
      } finally {
        busy = false;
        _changed();
      }
    });
    _writes = result.then((_) {});
    return result;
  }

  Future<bool> save(CustomWorkoutPlan plan) => _write(() {
    final validated = CustomWorkoutPlan.fromJson(plan.toJson());
    final index = plans.indexWhere((p) => p.id == validated.id);
    final next = [...plans];
    if (index < 0) {
      next.add(validated);
    } else {
      next[index] = validated;
    }
    return next;
  });

  /// Compare only the reviewed weekday inside the same serialized write that
  /// copies it. Other days, plan renames and the latest active selection survive.
  Future<WorkoutPlanCopyResult> copyRecommendedToDay({
    required String planId,
    required int weekday,
    required CustomWorkoutDay expectedDay,
    required List<Exercise> exercises,
    String? workoutTitle,
    required bool replaceExisting,
    required bool Function() canSave,
  }) async {
    if (weekday < 0 || weekday > 6) {
      throw ArgumentError.value(weekday, 'weekday');
    }
    final snapshot = List<Exercise>.unmodifiable(exercises);
    if (snapshot.isEmpty || snapshot.length > 30) {
      throw ArgumentError.value(exercises, 'exercises');
    }
    final title = workoutTitle == null
        ? null
        : localPlanText(workoutTitle, 120);
    final expected = jsonEncode(expectedDay.toJson());
    var result = WorkoutPlanCopyResult.unavailable;
    final saved = await _write(
      () {
        final current = plans.singleWhere((plan) => plan.id == planId);
        final rows = snapshot
            .map(
              (exercise) => CustomWorkoutExercise.fromJson(
                CustomWorkoutExercise(
                  id: const Uuid().v4(),
                  catalogId: CustomWorkoutExercise.catalogKey(exercise),
                  exercise: exercise,
                ).toJson(),
              ),
            )
            .toList();
        final days = [...current.days];
        days[weekday] = CustomWorkoutDay(
          rest: false,
          workoutTitle: title,
          exercises: rows,
        );
        return [
          for (final plan in plans)
            if (plan.id == planId)
              CustomWorkoutPlan(id: plan.id, name: plan.name, days: days)
            else
              plan,
        ];
      },
      canUpdate: () {
        if (!canSave()) return false;
        final current = plans.where((plan) => plan.id == planId).firstOrNull;
        if (current == null) return false;
        final day = current.days[weekday];
        if (jsonEncode(day.toJson()) != expected ||
            (day.exercises.isNotEmpty && !replaceExisting)) {
          result = WorkoutPlanCopyResult.destinationChanged;
          return false;
        }
        result = WorkoutPlanCopyResult.failed;
        return true;
      },
    );
    return saved ? WorkoutPlanCopyResult.saved : result;
  }

  Future<bool> delete(String id) =>
      _write(() => plans.where((p) => p.id != id).toList());
  Future<bool> usePlan(String? id) =>
      _write(() => [...plans], select: true, selectedId: id);
  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
