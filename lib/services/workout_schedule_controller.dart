import 'dart:async';

import 'package:flutter/foundation.dart';

import 'digigym_api.dart';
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

  Future<void>? _initialization;
  Future<void> _writes = Future.value();

  Set<int>? _workoutDays;
  bool loading = true;
  bool saving = false;
  bool _readFailed = false;
  bool _disposed = false;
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
    loading = true;
    error = null;
    _readFailed = false;
    _workoutDays = null;

    if (!hasIdentity || !_data.canManageSchedule(accountId!)) {
      loading = false;
      error = 'A signed-in account identity is needed to load a schedule.';
      _notify();
      return;
    }

    try {
      final days = await _data.getMyWorkoutSchedule().timeout(requestTimeout);

      if (_disposed) return;

      if (days != null) {
        _validateDays(days);
        _workoutDays = Set.unmodifiable(days);
      }
    } catch (exception, stackTrace) {
      debugPrint('Workout schedule initial load failed: $exception');
      debugPrintStack(stackTrace: stackTrace);
      _readFailed = true;
      error =
          'Your schedule could not be loaded. Retry to load your saved days.';
    } finally {
      loading = false;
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
    if (loading || saving) return initialize();
    _initialization = null;
    return initialize();
  }

  Future<bool> save(Set<int> days) async {
    await initialize();

    if (_disposed || !canEdit) return false;

    if (days.any((day) => day < 0 || day > 6)) {
      throw ArgumentError('Weekdays must be Sunday (0) through Saturday (6).');
    }

    final ordered = days.toList()..sort();

    saving = true;
    error = null;
    _notify();

    // Serialize requests even after a timeout. A delayed older save must
    // finish before a newer save is sent to the backend.
    final write = _writes.then((_) => _data.updateMyWorkoutSchedule(ordered));

    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});

    try {
      final savedDays = await write.timeout(requestTimeout);

      if (_disposed) return false;

      _validateDays(savedDays);
      _workoutDays = Set.unmodifiable(savedDays);
      return true;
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
