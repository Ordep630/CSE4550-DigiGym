import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:digigym_backend_client/digigym_backend_client.dart'
    show
        CompletedWorkout,
        WorkoutExercisePlan,
        WorkoutSetInput,
        WorkoutFinalizationRequest,
        WorkoutFinalizationReceipt,
        WorkoutFinalizationException,
        WorkoutOutcome,
        WorkoutSetType,
        WorkoutWeightUnit,
        UuidValue;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:digigym_workout/digigym_workout.dart' as policy;

import '../models/workout_session_draft.dart';
import 'workout_submission.dart';

import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show FlutterSecureKeyValueStorage, KeyValueStorage;

import '../models/workout_plan.dart';
import '../models/workout_record_details.dart';
import 'digigym_api.dart';
import 'digigym_data_source.dart';
import 'serverpod_digigym_data_source.dart';

enum WorkoutRemoteSaveState {
  none,
  pending,
  submitting,
  unconfirmed,
  conflict,
  rejected,
  confirmed,
}

enum WorkoutDraftPersistenceState { durable, writing, failed }

enum WorkoutSessionPhase { running, paused, saving, unconfirmed, saved }

/// One session and history view per signed-in app shell. Timers only refresh
/// the presentation and checkpoint storage. The monotonic clock measures time.
class WorkoutSessionController extends ChangeNotifier {
  final String accountId;
  final DigiGymDataSource dataSource;
  final KeyValueStorage _storage;
  final Duration Function() _monotonicNow;
  final VoidCallback? onStreakUpdated;

  /// Optional legacy notification after a durably checkpointed server save.
  /// Restores do not replay it. Reliable progression needs persisted workout
  /// identities; detailed receipts must not use this name/date-only hook.
  final void Function(String workoutName, DateTime completedAt)?
  onWorkoutConfirmed;

  /// Only dismisses a settled legacy saved banner, never a detailed draft.
  final Duration savedBannerDuration;
  final ValueNotifier<List<CompletedWorkout>> _history = ValueNotifier(
    const [],
  );
  ValueListenable<List<CompletedWorkout>> get history => _history;

  WorkoutSessionController({
    required this.accountId,
    DigiGymApi api = digiGymApi,
    DigiGymDataSource? dataSource,
    KeyValueStorage? storage,
    Duration Function()? monotonicNow,
    this.onStreakUpdated,
    this.onWorkoutConfirmed,
    this.savedBannerDuration = const Duration(seconds: 5),
    DateTime Function()? wallNow,
    UuidValue Function()? newUuid,
    this.saveTimeout = const Duration(seconds: 25),
  }) : dataSource = dataSource ?? ServerpodDigiGymDataSource(api: api),
       _storage = storage ?? FlutterSecureKeyValueStorage(null),
       _monotonicNow = monotonicNow ?? _stopwatchClock(),
       _wallNow = wallNow ?? DateTime.now,
       _newUuid = newUuid ?? (() => UuidValue.fromString(const Uuid().v4()));

  static Duration Function() _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  final DateTime Function() _wallNow;
  final UuidValue Function() _newUuid;
  final Duration saveTimeout;
  WorkoutSessionDraft? _detailed;
  WorkoutSessionDraft? _failedDetailed;
  Future<void> _detailedWrites = Future.value();
  Future<void>? _finalizing;
  int _detailedOperations = 0;
  bool _writingDetailed = false;
  String? _detailedError;

  String get _key => 'digigym.workout.session.v1.$accountId';
  bool get _authorized => !_closed && dataSource.ownerId == accountId;
  bool _closed = false;
  bool _ready = false;
  bool get ready => _ready;
  bool get accountAvailable => _authorized;
  bool _storageFailed = false;
  bool get storageFailed => _storageFailed;
  bool _busy = false;
  bool get busy => _busy || _detailedOperations > 0;
  Future<void>? _initialization;
  Future<void> _writes = Future.value();
  Timer? _ticker;
  Timer? _savedDismissTimer;
  String? _notifiedLegacySessionId;
  int _historyRevision = 0;

  String? _id;
  String? _title;
  Map<String, Object?>? _prescription;
  String? _localDate;
  String? get title => _title;
  WorkoutSessionPhase? _phase;
  WorkoutSessionPhase? get phase => _phase;
  bool _timed = false;
  bool get timed => _timed;
  int _plannedMinutes = 0;
  int _plannedSeconds = 0;
  Duration get planned => Duration(seconds: _plannedSeconds);
  double _caloriesBurned = 0;
  List<WorkoutExerciseDetails> _exercises = const [];
  List<WorkoutExerciseDetails> get exercises => _exercises;
  Duration _accumulated = Duration.zero;
  Duration? _segmentStart;
  DateTime? _savedAt;
  bool _streakPending = false;
  bool get streakPending => _streakPending;

  Duration get elapsed {
    final start = _segmentStart;
    return _accumulated +
        (start == null ? Duration.zero : _monotonicNow() - start);
  }

  bool get canStart =>
      _ready &&
      _authorized &&
      !busy &&
      _failedDetailed == null &&
      (_phase == null ||
          (_phase == WorkoutSessionPhase.saved && !_streakPending));

  bool get canDiscard => !busy && (_phase != null || _failedDetailed != null);

