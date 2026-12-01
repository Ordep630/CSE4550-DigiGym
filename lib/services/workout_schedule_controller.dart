import 'dart:async';

import 'package:flutter/foundation.dart';

import 'digigym_api.dart';

import 'dart:convert';

import 'activity_key_value_storage.dart';
import 'account_document_storage.dart';
import 'digigym_data_source.dart';
import 'serverpod_digigym_data_source.dart';
import 'local_workout_plans.dart';
import 'local_workout_today.dart';
import 'workout_scheduling.dart';
import '../models/user_profile.dart';

/// Authenticated, server-persisted weekday choices.
/// Recommendations are derived separately.
/// Each controller belongs to one immutable account UUID.
class WorkoutScheduleController extends ChangeNotifier {
  final String? accountId;
  final DigiGymDataSource _data;
  final Duration requestTimeout;
  final ActivityKeyValueStorage? storage;
  bool _versioned = false;
  String get storageKey => 'digigym.workout.schedule.v1.$accountId';

  Future<void>? _initialization;
  Future<void> _writes = Future.value();

  Set<int>? _workoutDays;
  bool loading = true;
  bool saving = false;
  bool _readFailed = false;
  bool _disposed = false;
  bool _reading = false;
  bool _writing = false;
  String? error;
  LocalWorkoutPlans? _customPlans;
  LocalWorkoutPlans? get customPlans => _customPlans;
  bool get usingCustomPlan => _customPlans?.activePlan != null;
  LocalWorkoutToday? _todayWorkout;
  LocalWorkoutToday? get todayWorkout => _todayWorkout;
  bool get hasTodayOverride => _todayWorkout?.plan != null;
  bool get assignmentLoading =>
      !hasTodayOverride && !usingCustomPlan && loading;
  void bindTodayWorkout(LocalWorkoutToday? source) {
    if (source != null && source.accountId != accountId) {
      throw ArgumentError(
        'Today’s workout must belong to the schedule account.',
      );
    }
    if (identical(source, _todayWorkout)) return;
    _todayWorkout?.removeListener(_notify);
    _todayWorkout = source;
    source?.addListener(_notify);
  }

  /// One assignment interface for Home, Week and Workout. The recommendation
  /// and its server-persisted weekdays are retained when a local plan is active.
  List<AssignedWorkoutDay> week({
    required UserProfile user,
    required DateTime date,
  }) {
    final custom = _customPlans?.activePlan;
    final normal = custom == null
        ? WorkoutScheduling.week(
            user: user,
            workoutDays: _workoutDays,
            date: date,
          )
        : WorkoutScheduling.customWeek(user: user, custom: custom, date: date);
    final override = _todayWorkout?.plan;
    if (override == null) return normal;
    final today = _todayWorkout!.today;
    return List.unmodifiable(
      normal.map(
        (day) => day.date != today
            ? day
            : AssignedWorkoutDay(
                date: today,
                configured: true,
                isWorkout: true,
                plan: override,
                isTodayOverride: true,
              ),
      ),
    );
  }

  void bindCustomPlans(LocalWorkoutPlans? plans) {
    if (plans != null && plans.accountId != accountId) {
      throw ArgumentError('Custom plans must belong to the schedule account.');
    }
    if (identical(plans, _customPlans)) return;
    _customPlans?.removeListener(_notify);
    _customPlans = plans;
    plans?.addListener(_notify);
  }

  WorkoutScheduleController({
    required this.accountId,
    DigiGymApi? api,
    DigiGymDataSource? dataSource,
    this.storage,
    this.requestTimeout = const Duration(seconds: 10),
  }) : _data = dataSource ?? ServerpodDigiGymDataSource(api: api ?? digiGymApi);

  bool get hasIdentity =>
      accountId != null &&
      RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(accountId!);

  bool get configured =>
      hasTodayOverride || usingCustomPlan || _workoutDays != null;
  bool get isSessionLocal => _data.isSessionLocal;

  bool get canEdit =>
      !usingCustomPlan &&
      hasIdentity &&
      _data.canManageSchedule(accountId!) &&
      !loading &&
      !_readFailed &&
      !saving;

  Set<int>? get workoutDays => _workoutDays;

  Future<void> initialize() => _initialization ??= _load();

