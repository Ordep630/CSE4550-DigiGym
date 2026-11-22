import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;

import '../models/workout_checklist.dart';
import '../models/workout_plan.dart';

/// One account's local daily checklists. Deliberately has no repository/API.
/// Separate namespace from legacy/detailed session drafts: marks are neither
/// set-performance records nor receipts and never produce history or rewards.
class WorkoutChecklistController extends ChangeNotifier {
  final String accountId;
  final KeyValueStorage _storage;
  final DateTime Function() clock;
  final Map<String, WorkoutPlan> _plans;
  final String _recommended;
  Future<void> _tail = Future.value();
  Timer? _midnight;
  bool _closed = false;
  bool _readFailed = false;
  bool loading = true;
  bool saving = false;
  String? error;
  DateTime? _date;
  String? _active;
  Map<String, Set<String>> _marks = {};
  Set<String> _started = {};
  Map<String, List<dynamic>> _archives = {};

  WorkoutChecklistController({
    required this.accountId,
    required List<WorkoutPlan> plans,
    KeyValueStorage? storage,
    DateTime Function()? clock,
  }) : assert(plans.isNotEmpty),
       _storage = storage ?? FlutterSecureKeyValueStorage(null),
       clock = clock ?? DateTime.now,
       _plans = {for (final p in plans) workoutChecklistPlanId(p): p},
       _recommended = workoutChecklistPlanId(plans.first);

  DateTime get today {
    final d = clock().toLocal();
    return DateTime(d.year, d.month, d.day);
  }

  bool get ready => !_closed && !loading && !_readFailed && _date == today;
  Future<void> get idle => _tail;
  String _key(DateTime day) =>
      'digigym.workout.checklist.v1.$accountId.${day.toIso8601String().split('T').first}';
  void _notify() {
    if (!_closed) notifyListeners();
  }

  Set<String> _slots(WorkoutPlan plan) => {
    for (var e = 0; e < plan.exercises.length; e++)
      for (var s = 0; s < checklistSetCount(plan, e); s++)
        workoutChecklistSetId(workoutChecklistPlanId(plan), e, s),
  };

  WorkoutChecklistProgress progressFor(WorkoutPlan plan) {
    final id = workoutChecklistPlanId(plan);
    final slots = _slots(plan);
    return WorkoutChecklistProgress(
      accountId: accountId,
      date: today,
      planId: id,
      total: slots.length,
      checked: ready && _plans.containsKey(id)
          ? (_marks[id] ?? {}).intersection(slots).length
          : 0,
    );
  }

  WorkoutChecklistProgress? get progress =>
      ready ? progressFor(_plans[_active] ?? _plans[_recommended]!) : null;
  bool isChecked(WorkoutPlan plan, int exercise, int set) =>
      ready &&
      (_marks[workoutChecklistPlanId(plan)] ?? {}).contains(
        workoutChecklistSetId(workoutChecklistPlanId(plan), exercise, set),
      );

  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> refreshDate({bool retry = false}) => _serial(() async {
    if (_closed) return;
    if (_date != today || retry) await _load(today);
  });

  Future<void> _load(DateTime day) async {
    loading = true;
    _readFailed = false;
    error = null;
    _notify();
    try {
      final source = await _storage.get(_key(day));
      final marks = <String, Set<String>>{};
      final started = <String>{};
      final archives = <String, List<dynamic>>{};
      String? active;
      if (source != null) {
        final data = jsonDecode(source) as Map<String, dynamic>;
        if (data['version'] != 1 ||
            data['account'] != accountId ||
            data['day'] != day.toIso8601String()) {
          throw const FormatException('Checklist scope mismatch');
        }
        for (final entry in (data['marks'] as Map<String, dynamic>).entries) {
          marks[entry.key] = (entry.value as List).cast<String>().toSet();
        }
        active = data['active'] as String?;
        started.addAll((data['started'] as List? ?? []).cast<String>());
        for (final e
            in (data['archives'] as Map<String, dynamic>? ?? {}).entries) {
          archives[e.key] = List<dynamic>.from(e.value as List);
        }
      }
      if (_closed) return;
      _marks = marks;
      _started = started;
      _archives = archives;
      _active = _plans.containsKey(active) ? active : _recommended;
      _date = day;
    } catch (_) {
      _readFailed = true;
      if (!_closed) {
        error =
            'Could not load local checkmarks. Retry to keep saved marks safe.';
      }
    } finally {
      loading = false;
      _notify();
      _scheduleMidnight();
    }
  }

