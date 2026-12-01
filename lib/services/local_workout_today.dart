import 'account_document_storage.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;

import '../models/workout_plan.dart';
import '../models/workout_record_details.dart';

/// A separate account-scoped document; never edits plans, weekdays or history.
class LocalWorkoutToday extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage _storage;
  final DateTime Function() clock;
  LocalWorkoutToday({
    required this.accountId,
    KeyValueStorage? storage,
    DateTime Function()? clock,
  }) : _storage = storage ?? FlutterSecureKeyValueStorage(null),
       clock = clock ?? DateTime.now;

  String get storageKey => 'digigym.workout.today.v1.$accountId';
  DateTime get today => workoutLocalDate(clock());
  DateTime? _loadedDate;
  WorkoutPlan? _plan;
  DateTime? _planDate;
  bool loading = true;
  bool saving = false;
  bool _failedRead = false;
  bool _closed = false;
  String? error;
  Future<void>? _initialization;
  Future<void> _tail = Future.value();
  Timer? _midnight;
  bool get ready =>
      !_closed && !loading && !_failedRead && _loadedDate == today;
  WorkoutPlan? get plan => ready && _planDate == today ? _plan : null;

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<void> initialize() => _initialization ??= refreshDate();
  Future<void> refreshDate({bool retry = false}) => _serial(() async {
    if (_closed || (!retry && _loadedDate == today)) return;
    final date = today;
    loading = true;
    try {
      final raw = await _storage.get(storageKey);
      WorkoutPlan? next;
      DateTime? nextDate;
      if (raw != null) {
        if (raw.length > 150000) {
          throw const FormatException('Snapshot too large');
        }
        final data = jsonDecode(raw);
        if (data is! Map<String, dynamic> ||
            data['version'] != 1 ||
            data['account'] != accountId ||
            data['day'] is! String) {
          throw const FormatException('Workout snapshot scope mismatch');
        }
        nextDate = DateTime.tryParse(data['day'] as String);
        if (nextDate == null ||
            nextDate != workoutLocalDate(nextDate) ||
            nextDate.toIso8601String().split('T').first != data['day']) {
          throw const FormatException('Invalid workout day');
        }
        next = WorkoutPlan.fromDailySnapshot(data['workout']);
      }
      if (_closed) return;
      _plan = next;
      _planDate = nextDate;
      _loadedDate = date;
      _failedRead = false;
      error = null;
    } catch (failure) {
      if (_closed) return;
      _loadedDate = date;
      _failedRead = true;
      error = failure is AccountSyncConflict ? failure.toString() : 'Could not load today’s workout selection. Your saved data has been kept. Please retry.';
    } finally {
      loading = false;
      _scheduleMidnight();
      _notify();
    }
  });

  Future<bool> assign({
    required WorkoutPlan routine,
    required DateTime date,
    required bool Function() canAssign,
  }) async {
    // Validate and freeze before entering the write queue.
    final snapshot = WorkoutPlan.fromDailySnapshot(routine.toDailySnapshot());
    await initialize();
    return _serial(() async {
      if (!ready || date != today || saving || !canAssign()) return false;
      saving = true;
      error = null;
      _notify();
      try {
        final raw = jsonEncode({
          'version': 1,
          'account': accountId,
          'day': date.toIso8601String().split('T').first,
          'workout': snapshot.toDailySnapshot(),
        });
        await _storage.set(storageKey, raw);
        if (_closed) return false;
        _plan = snapshot;
        _planDate = date;
        return true;
      } catch (failure) {
        if (!_closed) {
          error = failure is AccountSyncConflict ? failure.toString() : 'Could not save today’s workout. Your previous selection is unchanged. Please retry.';
        }
        return false;
      } finally {
        saving = false;
        _notify();
      }
    });
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    if (_closed) return;
    final now = clock().toLocal();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () => unawaited(refreshDate()),
    );
  }

  @override
  void dispose() {
    _closed = true;
    _midnight?.cancel();
    super.dispose();
  }
}
