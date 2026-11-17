import 'dart:convert';

import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout, UuidValue;

import '../models/user_profile.dart';
import '../models/workout_record_details.dart';
import '../services/digigym_data_source.dart';
import 'demo_clock.dart';
import 'demo_seed.dart';

/// Owns synthetic, in-memory data only. No API, auth manager, URL, or client.
class OfflineDemoRepository implements DigiGymDataSource {
  final DemoClock clock;
  late UserProfile _profile;
  List<int> _workoutDays = List.of(DemoSeed.workoutDays);
  final Map<int, CompletedWorkout> _history = {};
  // Retain receipts after deletion so retrying an old session cannot recreate
  // an explicitly deleted completion. No real user data is stored here.
  final Map<String, CompletedWorkout> _receipts = {};
  int _nextId = DemoSeed.historyDayOffsets.length + 1;
  bool _closed = false;

  OfflineDemoRepository({required this.clock}) {
    _profile = DemoSeed.profile();
    for (final row in DemoSeed.history(clock.referenceDay)) {
      _history[row.id!] = row;
      _receipts[WorkoutRecordDetails.decode(row.details).sessionId!] = row;
    }
  }

  @override
  String? get ownerId => _closed ? null : DemoSeed.ownerId;

  @override
  bool ownsProfile(UserProfile profile) =>
      !_closed && profile.isDemo && profile.accountId == DemoSeed.ownerId;

  @override
  bool canManageSchedule(String accountId) =>
      !_closed && accountId == DemoSeed.ownerId;

  @override
  bool get historyDeletionAffectsStreak => true;

  @override
  bool get isSessionLocal => true;

  void _ensureOpen() {
    if (_closed) throw StateError('The local demo environment has closed.');
  }

  UserProfile get profile {
    _ensureOpen();
    return _copyProfile(_profile);
  }

  @override
  Future<UserProfile> loadProfile() async => profile;

  void replaceProfile(UserProfile value) {
    _ensureOpen();
    if (!ownsProfile(value) || value.email != DemoSeed.profile().email) {
      throw ArgumentError('A demo profile must retain its synthetic identity.');
    }
    _profile = _copyProfile(value);
  }

  @override
  Future<List<int>> getMyWorkoutSchedule() async {
    _ensureOpen();
    return List.unmodifiable(_workoutDays);
  }

  @override
  Future<List<int>> updateMyWorkoutSchedule(List<int> workoutDays) async {
    _ensureOpen();
    if (workoutDays.any((day) => day < 0 || day > 6) ||
        workoutDays.toSet().length != workoutDays.length) {
      throw ArgumentError(
        'Use unique weekdays from Sunday (0) to Saturday (6).',
      );
    }
    _workoutDays = List.of(workoutDays)..sort();
    return List.unmodifiable(_workoutDays);
  }

  @override
  Future<List<CompletedWorkout>> getWorkoutHistory() async {
    _ensureOpen();
    final rows = _history.values.map((row) => row.copyWith()).toList()
      ..sort((a, b) {
        final date = b.completedAt.compareTo(a.completedAt);
        return date != 0 ? date : b.id!.compareTo(a.id!);
      });
    return List.unmodifiable(rows);
  }

  @override
  Future<WorkoutRecordDetails?> getWorkoutCompletionDetails(int id) async {
    _ensureOpen();
    final row = _history[id];
    return row == null ? null : WorkoutRecordDetails.decode(row.details);
  }

  @override
  Future<CompletedWorkout> completeWorkout({
    required String workoutName,
    required int durationMinutes,
    required String details,
  }) async {
    _ensureOpen();
    final snapshot = _validateDetails(details, durationMinutes);
    final name = workoutName.trim();
    if (name.isEmpty) throw ArgumentError('A workout name is required.');
    final serialized = jsonEncode(snapshot.toJson());
    final sessionId = snapshot.sessionId!;
    final previous = _receipts[sessionId];
    if (previous != null) {
      if (previous.workoutName != name ||
          previous.durationMinutes != durationMinutes ||
          previous.details != serialized) {
        throw ArgumentError(
          'A session identifier cannot represent two workouts.',
        );
      }
      if (!_history.containsKey(previous.id)) {
        throw StateError('This workout completion was deleted.');
      }
      return previous.copyWith();
    }
    final row = CompletedWorkout(
      id: _nextId++,
      authUserId: UuidValue.fromString(DemoSeed.ownerId),
      workoutName: name,
      durationMinutes: durationMinutes,
      details: serialized,
      completedAt: clock.now().toUtc(),
    );
    _history[row.id!] = row;
    _receipts[sessionId] = row;
    return row.copyWith();
  }

  WorkoutRecordDetails _validateDetails(String source, int durationMinutes) {
    final raw = jsonDecode(source);
    if (raw is! Map || raw['version'] != 1) {
      throw const FormatException('Use versioned workout completion details.');
    }
    final snapshot = WorkoutRecordDetails.fromJson(raw);
    final session = snapshot.sessionId;
    final planned = snapshot.plannedSeconds;
    final active = raw['activeMilliseconds'];
    final exercises = raw['exercises'];
    if (session == null ||
        session.trim().isEmpty ||
        session != session.trim() ||
        planned == null ||
        durationMinutes < 1 ||
        durationMinutes != (planned / 60).ceil() ||
        (active != null && (active is! int || active < 0)) ||
        exercises is! List ||
        exercises.isEmpty ||
        exercises.any(
          (entry) =>
              entry is! Map ||
              entry['name'] is! String ||
              (entry['name'] as String).trim().isEmpty ||
              (entry['sets'] != null && entry['sets'] is! String) ||
              (entry['description'] != null && entry['description'] is! String),
        )) {
      throw const FormatException('Invalid workout completion details.');
    }
    return snapshot;
  }

  @override
  Future<int> deleteWorkoutHistory(List<int> workoutIds) async {
    _ensureOpen();
    var deleted = 0;
    for (final id in workoutIds.toSet()) {
      if (_history.remove(id) != null) deleted++;
    }
    return deleted;
  }

  @override
  Future<int> recordWorkoutCompletion(DateTime now) => getWorkoutStreak(now);

  @override
  Future<int> getWorkoutStreak(DateTime now) async {
    _ensureOpen();
    // UTC represents a calendar key here, not the workout's timestamp. This
    // makes consecutive local dates independent of daylight-saving day length.
    DateTime dayKey(DateTime value) {
      final local = value.toLocal();
      return DateTime.utc(local.year, local.month, local.day);
    }

    final days = _history.values.map((row) => dayKey(row.completedAt)).toSet();
    var day = dayKey(now);
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (days.contains(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  void close() {
    _closed = true;
    _history.clear();
    _receipts.clear();
    _workoutDays.clear();
  }

  static UserProfile _copyProfile(UserProfile value) => UserProfile(
    accountId: value.accountId,
    name: value.name,
    email: value.email,
    age: value.age,
    height: value.height,
    weight: value.weight,
    fitnessLevel: value.fitnessLevel,
    fitnessGoal: value.fitnessGoal,
    workoutTime: value.workoutTime,
    dietaryPreference: value.dietaryPreference,
    bodyType: value.bodyType,
    isDemo: value.isDemo,
  );
}