  Future<void> initialize() => _initialization ??= _restore();

  Future<void>? _remoteRefresh;
  Future<void> refreshRemote() => _remoteRefresh ??= _refreshRemote()
      .whenComplete(() => _remoteRefresh = null);
  Future<void> _refreshRemote() async {
    await initialize();
    await _writes;
    await _detailedWrites;
    if (!_authorized ||
        busy ||
        _storageFailed ||
        _phase == WorkoutSessionPhase.running) {
      return;
    }
    // Running timers keep their monotonic clock. Their next checkpoint uses the
    // reviewed revision and conflicts if another device has changed the session.
    _busy = true;
    _changed();
    try {
      _initialization = null;
      await initialize();
    } finally {
      _busy = false;
      _changed();
    }
  }

  Future<void> retryStorage() async {
    if (_failedDetailed != null) {
      await _serialDetailed(() async {
        if (_failedDetailed != null) {
          await _commitDetailed(_failedDetailed!.copy());
        }
      });
      return;
    }
    if (isDetailed && _ready) {
      await _checkpointDetailed();
      return;
    }
    if (!_ready) {
      _initialization = null;
      await initialize();
    } else {
      await _persist();
      _scheduleSavedDismiss();
    }
  }

  Future<void> _restore() async {
    try {
      if (!_authorized) return;
      final value = await _storage.get(_key);
      if (!_authorized) return;
      if (value != null) {
        _readDraft(jsonDecode(value));
      } else {
        _phase = null;
        _id = null;
        _detailed = null;
      }
      _ready = true;
      _storageFailed = false;
    } catch (_) {
      _storageFailed = true;
    }
    _changed();
  }

  void _readDraft(Object? value) {
    if (value is! Map) throw const FormatException('Invalid workout session');
    if (value['draftVersion'] == 2) {
      final d = WorkoutSessionDraft.decode(jsonEncode(value));
      _validateDetailed(d);
      if (d.phase == 'running') d.phase = 'paused';
      if (d.phase == 'saving') {
        d.phase = 'unconfirmed';
        d.remoteState = 'unconfirmed';
      }
      _adoptDetailed(d);
      _detailedError = _remoteDetailedError(d);
      return;
    }
    final details = WorkoutRecordDetails.fromJson(value['details']);
    final id = details.sessionId;
    final planned = details.plannedSeconds;
    final title = value['title'];
    final minutes = value['plannedMinutes'];
    final phase = value['phase'];
    final timed = value['timed'];
    if (id == null ||
        planned == null ||
        title is! String ||
        minutes is! int ||
        minutes < 1 ||
        timed is! bool) {
      throw const FormatException('Invalid workout session');
    }
    final restoredPhase = switch (phase) {
      'running' || 'paused' => WorkoutSessionPhase.paused,
      'saving' || 'unconfirmed' => WorkoutSessionPhase.unconfirmed,
      'saved' => WorkoutSessionPhase.saved,
      _ => throw const FormatException('Invalid workout state'),
    };
    final savedAt = value['savedAt'];
    final completed = savedAt is String ? DateTime.tryParse(savedAt) : null;
    if (restoredPhase == WorkoutSessionPhase.saved && completed == null) {
      throw const FormatException('Invalid workout receipt');
    }
    _id = id;
    _title = title;
    _prescription = value['prescription'] == null
        ? null
        : Map<String, Object?>.from(value['prescription'] as Map);
    _localDate = value['localDate'] as String?;
    _plannedSeconds = planned;
    _plannedMinutes = minutes;
    _timed = timed;
    _exercises = details.exercises;
    _caloriesBurned = details.caloriesBurned ?? 0;
    _accumulated = details.activeTime ?? Duration.zero;
    _phase = restoredPhase;
    _savedAt = completed;
    _streakPending = restoredPhase == WorkoutSessionPhase.saved;
  }

  WorkoutRecordDetails _details() => WorkoutRecordDetails(
    sessionId: _id,
    activeTime: _timed ? elapsed : null,
    plannedSeconds: _plannedSeconds,
    caloriesBurned: _caloriesBurned,
    exercises: _exercises,
  );

  Future<bool> _persist() {
    if (isDetailed) return _checkpointDetailed().then((_) => !_storageFailed);
    final phase = _phase;
    final data =
        phase == null || (phase == WorkoutSessionPhase.saved && !_streakPending)
        ? null
        : jsonEncode({
            'title': _title,
            'prescription': _prescription,
            'localDate': _localDate,
            'phase': phase.name,
            'timed': _timed,
            'plannedMinutes': _plannedMinutes,
            'savedAt': _savedAt?.toUtc().toIso8601String(),
            'details': _details().toJson(),
          });
    final writing = _writes.then((_) async {
      try {
        await _storage.set(_key, data);
        _setStorageFailed(false);
        return true;
      } catch (_) {
        _setStorageFailed(true);
        return false;
      }
    });
    _writes = writing.then((_) {});
    return writing;
  }

  void _setStorageFailed(bool value) {
    if (_storageFailed == value || _closed) return;
    _storageFailed = value;
    _changed();
  }

  void _changed() {
    if (!_closed) notifyListeners();
  }

  void _cancelSavedDismiss() {
    _savedDismissTimer?.cancel();
    _savedDismissTimer = null;
  }

