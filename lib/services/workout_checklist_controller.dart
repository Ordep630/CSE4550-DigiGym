import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout;

import '../models/workout_record_details.dart';
import '../models/daily_overview.dart';

import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;

import '../models/workout_checklist.dart';
import '../models/workout_plan.dart';

/// One account's daily checklists; injected storage owns backend synchronization.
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
  Map<String, WorkoutPlan> _savedPrescriptions = {};
  Set<String> _started = {};
  Map<String, String> _completions = {};
  Map<String, int> _confirmed = {};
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

  /// Refresh permitted custom prescriptions without replacing persisted marks.
  /// Removed/edited plans cannot be toggled; returning to an unchanged plan can
  /// recover its marks. The caller owns active-plan/date authorization.
  void registerCustomPlans(String owner, Iterable<WorkoutPlan> plans) {
    if (owner != accountId) throw ArgumentError('Checklist account mismatch');
    _plans.removeWhere((_, plan) => plan.customPlanId != null);
    for (final plan in plans) {
      if (plan.customPlanId != null) {
        _plans[workoutChecklistPlanId(plan)] = plan;
      }
    }
  }

  String? _todayOverrideId;
  bool? _todayOverrideAdded;

  /// Authorization still comes from the current dated assignment. Preserve every
  /// stored mark/receipt while refreshing only the permitted override snapshot.
  void registerTodayOverride(String owner, WorkoutPlan? plan) {
    if (owner != accountId || plan?.customPlanId != null) {
      throw ArgumentError('Invalid today-workout owner or origin');
    }
    if (_todayOverrideAdded == true) _plans.remove(_todayOverrideId);
    _todayOverrideId = plan == null ? null : workoutChecklistPlanId(plan);
    _todayOverrideAdded = plan != null && !_plans.containsKey(_todayOverrideId);
    if (plan != null) _plans[_todayOverrideId!] = plan;
  }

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
      final prescriptions = <String, WorkoutPlan>{};
      final started = <String>{};
      final archives = <String, List<dynamic>>{};
      final completions = <String, String>{};
      final confirmed = <String, int>{};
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
        for (final e
            in (data['completions'] as Map<String, dynamic>? ?? {}).entries) {
          final timestamp = e.value as String;
          if (DateTime.tryParse(timestamp) == null) {
            throw const FormatException('Invalid local completion');
          }
          completions[e.key] = timestamp;
        }
        for (final e
            in (data['confirmed'] as Map<String, dynamic>? ?? {}).entries) {
          if (e.value is! int || (e.value as int) <= 0) {
            throw const FormatException('Invalid confirmed receipt');
          }
          confirmed[e.key] = e.value as int;
        }
        for (final row
            in (data['prescriptions'] as Map<String, dynamic>? ?? {}).entries) {
          final plan = WorkoutPlan.fromProgressSnapshot(row.value);
          if (workoutChecklistPlanId(plan) != row.key) {
            throw const FormatException('Prescription identity mismatch');
          }
          // Preserve old prescriptions without authorizing a removed plan.
          prescriptions[row.key] = plan;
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
      _savedPrescriptions = prescriptions;
      _started = started;
      _completions = completions;
      _confirmed = confirmed;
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
    Map<String, List<dynamic>> archives, {
    Map<String, String>? completions,
    Map<String, int>? confirmed,
  }) => jsonEncode({
    'version': 1,
    'account': accountId,
    'day': day.toIso8601String(),
    'active': active,
    'prescriptions': {
      for (final entry in {..._savedPrescriptions, ..._plans}.entries)
        if (entry.key == active ||
            marks.containsKey(entry.key) ||
            started.contains(entry.key))
          entry.key: entry.value.toProgressSnapshot(),
    },
    'marks': {for (final e in marks.entries) e.key: e.value.toList()..sort()},
    'started': started.toList()..sort(),
    'archives': archives,
    'completions': completions ?? _completions,
    'confirmed': confirmed ?? _confirmed,
  });

  bool isLocallyCompleted(WorkoutPlan plan) =>
      ready &&
      plan.customPlanId != null &&
      !plan.isRecovery &&
      _plans.containsKey(workoutChecklistPlanId(plan)) &&
      _validLocalCompletion(workoutChecklistPlanId(plan));

  bool _validLocalCompletion(String id) {
    final timestamp = DateTime.tryParse(_completions[id] ?? '');
    return timestamp != null && workoutLocalDate(timestamp) == today;
  }

  /// Reconcile a valid, exactly scoped 3.7 receipt without inventing a new
  /// completion or timestamp. No other plan/date/account entry is touched.
  Future<bool> reconcileCustomCompletion(
    WorkoutPlan plan, {
    required DateTime date,
    required bool Function() canComplete,
  }) => _serial(() async {
    if (!isLocallyCompleted(plan)) return false;
    return _completeAll(plan, date: date, canComplete: canComplete);
  });

  /// Explicit reopening archives the receipt before removing its active flag.
  /// An optional set is unchecked in the same durable update.
  Future<bool> reopenCustom(
    WorkoutPlan plan, {
    required DateTime date,
    required bool Function() canComplete,
    int? exercise,
    int? set,
  }) => _serial(() async {
    if (_closed ||
        date != today ||
        !ready ||
        !canComplete() ||
        !isLocallyCompleted(plan)) {
      return false;
    }
    final id = workoutChecklistPlanId(plan);
    final nextMarks = {
      for (final e in _marks.entries) e.key: {...e.value},
    };
    if (exercise != null || set != null) {
      if (exercise == null ||
          set == null ||
          exercise < 0 ||
          exercise >= plan.exercises.length ||
          set < 0 ||
          set >= checklistSetCount(plan, exercise)) {
        return false;
      }
      nextMarks[id]?.remove(workoutChecklistSetId(id, exercise, set));
    }
    final nextCompletions = {..._completions}..remove(id);
    final nextArchives = {
      for (final e in _archives.entries) e.key: [...e.value],
    };
    nextArchives.putIfAbsent(id, () => []).add({
      'completionTimestamp': _completions[id],
      'markedSets': (_marks[id] ?? {}).toList()..sort(),
      'archivedAt': clock().toUtc().toIso8601String(),
      'reason': 'explicitly-reopened',
    });
    saving = true;
    _notify();
    try {
      await _storage.set(
        _key(date),
        _document(
          date,
          id,
          nextMarks,
          _started,
          nextArchives,
          completions: nextCompletions,
        ),
      );
      if (_closed) return false;
      _marks = nextMarks;
      _completions = nextCompletions;
      _archives = nextArchives;
      _active = id;
      error = null;
      return true;
    } catch (_) {
      if (!_closed) error = 'Could not reopen this workout. Please retry.';
      return false;
    } finally {
      saving = false;
      _notify();
    }
  });

  /// Only a confirmed, authenticated legacy completion of this exact
  /// prescription can authorize recommended checkmarks. No backend call here.
  CompletedWorkout? confirmedReceiptFor(
    WorkoutPlan plan,
    Iterable<CompletedWorkout> rows, {
    required DateTime date,
    bool allowRecovery = false,
  }) {
    if (date != today ||
        plan.customPlanId != null ||
        (plan.isRecovery && !allowRecovery) ||
        !_plans.containsKey(workoutChecklistPlanId(plan))) {
      return null;
    }
    if (plan.isRecovery) {
      return DailyOverviewData.recoveryReceipt(
        accountId: accountId,
        plan: plan,
        date: date,
        history: rows,
      );
    }
    for (final row in rows) {
      if ((row.id ?? 0) <= 0 ||
          row.authUserId.toString() != accountId ||
          workoutLocalDate(row.completedAt) != date ||
          row.workoutName != plan.title ||
          !DailyOverviewData.isLegacyLog(row)) {
        continue;
      }
      final saved = WorkoutRecordDetails.decode(row.details);
      if (saved.sessionId != null &&
          saved.plannedSeconds == plan.estimatedSeconds &&
          listEquals(saved.exercises, WorkoutRecordDetails.snapshot(plan))) {
        return row;
      }
    }
    return null;
  }

  bool isConfirmedCompleted(WorkoutPlan plan, CompletedWorkout receipt) =>
      ready && _confirmed[workoutChecklistPlanId(plan)] == receipt.id;

  Future<bool> completeCustom(
    WorkoutPlan plan, {
    required DateTime date,
    required bool Function() canComplete,
    bool markRemainingSets = true,
  }) => markRemainingSets
      ? _serial(() => _completeAll(plan, date: date, canComplete: canComplete))
      : _completeCustomReceipt(plan, date: date, canComplete: canComplete);

  // The existing non-iOS receipt-only flow remains available to its callers.
  Future<bool> _completeCustomReceipt(
    WorkoutPlan plan, {
    required DateTime date,
    required bool Function() canComplete,
  }) => _serial(() async {
    if (_closed || date != today) return false;
    if (_date != today) await _load(today);
    final id = workoutChecklistPlanId(plan);
    if (!ready ||
        !canComplete() ||
        plan.customPlanId == null ||
        plan.isRecovery ||
        !_plans.containsKey(id) ||
        _slots(plan).isEmpty) {
      return false;
    }
    if (_completions.containsKey(id)) return true;
    final day = today;
    final next = {..._completions, id: clock().toUtc().toIso8601String()};
    saving = true;
    _notify();
    try {
      await _storage.set(
        _key(day),
        _document(day, id, _marks, _started, _archives, completions: next),
      );
      if (_closed) return false;
      _completions = next;
      error = null;
      return true;
    } catch (_) {
      if (!_closed) error = 'Could not save local completion. Please retry.';
      return false;
    } finally {
      saving = false;
      _notify();
    }
  });

  Future<bool> confirmRecommended(
    WorkoutPlan plan, {
    required DateTime date,
    required CompletedWorkout receipt,
    required bool Function() canComplete,
  }) => _serial(
    () => _completeAll(
      plan,
      date: date,
      receipt: receipt,
      canComplete: canComplete,
    ),
  );

  /// One durable document update publishes all eligible marks and the receipt
  /// together. Old custom receipts keep their original timestamp; merely loading
  /// an old receipt never manufactures marks. Backend rejection never enters here.
  Future<bool> _completeAll(
    WorkoutPlan plan, {
    required DateTime date,
    required bool Function() canComplete,
    CompletedWorkout? receipt,
  }) async {
    if (_closed || date != today) return false;
    if (_date != today) await _load(today);
    final id = workoutChecklistPlanId(plan);
    final custom = plan.customPlanId != null;
    final slots = _slots(plan);
    if (!ready ||
        !canComplete() ||
        plan.isRecovery ||
        !_plans.containsKey(id) ||
        slots.isEmpty ||
        (custom
            ? receipt != null
            : receipt == null ||
                  confirmedReceiptFor(plan, [receipt], date: date) == null)) {
      return false;
    }
    final already = custom
        ? _validLocalCompletion(id)
        : _confirmed[id] == receipt!.id;
    if (already && slots.every((_marks[id] ?? {}).contains)) return true;
    final nextMarks = {
      for (final e in _marks.entries) e.key: {...e.value},
      id: slots,
    };
    final completions = custom
        ? {
            ..._completions,
            id: _validLocalCompletion(id)
                ? _completions[id]!
                : clock().toUtc().toIso8601String(),
          }
        : _completions;
    final confirmed = custom ? _confirmed : {..._confirmed, id: receipt!.id!};
    final archives = {
      for (final e in _archives.entries) e.key: [...e.value],
    };
    if (custom && _completions.containsKey(id) && !_validLocalCompletion(id)) {
      archives.putIfAbsent(id, () => []).add({
        'completionTimestamp': _completions[id],
        'markedSets': (_marks[id] ?? {}).toList()..sort(),
        'archivedAt': clock().toUtc().toIso8601String(),
        'reason': 'receipt-date-mismatch',
      });
    }
    saving = true;
    _notify();
    try {
      await _storage.set(
        _key(date),
        _document(
          date,
          id,
          nextMarks,
          _started,
          archives,
          completions: completions,
          confirmed: confirmed,
        ),
      );
      if (_closed) return false;
      _marks = nextMarks;
      _completions = completions;
      _confirmed = confirmed;
      _archives = archives;
      _active = id;
      error = null;
      return true;
    } catch (_) {
      if (!_closed) {
        error = 'Could not save completion checkmarks. Please retry.';
      }
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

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