  Future<bool> toggle(WorkoutPlan plan, int exercise, int set) => _serial(
    () async {
      if (_closed) return false;
      if (_date != today) await _load(today);
      final id = workoutChecklistPlanId(plan);
      if (!ready ||
          !_plans.containsKey(id) ||
          exercise < 0 ||
          exercise >= plan.exercises.length ||
          set < 0 ||
          set >= checklistSetCount(plan, exercise)) {
        return false;
      }
      final day = today;
      final next = {
        for (final e in _marks.entries) e.key: {...e.value},
      };
      final marks = next.putIfAbsent(id, () => <String>{});
      final slot = workoutChecklistSetId(id, exercise, set);
      if (!marks.add(slot)) marks.remove(slot);
      saving = true;
      _notify();
      try {
        await _storage.set(
          _key(day),
          _document(day, id, next, _started, _archives),
        );
        if (_closed) return false;
        // Publish only successfully persisted data. Serial writes cannot let an
        // older tap overwrite a newer one, including rapid tap/undo sequences.
        _marks = next;
        _active = id;
        _date = day;
        error = null;
        return true;
      } catch (_) {
        if (!_closed) error = 'Could not save this checkmark on your device. Retry before leaving.';
        return false;
      } finally {
        saving = false;
        _notify();
      }
    },
  );

  String _document(
    DateTime day,
    String active,
    Map<String, Set<String>> marks,
    Set<String> started,
    Map<String, List<dynamic>> archives,
  ) => jsonEncode({
    'version': 1,
    'account': accountId,
    'day': day.toIso8601String(),
    'active': active,
    'marks': {for (final e in marks.entries) e.key: e.value.toList()..sort()},
    'started': started.toList()..sort(),
    'archives': archives,
  });

  /// After explicit Play confirmation, keep the first round's pre-timer marks.
  /// Later workouts get a fresh checklist; earlier marks remain in local storage
  /// as reference snapshots rather than becoming a new session's unfinished work.
  Future<bool> beginWorkout(WorkoutPlan plan, {bool savedLog = false}) =>
      _serial(() async {
        if (_closed) return false;
        if (_date != today) await _load(today);
        if (!ready) return false;
        final day = today;
        final id = workoutChecklistPlanId(plan);
        if (!_plans.containsKey(id)) return false;
        final next = {
          for (final e in _marks.entries) e.key: {...e.value},
        };
        final started = {..._started, id};
        final archives = {
          for (final e in _archives.entries) e.key: [...e.value],
        };
        final previous = next[id] ?? <String>{};
        final archive =
            previous.isNotEmpty && (savedLog || _started.contains(id));
        if (archive) {
          archives.putIfAbsent(id, () => []).add({
            'markedSets': previous.toList()..sort(),
            'archivedAt': clock().toUtc().toIso8601String(),
          });
          next[id] = <String>{};
        }
        try {
          await _storage.set(
            _key(day),
            _document(day, id, next, started, archives),
          );
          if (_closed) return false;
          _marks = next;
          _started = started;
          _archives = archives;
          _active = id;
          _date = day;
          error = null;
          _notify();
          return archive;
        } catch (_) {
          error = 'Could not preserve the previous checklist. Retry Play.';
          _notify();
          rethrow;
        }
      });

  void _scheduleMidnight() {
    _midnight?.cancel();
    if (_closed) return;
    final now = clock().toLocal();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), () => unawaited(refreshDate()));
  }

  @override
  void dispose() {
    _closed = true;
    _midnight?.cancel();
    super.dispose();
  }
}