  Future<void> _load() async {
    _reading = true;
    loading = _workoutDays == null;
    error = null;
    _readFailed = false;

    if (!hasIdentity || !_data.canManageSchedule(accountId!)) {
      loading = false;
      _reading = false;
      error = 'A signed-in account identity is needed to load a schedule.';
      _notify();
      return;
    }

    try {
      _versioned = storage != null && await storage!.supported();
      final List<int>? days;
      if (_versioned) {
        final raw = await storage!.get(storageKey);
        days = raw == null
            ? null
            : (jsonDecode(raw)['workoutDays'] as List).cast<int>();
      } else {
        days = await _data.getMyWorkoutSchedule().timeout(requestTimeout);
      }

      if (_disposed || !_data.canManageSchedule(accountId!)) return;

      if (days != null) _validateDays(days);
      _workoutDays = days == null ? null : Set.unmodifiable(days);
    } catch (exception, stackTrace) {
      debugPrint('Workout schedule initial load failed: $exception');
      debugPrintStack(stackTrace: stackTrace);
      _readFailed = true;
      error =
          'Your schedule could not be loaded. Retry to load your saved days.';
    } finally {
      loading = false;
      _reading = false;
      _notify();
    }
  }

  void _validateDays(List<int> days) {
    if (days.any((day) => day < 0 || day > 6) ||
        days.toSet().length != days.length) {
      throw const FormatException('Invalid weekdays');
    }
  }

  Future<void> reload() {
    if (_disposed) return Future.value();
    if (_reading) return initialize();
    // A delayed save must settle before a refresh can replace its base.
    if (saving || _writing) return _writes;
    return _initialization = _load();
  }

  Future<bool> save(Set<int> days, {({Set<int>? days})? expected}) async {
    await initialize();
    await _writes;

    if (_disposed || !canEdit) return false;

    if (days.any((day) => day < 0 || day > 6)) {
      throw ArgumentError('Weekdays must be Sunday (0) through Saturday (6).');
    }

    final base = expected == null ? _workoutDays : expected.days;
    final ordered = days.toList()..sort();
    saving = true;
    _writing = true;
    error = null;
    _notify();

    final write = _writes.then((_) async {
      if (_versioned) {
        if (!setEquals(_workoutDays, base)) throw const _ScheduleChanged();
        await storage!.set(
          storageKey,
          jsonEncode({
            'version': 1,
            'account': accountId,
            'workoutDays': ordered,
          }),
        );
        if (!_disposed && _data.canManageSchedule(accountId!)) {
          _workoutDays = Set.unmodifiable(ordered);
          error = storage!.syncError;
          _notify();
        }
        return ordered;
      }
      if (!_data.canManageSchedule(accountId!)) {
        throw StateError('The signed-in account changed.');
      }
      // The original endpoint has no revision parameter. Recheck the reviewed
      // snapshot before writing; never replay an old form over changed days.
      final current = await _data.getMyWorkoutSchedule().timeout(
        requestTimeout,
      );
      if (current != null) _validateDays(current);
      if (!_data.canManageSchedule(accountId!)) {
        throw StateError('The signed-in account changed.');
      }
      final alreadySaved = setEquals(current?.toSet(), ordered.toSet());
      if (!setEquals(current?.toSet(), base) && !alreadySaved) {
        throw const _ScheduleChanged();
      }
      // A previous request may have committed before its response was lost.
      final saved = alreadySaved
          ? current!
          : await _data.updateMyWorkoutSchedule(ordered);
      _validateDays(saved);
      if (!setEquals(saved.toSet(), ordered.toSet())) {
        throw const FormatException('Unexpected saved weekdays');
      }
      if (!_disposed && _data.canManageSchedule(accountId!)) {
        // A reply arriving after the UI timeout is still a confirmed save.
        _workoutDays = Set.unmodifiable(saved);
        _notify();
      }
      return saved;
    });
    _writes = write
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .whenComplete(() => _writing = false);

    try {
      await write.timeout(requestTimeout);
      return !_disposed && _data.canManageSchedule(accountId!);
    } on AccountSyncConflict catch (failure) {
      error = failure.toString();
      return false;
    } on _ScheduleChanged {
      error = 'Your schedule changed on another device. Your selection is kept here. Cancel and reopen to review the saved days before trying again.';
      return false;
    } catch (_) {
      error = 'Your schedule could not be saved. Please try again.';
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _customPlans?.removeListener(_notify);
    _todayWorkout?.removeListener(_notify);
    _disposed = true;
    _workoutDays = null;
    super.dispose();
  }
}

class _ScheduleChanged implements Exception {
  const _ScheduleChanged();
}