  bool get _canDismissSaved =>
      _authorized &&
      !isDetailed &&
      !busy &&
      !_storageFailed &&
      !_streakPending &&
      _phase == WorkoutSessionPhase.saved;

  void _scheduleSavedDismiss() {
    _cancelSavedDismiss();
    if (!_canDismissSaved) return;
    final sessionId = _id;
    final savedAt = _savedAt;
    late final Timer timer;
    timer = Timer(savedBannerDuration, () {
      if (!identical(_savedDismissTimer, timer)) return;
      _savedDismissTimer = null;
      if (_canDismissSaved && _id == sessionId && _savedAt == savedAt) {
        unawaited(discard());
      }
    });
    _savedDismissTimer = timer;
  }

  void _prepare(WorkoutPlan plan, {required bool timed}) {
    _cancelSavedDismiss();
    _detailed = null;
    _failedDetailed = null;
    final random = Random.secure();
    _id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    _title = plan.title;
    _prescription = plan.toProgressSnapshot();
    final now = _wallNow().toLocal();
    _localDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).toIso8601String().split('T').first;
    _plannedMinutes = plan.durationMinutes;
    _plannedSeconds = plan.estimatedSeconds;
    _exercises = WorkoutRecordDetails.snapshot(plan);
    _caloriesBurned = plan.caloriesBurned;
    _timed = timed;
    _accumulated = Duration.zero;
    _savedAt = null;
    _streakPending = false;
    _phase = WorkoutSessionPhase.paused;
  }

  bool _canUse(WorkoutPlan plan) =>
      canStart &&
      !plan.isRecovery &&
      plan.exercises.isNotEmpty &&
      plan.estimatedSeconds > 0;

  void start(WorkoutPlan plan) {
    if (!_canUse(plan)) return;
    _prepare(plan, timed: true);
    resume();
  }

  void resume() {
    if (isDetailed) {
      unawaited(resumeDetailed().catchError(_detailedActionFailed));
      return;
    }
    if (!_authorized ||
        _busy ||
        !_timed ||
        _phase != WorkoutSessionPhase.paused) {
      return;
    }
    _phase = WorkoutSessionPhase.running;
    _segmentStart = _monotonicNow();
    _startTicker();
    _changed();
    unawaited(_persist());
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      _changed();
      if (timer.tick % 5 == 0) unawaited(_persist());
    });
  }

  void _stopClock() {
    _accumulated = elapsed;
    _segmentStart = null;
    _ticker?.cancel();
    _ticker = null;
  }

  void pause() {
    if (isDetailed) {
      unawaited(pauseDetailed().catchError(_detailedActionFailed));
      return;
    }
    if (_phase != WorkoutSessionPhase.running) return;
    _stopClock();
    _phase = WorkoutSessionPhase.paused;
    _changed();
    unawaited(_persist());
  }

  /// The in-process clock keeps running if the OS suspends the UI. If the
  /// process is killed, only the last checkpoint can be trusted.
  void foregroundChanged({required bool foreground}) {
    if (_phase != WorkoutSessionPhase.running) return;
    if (foreground) {
      _startTicker();
      _changed();
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
    unawaited(_persist());
  }

  Future<bool> discard() async {
    if (isDetailed) return _discardDetailed();
    if (!canDiscard || !_authorized) return false;
    _cancelSavedDismiss();
    _busy = true;
    _stopClock();
    final previous = _phase;
    _phase = null;
    _changed();
    final removed = await _persist();
    if (!_closed) {
      if (!removed) {
        _phase = previous == WorkoutSessionPhase.running
            ? WorkoutSessionPhase.paused
            : previous;
      }
      _busy = false;
      _changed();
    }
    return removed;
  }

  /// Retains untimed completion from the existing exercise preview.
  Future<void> markCompleted(
    WorkoutPlan plan, {
    bool allowRecovery = false,
  }) async {
    final explicitRecovery =
        allowRecovery &&
        plan.isRecovery &&
        plan.customPlanId == null &&
        canStart &&
        plan.exercises.isNotEmpty &&
        plan.estimatedSeconds > 0;
    if (!_canUse(plan) && !explicitRecovery) return;
    _prepare(plan, timed: false);
    await finish();
  }

  Future<void> finish() async {
    if (isDetailed) return finishDetailed();
    if (!_authorized ||
        _busy ||
        (_phase != WorkoutSessionPhase.running &&
            _phase != WorkoutSessionPhase.paused)) {
      return;
    }
    _stopClock();
    _phase = WorkoutSessionPhase.saving;
    _busy = true;
    _changed();

    // Never dispatch unless a process restart can see the outstanding save.
    if (!await _persist()) {
      _phase = WorkoutSessionPhase.paused;
      _busy = false;
      _changed();
      return;
    }
    if (!_authorized) return;

    CompletedWorkout receipt;
    try {
      receipt = await dataSource
          .completeWorkout(
            workoutName: _title!,
            durationMinutes: _plannedMinutes,
            details: jsonEncode(_details().toJson()),
          )
          .timeout(const Duration(seconds: 25));
      if (!_authorized) return;
      if (receipt.authUserId.toString() != accountId) {
        throw StateError('Completion receipt belongs to another account');
      }
    } catch (_) {
      if (!_closed) {
        _phase = WorkoutSessionPhase.unconfirmed;
        _busy = false;
        _changed();
      }
      return;
    }
    await _confirm(receipt);
  }

  /// A lost reply may already have committed. Read history to reconcile the
  /// session ID and never send a second completion request for that session.
  Future<void> checkSave() async {
    if (isDetailed) return retryFinalization();
    if (!_authorized || _busy || _phase != WorkoutSessionPhase.unconfirmed) {
      return;
    }
    _busy = true;
    _changed();
    CompletedWorkout? receipt;
    try {
      final rows = await fetchHistory();
      for (final row in rows) {
        if (WorkoutRecordDetails.decode(row.details).sessionId == _id) {
          receipt = row;
          break;
        }
      }
    } catch (_) {
      // Keep the honest unconfirmed state so the user can check again.
    }
    if (!_authorized) return;
    if (receipt == null) {
      _busy = false;
      _changed();
    } else {
      await _confirm(receipt);
    }
  }

  Future<void> _confirm(CompletedWorkout receipt) async {
    final sessionId = _id;
    _savedAt = receipt.completedAt;
    _phase = WorkoutSessionPhase.saved;
    _streakPending = true;
    ++_historyRevision;
    _history.value = List.unmodifiable(
      [receipt, ..._history.value.where((row) => row.id != receipt.id)]
        ..sort((a, b) => b.completedAt.compareTo(a.completedAt)),
    );
    _changed();
    // Persist saved state before notifying: a restart restores it without
    // replaying progression. A failed checkpoint must not dispatch the hook.
    if (await _persist()) _notifyLegacyConfirmation(receipt, sessionId);
    await _writeStreak();
  }

  void _notifyLegacyConfirmation(CompletedWorkout receipt, String? sessionId) {
    final callback = onWorkoutConfirmed;
    if (callback == null ||
        !_authorized ||
        isDetailed ||
        _phase != WorkoutSessionPhase.saved ||
        sessionId == null ||
        _id != sessionId ||
        receipt.authUserId.toString() != accountId ||
        WorkoutRecordDetails.decode(receipt.details).sessionId != sessionId ||
        _notifiedLegacySessionId == sessionId) {
      return;
    }
    _notifiedLegacySessionId = sessionId;
    runZonedGuarded<void>(
      () => callback(receipt.workoutName, receipt.completedAt),
      (error, stack) {
        // Optional progression failures cannot invalidate a confirmed save,
        // including unawaited work started by the existing void callback.
      },
    );
  }

  Future<void> retryStreak() async {
    if (!_authorized || _busy || !_streakPending) return;
    _busy = true;
    _changed();
    await _writeStreak();
  }

  Future<void> _writeStreak() async {
    if (!_authorized) return;
    try {
      await dataSource.recordWorkoutCompletion(_savedAt!);
      if (!_authorized) return;
      _streakPending = false;
      onStreakUpdated?.call();
      await _persist();
    } catch (_) {
      // The receipt is still confirmed and the local retry survives restart.
    }
    if (!_closed) {
      _busy = false;
      _changed();
      _scheduleSavedDismiss();
    }
  }

  Future<List<CompletedWorkout>> fetchHistory() async {
    if (!_authorized) return const [];
    final request = ++_historyRevision;
    final rows = (await dataSource.getWorkoutHistory())
        .where((row) => row.authUserId.toString() == accountId)
        .toList(growable: false);
    if (!_authorized) return const [];
    if (request == _historyRevision) _history.value = List.unmodifiable(rows);
    return rows;
  }

  Future<void> refreshHistory() async {
    try {
      await fetchHistory();
    } catch (_) {
      // Keep the last confirmed calendar. History shows its own load errors.
    }
  }

  Future<int> deleteHistory(List<int> ids) async {
    if (!_authorized) return 0;
    final deleted = await dataSource.deleteWorkoutHistory(ids);
    if (!_authorized) return 0;
    if (deleted == ids.toSet().length) {
      ++_historyRevision;
      _history.value = List.unmodifiable(
        _history.value.where((row) => !ids.contains(row.id)),
      );
    }
    await refreshHistory();
    if (_authorized && dataSource.historyDeletionAffectsStreak) {
      onStreakUpdated?.call();
    }
    return deleted;
  }

  Future<void> prepareLogout() async {
    _cancelSavedDismiss();
    if (isDetailed) {
      await _serialDetailed(() async {
        if (_failedDetailed != null) {
          throw StateError(
            'Retry local storage or explicitly discard the unsaved change before logging out.',
          );
        }
        if (_canEditDetailed) {
          final d = _detailed!.copy();
          _checkpointActivity(d);
          d.phase = 'paused';
          if (!await _commitDetailed(d)) {
            throw StateError(
              'Workout pause was not durably saved. Retry before logging out.',
            );
          }
        }
      });
      return;
    }
    if (_phase == WorkoutSessionPhase.running) {
      _stopClock();
      _phase = WorkoutSessionPhase.paused;
      _changed();
      await _persist();
    } else {
      await _writes;
    }
  }

  DetailedWorkoutDataSource? get _detailedSource {
    final source = dataSource;
    if (source is! DetailedWorkoutDataSource) return null;
    final detailed = source as DetailedWorkoutDataSource;
    return detailed.supportsDetailedWorkouts ? detailed : null;
  }

  bool get supportsDetailedWorkouts => _detailedSource != null;
  bool get isDetailed => _detailed != null || _failedDetailed != null;
  UuidValue? get clientSessionId => _detailed?.activity.clientSessionId;
  UuidValue? get currentExerciseId => _detailed?.currentExerciseId == null
      ? null
      : UuidValue.fromString(_detailed!.currentExerciseId!);
  List<WorkoutExercisePlan> get exercisePrescriptions => List.unmodifiable(
    _detailed?.copy().activity.exercises ?? <WorkoutExercisePlan>[],
  );
  List<WorkoutSetInput> get recordedSets =>
      List.unmodifiable(_detailed?.copy().activity.sets ?? <WorkoutSetInput>[]);
  WorkoutFinalizationReceipt? get finalizationReceipt =>
      _detailed?.copy().receipt;
  String? get pendingFinalizationJson => _detailed?.pendingJson;
  WorkoutRemoteSaveState get remoteSaveState =>
      WorkoutRemoteSaveState.values.byName(_detailed?.remoteState ?? 'none');
  WorkoutDraftPersistenceState get draftPersistenceState => _storageFailed
      ? WorkoutDraftPersistenceState.failed
      : _writingDetailed
      ? WorkoutDraftPersistenceState.writing
      : WorkoutDraftPersistenceState.durable;
  String? get detailedError => _detailedError;

  /// Null for legacy sessions. Preview is self-reported, not verified exercise.
  policy.WorkoutAssessment? get recordedProgress {
    final draft = _detailed;
    if (draft == null) return null;
    final input = workoutSubmission(draft.activity);
    return policy.WorkoutFinalizationRules.progress(
      input.exercises,
      input.sets,
    );
  }

  WorkoutOutcome? get recordedOutcome =>
      finalizationReceipt?.outcome ??
      (recordedProgress == null
          ? null
          : WorkoutOutcome.values.byName(recordedProgress!.outcome.name));

  Future<T> _serialDetailed<T>(Future<T> Function() action) {
    final done = Completer<T>();
    _detailedOperations++;
    _changed();
    _detailedWrites = _detailedWrites.then((_) async {
      try {
        done.complete(await action());
      } catch (e, st) {
        done.completeError(e, st);
      } finally {
        _detailedOperations--;
        _changed();
      }
    });
    return done.future;
  }

  bool get _canEditDetailed =>
      _authorized &&
      _ready &&
      _failedDetailed == null &&
      _detailed != null &&
      _detailed!.pendingJson == null;

  void _checkpointActivity(WorkoutSessionDraft d) {
    final end = _wallNow();
    d.activity.endedAt = end.toUtc();
    d.activity.activeMilliseconds = elapsed.inMilliseconds;
    d.activity.completionLocalDay = DigiGymApi.localDay(end);
    d.activity.completionUtcOffsetMinutes = end.timeZoneOffset.inMinutes;
  }

  void _validateDetailed(WorkoutSessionDraft d) {
    if (d.ownerId != accountId) {
      throw StateError('Workout draft belongs to another account');
    }
    policy.WorkoutFinalizationRules.assess(
      workoutSubmission(d.activity),
      now: _wallNow(),
    );
    if (d.currentExerciseId != null &&
        !d.activity.exercises.any(
          (e) => e.clientExerciseId.toString() == d.currentExerciseId,
        )) {
      throw const FormatException('Unknown active exercise');
    }
    if (!WorkoutRemoteSaveState.values.any((e) => e.name == d.remoteState) ||
        !WorkoutSessionPhase.values.any((e) => e.name == d.phase)) {
      throw const FormatException('Invalid draft state');
    }
    final pending = d.pendingJson;
    final active = d.phase == 'running' || d.phase == 'paused';
    if (pending == null &&
        (!active || d.remoteState != 'none' || d.receipt != null)) {
      throw const FormatException('Inconsistent active draft state');
    }
    if (pending != null &&
        (active ||
            (d.phase == 'saved') != (d.receipt != null) ||
            (d.phase == 'saved') != (d.remoteState == 'confirmed'))) {
      throw const FormatException('Inconsistent pending draft state');
    }
    if (pending != null) {
      final frozen = WorkoutFinalizationRequest.fromJson(
        jsonDecode(pending) as Map<String, dynamic>,
      );
      if (jsonEncode(frozen.toJson()) != jsonEncode(d.activity.toJson())) {
        throw const FormatException(
          'Pending workout differs from frozen activity',
        );
      }
    }
    if ((d.phase == 'saving' ||
            d.phase == 'unconfirmed' ||
            d.phase == 'saved') &&
        pending == null) {
      throw const FormatException('Missing pending workout');
    }
    if (d.phase == 'saved' && d.receipt == null) {
      throw const FormatException('Missing finalization receipt');
    }
    if (d.receipt != null) _validateReceipt(d, d.receipt!);
    for (final e in d.events.values) {
      policy.WorkoutFinalizationRules.uuid(e.setId);
      jsonDecode(e.signature);
    }
    for (final s in d.activity.sets) {
      if ((d.nextOrders[s.clientExerciseId.toString()] ?? 0) <= s.setOrder) {
        throw const FormatException('Invalid next set order');
      }
    }
  }

  void _adoptDetailed(WorkoutSessionDraft d) {
    final keepRunning =
        _phase == WorkoutSessionPhase.running &&
        d.phase == 'running' &&
        _segmentStart != null;
    _detailed = d.copy();
    _id = d.activity.clientSessionId.toString();
    _title = d.activity.workoutName;
    _plannedSeconds = d.activity.plannedSeconds ?? 0;
    _plannedMinutes = (_plannedSeconds / 60).ceil();
    _exercises = List.unmodifiable(
      d.activity.exercises.map(
        (e) => (
          name: e.name,
          sets: e.plannedSetCount?.toString() ?? '',
          description: '',
        ),
      ),
    );
    _timed = true;
    _streakPending = false;
    _phase = WorkoutSessionPhase.values.byName(d.phase);
    if (!keepRunning) {
      _accumulated = Duration(milliseconds: d.activity.activeMilliseconds);
      _segmentStart = _phase == WorkoutSessionPhase.running
          ? _monotonicNow()
          : null;
    }
    if (_phase == WorkoutSessionPhase.running) {
      _startTicker();
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
    _changed();
  }

  Future<bool> _commitDetailed(WorkoutSessionDraft d) async {
    if (!_authorized) return false;
    _validateDetailed(d);
    _writingDetailed = true;
    _changed();
    try {
      await _storage.set(_key, d.encode());
      if (!_authorized) return false;
      if (_failedDetailed != null) {
        _detailedError = _remoteDetailedError(d);
      }
      _failedDetailed = null;
      _storageFailed = false;
      _adoptDetailed(d);
      return true;
    } catch (_) {
      if (_authorized) {
        _failedDetailed = d.copy();
        _storageFailed = true;
        _detailedError = 'Local storage failed. Retry storage before continuing; the latest action is not safely saved.';
        _changed();
      }
      return false;
    } finally {
      _writingDetailed = false;
      _changed();
    }
  }

  /// Explicit opt-in. Existing Workout UI continues to call legacy start().
  /// The caller supplies Stage 1A prescriptions; no inferred loads or fake sets.
  Future<bool> startDetailedSession({
    required String workoutName,
    required List<WorkoutExercisePlan> originalPlan,
    int? plannedSeconds,
    double? planCalorieEstimate,
  }) => _serialDetailed(() async {
    if (!_ready ||
        !_authorized ||
        _detailedSource == null ||
        _failedDetailed != null ||
        (_phase != null && _phase != WorkoutSessionPhase.saved) ||
        _streakPending) {
      return false;
    }
    await _writes;
    final now = _wallNow();
    final d = WorkoutSessionDraft(
      ownerId: accountId,
      activity: WorkoutFinalizationRequest(
        clientSessionId: _newUuid(),
        workoutName: workoutName,
        startedAt: now.toUtc(),
        endedAt: now.toUtc(),
        activeMilliseconds: 0,
        plannedSeconds: plannedSeconds,
        completionLocalDay: DigiGymApi.localDay(now),
        completionUtcOffsetMinutes: now.timeZoneOffset.inMinutes,
        exercises: originalPlan
            .map(
              (e) => WorkoutExercisePlan.fromJson(
                jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>,
              ),
            )
            .toList(),
        sets: [],
        planCalorieEstimate: planCalorieEstimate,
      ),
      phase: 'running',
    );
    if (d.activity.exercises.any((e) => !e.originalPrescription)) {
      throw ArgumentError(
        'The starting snapshot must contain only original prescriptions',
      );
    }
    d.currentExerciseId = d.activity.exercises.firstOrNull?.clientExerciseId
        .toString();
    _detailedError = null;
    return _commitDetailed(d);
  });

  Future<bool> _editDetailed(void Function(WorkoutSessionDraft) edit) =>
      _serialDetailed(() async {
        if (!_canEditDetailed) return false;
        final d = _detailed!.copy();
        _checkpointActivity(d);
        edit(d);
        _detailedError = null;
        return _commitDetailed(d);
      });

  Future<bool> selectExercise(UuidValue exerciseId) => _editDetailed((d) {
    if (!d.activity.exercises.any((e) => e.clientExerciseId == exerciseId)) {
      throw ArgumentError('Unknown exercise');
    }
    d.currentExerciseId = exerciseId.toString();
  });

  Future<bool> advanceExercise() => _editDetailed((d) {
    final i = d.activity.exercises.indexWhere(
      (e) => e.clientExerciseId.toString() == d.currentExerciseId,
    );
    if (i + 1 < d.activity.exercises.length) {
      d.currentExerciseId = d.activity.exercises[i + 1].clientExerciseId
          .toString();
    }
  });

  /// Adding or skipping work never rewrites the original prescription.
  Future<bool> addAdditionalExercise(WorkoutExercisePlan exercise) =>
      _editDetailed((d) {
        if (exercise.originalPrescription) {
          throw ArgumentError(
            'Additional exercise cannot replace the original plan',
          );
        }
        final copy = WorkoutExercisePlan.fromJson(
          jsonDecode(jsonEncode(exercise.toJson())) as Map<String, dynamic>,
        );
        copy.exerciseOrder = d.activity.exercises.length;
        d.activity.exercises.add(copy);
      });

  /// UI event IDs must survive repeated taps/rebuilds for one logical action.
  /// A tombstone prevents delayed duplicate events from resurrecting undone sets.
  Future<UuidValue?> recordSet({
    required String eventId,
    required UuidValue exerciseId,
    WorkoutSetType setType = WorkoutSetType.work,
    int? prescribedSlot,
    bool extra = false,
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    WorkoutWeightUnit? weightUnit,
    DateTime? completedAt,
    String? notes,
    double? effort,
  }) => _serialDetailed(() async {
    if (!_canEditDetailed) return null;
    if (eventId.trim().isEmpty || eventId.length > 200) {
      throw ArgumentError('A stable UI event identity is required');
    }
    final signature = jsonEncode([
      exerciseId.toString(),
      setType.name,
      prescribedSlot,
      extra,
      repetitions,
      durationSeconds,
      distanceMeters,
      weight,
      weightUnit?.name,
      completedAt?.toUtc().toIso8601String(),
      notes,
      effort,
    ]);
    final previous = _detailed!.events[eventId];
    if (previous != null) {
      if (previous.signature != signature) {
        throw ArgumentError(
          'A set event cannot be reused with different input',
        );
      }
      return _detailed!.activity.sets.any(
            (s) => s.clientSetId.toString() == previous.setId,
          )
          ? UuidValue.fromString(previous.setId)
          : null;
    }
    if (_detailed!.events.length >= 5000) {
      throw StateError('This session has reached its set event limit');
    }
    final d = _detailed!.copy();
    _checkpointActivity(d);
    final exercise = d.activity.exercises
        .where((e) => e.clientExerciseId == exerciseId)
        .firstOrNull;
    if (exercise == null) throw ArgumentError('Unknown exercise');
    var slot = prescribedSlot;
    if (extra && slot != null) {
      throw ArgumentError('Extra sets cannot claim prescribed slots');
    }
    if (slot == null &&
        !extra &&
        setType == WorkoutSetType.work &&
        exercise.originalPrescription &&
        exercise.plannedSetCount != null) {
      final used = d.activity.sets
          .where((s) => s.clientExerciseId == exerciseId)
          .map((s) => s.prescribedSlot)
          .toSet();
      for (var n = 1; n <= exercise.plannedSetCount!; n++) {
        if (!used.contains(n)) {
          slot = n;
          break;
        }
      }
    }
    final id = _newUuid();
    final key = exerciseId.toString();
    final order = d.nextOrders[key] ?? 0;
    d.nextOrders[key] = order + 1;
    d.activity.sets.add(
      WorkoutSetInput(
        clientExerciseId: exerciseId,
        clientSetId: id,
        setOrder: order,
        setType: setType,
        prescribedSlot: slot,
        repetitions: repetitions,
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        weight: weight,
        weightUnit: weightUnit,
        completedAt: (completedAt ?? _wallNow()).toUtc(),
        notes: notes,
        effort: effort,
      ),
    );
    // Capture after the completion instant, even when an injected clock advances.
    _checkpointActivity(d);
    d.events[eventId] = (setId: id.toString(), signature: signature);
    _detailedError = null;
    return await _commitDetailed(d) ? id : null;
  });

  /// Replaces actual values; identity, ordering and original slot are retained.
  Future<bool> correctSet(
    UuidValue setId, {
    int? repetitions,
    int? durationSeconds,
    double? distanceMeters,
    double? weight,
    WorkoutWeightUnit? weightUnit,
    DateTime? completedAt,
    WorkoutSetType? setType,
    String? notes,
    double? effort,
  }) => _editDetailed((d) {
    final s = d.activity.sets.where((s) => s.clientSetId == setId).firstOrNull;
    if (s == null) throw ArgumentError('Unknown set');
    s.repetitions = repetitions;
    s.durationSeconds = durationSeconds;
    s.distanceMeters = distanceMeters;
    s.weight = weight;
    s.weightUnit = weightUnit;
    s.notes = notes;
    s.effort = effort;
    if (completedAt != null) s.completedAt = completedAt.toUtc();
    if (setType != null) {
      s.setType = setType;
      if (setType == WorkoutSetType.warmUp) s.prescribedSlot = null;
    }
  });

  Future<bool> undoSet(UuidValue setId) => _editDetailed((d) {
    d.activity.sets.removeWhere((s) => s.clientSetId == setId);
  });
  Future<bool> pauseDetailed() => _editDetailed((d) {
    d.phase = 'paused';
  });
  Future<bool> resumeDetailed() => _editDetailed((d) {
    d.phase = 'running';
  });

  String? _remoteDetailedError(WorkoutSessionDraft d) =>
      switch (d.remoteState) {
        'conflict' => 'The server has a different immutable payload for this session. Recorded data has been retained for recovery.',
        'rejected' => 'The server rejected this immutable request. Recorded data is retained; recovery is required before retrying.',
        'unconfirmed' => 'Save not confirmed. Recorded data and the exact pending request are retained; retry safely.',
        _ => null,
      };

  bool _detailedActionFailed(Object error) {
    _detailedError =
        'Could not save this workout change. The last durable draft is retained: $error';
    _changed();
    return false;
  }

  Future<void> _checkpointDetailed() => _serialDetailed(() async {
    if (!_canEditDetailed) return;
    try {
      final d = _detailed!.copy();
      _checkpointActivity(d);
      await _commitDetailed(d);
    } catch (e) {
      _detailedActionFailed(e);
    }
  });

  Future<bool> _discardDetailed() => _serialDetailed(() async {
    if (!_authorized || !isDetailed) return false;
    try {
      await _storage.set(_key, null);
      if (!_authorized) return false;
      _stopClock();
      _phase = null;
      _id = null;
      _title = null;
      _detailed = null;
      _failedDetailed = null;
      _storageFailed = false;
      _detailedError = null;
      _changed();
      return true;
    } catch (_) {
      _storageFailed = true;
      _detailedError = 'Could not discard the local draft. Retry discard.';
      _changed();
      return false;
    }
  });

  void _validateReceipt(WorkoutSessionDraft d, WorkoutFinalizationReceipt r) {
    if (r.clientSessionId != d.activity.clientSessionId ||
        r.historyId < 1 ||
        r.completionPolicyVersion !=
            policy.WorkoutFinalizationRules.policyVersion) {
      throw StateError('Invalid workout finalization receipt');
    }
    final a = policy.WorkoutFinalizationRules.assess(
      workoutSubmission(d.activity),
      now: _wallNow(),
    );
    if (r.outcome.name != a.outcome.name ||
        r.prescribedWorkUnits != a.prescribed ||
        r.completedPrescribedWorkUnits != a.completed ||
        r.recordedCompletion != a.progress ||
        r.activityEligible != a.activityEligible ||
        r.planCompletionEligible != a.planCompletionEligible) {
      throw StateError(
        'Finalization receipt does not match the recorded activity',
      );
    }
  }

  /// Coalesces Finish/retry interactions. The pending bytes are never rebuilt.
  Future<void> finishDetailed() => _finalizing ??=
      _serialDetailed(() async {
        if (!_authorized ||
            _failedDetailed != null ||
            _detailed == null ||
            _detailedSource == null ||
            _detailed!.receipt != null) {
          return;
        }
        var d = _detailed!.copy();
        if (d.pendingJson == null) {
          _checkpointActivity(d);
          d.phase = 'saving';
          d.remoteState = 'pending';
          d.pendingJson = jsonEncode(d.activity.toJson());
          if (utf8.encode(d.pendingJson!).length > 1000000) {
            throw ArgumentError('Workout payload is too large');
          }
          if (!await _commitDetailed(d)) return;
        }
        await _submitDetailed();
      }).whenComplete(() {
        _finalizing = null;
      });

  Future<void> retryFinalization() => finishDetailed();

  Future<void> _submitDetailed() async {
    if (!_authorized || _detailedSource == null) return;
    final d = _detailed!.copy();
    d.phase = 'saving';
    d.remoteState = 'submitting';
    if (!await _commitDetailed(d)) return;
    try {
      final source = _detailedSource!;
      // A UUID-only lookup has no payload digest. Replay the exact immutable
      // request even when a receipt exists, so conflicting payloads are rejected.
      final found = await source
          .getFinalizationReceipt(d.activity.clientSessionId)
          .timeout(saveTimeout);
      if (!_authorized) return;
      if (found != null &&
          found.clientSessionId != d.activity.clientSessionId) {
        throw StateError('Receipt belongs to another workout');
      }
      final request = WorkoutFinalizationRequest.fromJson(
        jsonDecode(d.pendingJson!) as Map<String, dynamic>,
      );
      final receipt = await source
          .finalizeWorkout(request)
          .timeout(saveTimeout);
      if (!_authorized) return;
      _validateReceipt(d, receipt);
      d.receipt = receipt;
      d.phase = 'saved';
      d.remoteState = 'confirmed';
      _detailedError = null;
      if (!await _commitDetailed(d)) return;
      // History enrichment is read-only and cannot turn a confirmed receipt
      // into a failed save. Deleted history must not be resurrected.
      try {
        final activity = await source
            .getWorkoutActivity(receipt.historyId)
            .timeout(saveTimeout);
        if (_authorized &&
            activity != null &&
            activity.workout.authUserId.toString() == accountId &&
            activity.workout.id == receipt.historyId) {
          ++_historyRevision;
          _history.value = List.unmodifiable(
            [
              activity.workout,
              ..._history.value.where((w) => w.id != receipt.historyId),
            ]..sort((a, b) => b.completedAt.compareTo(a.completedAt)),
          );
        }
      } catch (_) {
        /* The durable receipt remains authoritative. */
      }
      // No legacy recordCompletion(): eligibility is not a reward award.
    } catch (e) {
      if (!_authorized) return;
      d.phase = 'unconfirmed';
      d.remoteState = e is WorkoutFinalizationException
          ? e.code == 'conflict'
                ? 'conflict'
                : 'rejected'
          : 'unconfirmed';
      _detailedError = _remoteDetailedError(d);
      await _commitDetailed(d);
    }
  }

  @override
  void dispose() {
    _closed = true;
    if (_phase == WorkoutSessionPhase.running) {
      _stopClock();
      _phase = WorkoutSessionPhase.paused;
      if (!isDetailed) unawaited(_persist());
    }
    _ticker?.cancel();
    _cancelSavedDismiss();
    _history.dispose();
    super.dispose();
  }
}
