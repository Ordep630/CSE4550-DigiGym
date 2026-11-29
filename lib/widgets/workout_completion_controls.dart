import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout;

import '../models/workout_checklist.dart';
import '../models/workout_record_details.dart';

import '../models/workout_plan.dart';
import '../services/workout_session_controller.dart';
import '../services/workout_checklist_controller.dart';
import 'workout_glass_card.dart';
import 'duo_layout.dart';
import '../theme/digigym_dashboard_theme.dart';
import 'workout_confirmation_dialog.dart';
import 'workout_session_controls.dart';

/// The existing explicit, untimed completion path, shared by inline exercises
/// and their detail page. Local checkmarks never invoke this action.
class WorkoutCompletionControls extends StatefulWidget {
  final WorkoutPlan plan;
  final WorkoutSessionController session;
  final WorkoutChecklistController? checklist;
  final DateTime? date;
  final bool Function() canRecord;
  final bool allowRecoveryCompletion;
  const WorkoutCompletionControls({
    super.key,
    required this.plan,
    required this.session,
    required this.canRecord,
    this.checklist,
    this.date,
    this.allowRecoveryCompletion = false,
  });
  @override
  State<WorkoutCompletionControls> createState() =>
      _WorkoutCompletionControlsState();
}

class _WorkoutCompletionControlsState extends State<WorkoutCompletionControls> {
  bool _queued = false;
  bool _syncing = false;
  bool _confirming = false;
  String? _attempted;
  String? _recoveryError;
  bool get _recoveryCompletion =>
      widget.allowRecoveryCompletion &&
      widget.plan.isRecovery &&
      widget.plan.customPlanId == null &&
      !kIsWeb &&
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.poseOf(context) != null &&
      DuoLayout.regionsOf(context) != null;
  Color get _recoveryColor => Theme.of(context).brightness == Brightness.light
      ? const Color(0xFF5C6873)
      : const Color(0xFF9CA8B3);
  DateTime get date => widget.date ?? widget.checklist!.today;
  CompletedWorkout? get receipt =>
      widget.checklist == null ||
          !widget.session.accountAvailable ||
          widget.session.accountId != widget.checklist!.accountId
      ? null
      : widget.checklist!.confirmedReceiptFor(
          widget.plan,
          widget.session.history.value,
          date: date,
          allowRecovery: _recoveryCompletion,
        );
  void _listen(bool add, WorkoutCompletionControls w) {
    for (final source in [w.session, w.session.history, ?w.checklist]) {
      if (add) {
        source.addListener(_changed);
      } else {
        source.removeListener(_changed);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _listen(true, widget);
    _queueSync();
  }

  @override
  void didUpdateWidget(WorkoutCompletionControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    _listen(false, oldWidget);
    _listen(true, widget);
    if (workoutChecklistPlanId(oldWidget.plan) !=
            workoutChecklistPlanId(widget.plan) ||
        oldWidget.date != widget.date ||
        oldWidget.checklist != widget.checklist) {
      _attempted = null;
      _recoveryError = null;
    }
    _queueSync();
  }

  @override
  void dispose() {
    _listen(false, widget);
    super.dispose();
  }

  void _changed() {
    if (mounted) {
      setState(() {});
      _queueSync();
    }
  }

  void _queueSync() {
    if (_queued ||
        widget.checklist == null ||
        (widget.allowRecoveryCompletion && widget.plan.isRecovery)) {
      return;
    }
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) unawaited(_sync());
    });
  }

  Future<void> _sync({bool force = false}) async {
    if (_recoveryCompletion) return; // Recovery has a receipt, never set marks.
    final c = widget.checklist;
    final row = receipt;
    if (_syncing ||
        c == null ||
        row == null ||
        !c.ready ||
        !widget.canRecord()) {
      return;
    }
    final token = '${row.id}:${workoutChecklistPlanId(widget.plan)}:$date';
    if (!force &&
        (c.isConfirmedCompleted(widget.plan, row) || _attempted == token)) {
      return;
    }
    _attempted = token;
    _syncing = true;
    try {
      await c.confirmRecommended(
        widget.plan,
        date: date,
        receipt: row,
        canComplete: widget.canRecord,
      );
    } finally {
      _syncing = false;
    }
  }

  Future<void> _complete() async {
    if (_confirming ||
        !widget.canRecord() ||
        widget.session.busy ||
        widget.checklist!.saving) {
      return;
    }
    if (receipt != null) {
      await _sync(force: true);
      return;
    }
    setState(() {
      _confirming = true;
      _recoveryError = null;
    });
    try {
      if (_recoveryCompletion) {
        // Reopening or a delayed initial history load must not submit a second
        // recovery completion. Failure to verify history leaves the action safe.
        try {
          final rows = await widget.session.fetchHistory();
          if (!mounted || !widget.canRecord()) return;
          final existing = widget.checklist!.confirmedReceiptFor(
            widget.plan,
            rows,
            date: date,
            allowRecovery: true,
          );
          if (existing != null) return;
        } catch (_) {
          if (mounted) {
            setState(
              () => _recoveryError = 'Could not verify existing completions. Please retry before completing this workout.',
            );
          }
          return;
        }
      } else if (!await confirmWorkoutCompletion(context)) {
        return;
      }
      if (!mounted || !widget.canRecord()) return;
      if (widget.session.canStart) {
        await widget.session.markCompleted(
          widget.plan,
          allowRecovery: _recoveryCompletion,
        );
      } else if (_samePending) {
        await widget.session.finish();
      }
      if (mounted) await _sync(force: true);
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  bool get _samePending =>
      widget.session.phase == WorkoutSessionPhase.paused &&
      widget.session.title == widget.plan.title &&
      listEquals(
        widget.session.exercises,
        WorkoutRecordDetails.snapshot(widget.plan),
      );
  @override
  Widget build(BuildContext context) {
    final c = widget.checklist;
    if (c == null) {
      return _LegacyCompletionControls(
        plan: widget.plan,
        session: widget.session,
        canRecord: widget.canRecord,
      );
    }
    if (!widget.canRecord()) return const SizedBox.shrink();
    final row = receipt;
    if (row != null) {
      final applied =
          _recoveryCompletion || c.isConfirmedCompleted(widget.plan, row);
      final full =
          _recoveryCompletion || c.progressFor(widget.plan).fraction == 1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CompletionStatus(
            key: const ValueKey('recommended-workout-completed'),
            local: false,
            pending: !applied,
            color: _recoveryCompletion ? _recoveryColor : null,
          ),
          if (!applied || !full)
            TextButton(
              key: const ValueKey('retry-completion-checkmarks'),
              onPressed: c.ready && !c.saving ? () => _sync(force: true) : null,
              child: Text(applied ? 'Mark remaining sets' : 'Retry checkmarks'),
            ),
          if (widget.session.streakPending)
            TextButton(
              onPressed: widget.session.busy
                  ? null
                  : widget.session.retryStreak,
              child: const Text('Retry streak update'),
            ),
        ],
      );
    }
    if (widget.session.canStart || _samePending) {
      final button = _completionButton(
        key: const ValueKey('complete-workout-button'),
        color: _recoveryCompletion ? _recoveryColor : null,
        foregroundColor: _recoveryCompletion
            ? DigiGymSurfaces.of(context).onAccent
            : null,
        label: _recoveryCompletion
            ? 'Mark Workout Complete'
            : 'Mark Workout as Completed',
        onPressed: c.ready && !c.saving && !widget.session.busy && !_confirming
            ? _complete
            : null,
      );
      if (_recoveryError == null) return button;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          button,
          const SizedBox(height: 8),
          Text(
            _recoveryError!,
            key: const ValueKey('recovery-completion-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      );
    }
    return WorkoutSessionControls(
      session: widget.session,
      showTimingControls: false,
    );
  }
}

class _LegacyCompletionControls extends StatelessWidget {
  final WorkoutPlan plan;
  final WorkoutSessionController session;
  final bool Function() canRecord;
  const _LegacyCompletionControls({
    required this.plan,
    required this.session,
    required this.canRecord,
  });
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (session.phase != null)
          WorkoutGlassCard(
            child: WorkoutSessionControls(
              session: session,
              showTimingControls: false,
            ),
          ),
        if (session.canStart &&
            (session.phase != WorkoutSessionPhase.saved ||
                session.title != plan.title))
          FilledButton.icon(
            key: const ValueKey('complete-workout-button'),
            onPressed: canRecord()
                ? () {
                    if (canRecord()) session.markCompleted(plan);
                  }
                : null,
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Mark Workout as Completed'),
          ),
        if (session.storageFailed && !session.ready)
          TextButton(
            onPressed: session.retryStorage,
            child: const Text('Retry loading workout session'),
          ),
      ],
    ),
  );
}

/// Same explicit action appearance; persistence stays in the daily checklist.
class LocalWorkoutCompletionControls extends StatefulWidget {
  final WorkoutPlan plan;
  final WorkoutChecklistController checklist;
  final bool Function() canComplete;
  final DateTime date;
  const LocalWorkoutCompletionControls({
    super.key,
    required this.plan,
    required this.checklist,
    required this.canComplete,
    required this.date,
  });
  @override
  State<LocalWorkoutCompletionControls> createState() =>
      _LocalCompletionState();
}

class _LocalCompletionState extends State<LocalWorkoutCompletionControls> {
  bool _confirming = false;
  bool _queued = false;
  String? _repairAttempt;
  @override
  void initState() {
    super.initState();
    widget.checklist.addListener(_changed);
  }

  @override
  void didUpdateWidget(LocalWorkoutCompletionControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checklist != widget.checklist) {
      oldWidget.checklist.removeListener(_changed);
      widget.checklist.addListener(_changed);
    }
    if (oldWidget.date != widget.date ||
        workoutChecklistPlanId(oldWidget.plan) !=
            workoutChecklistPlanId(widget.plan)) {
      _repairAttempt = null;
    }
  }

  @override
  void dispose() {
    widget.checklist.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _repairLater() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _queued = false;
      if (!mounted || !widget.canComplete()) return;
      final token = '${widget.date}:${workoutChecklistPlanId(widget.plan)}';
      if (_repairAttempt == token) return;
      _repairAttempt = token;
      await widget.checklist.reconcileCustomCompletion(
        widget.plan,
        date: widget.date,
        canComplete: widget.canComplete,
      );
    });
  }

  Future<void> _complete() async {
    if (_confirming || !widget.canComplete() || widget.checklist.saving) return;
    setState(() => _confirming = true);
    try {
      if (!await confirmWorkoutCompletion(context) ||
          !mounted ||
          !widget.canComplete()) {
        return;
      }
      await widget.checklist.completeCustom(
        widget.plan,
        date: widget.date,
        canComplete: widget.canComplete,
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _reopen() async {
    if (_confirming || widget.checklist.saving || !widget.canComplete()) return;
    setState(() => _confirming = true);
    try {
      if (!await confirmReopenWorkout(context) ||
          !mounted ||
          !widget.canComplete()) {
        return;
      }
      await widget.checklist.reopenCustom(
        widget.plan,
        date: widget.date,
        canComplete: widget.canComplete,
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.checklist;
    if (Theme.of(context).platform != TargetPlatform.iOS) {
      return _LegacyLocalCompletionControls(
        plan: widget.plan,
        checklist: c,
        canComplete: widget.canComplete,
        date: widget.date,
      );
    }
    if (!widget.canComplete()) return const SizedBox.shrink();
    final enabled = c.ready && !c.saving && !_confirming;
    if (c.isLocallyCompleted(widget.plan)) {
      final pending = c.progressFor(widget.plan).fraction < 1;
      if (pending && enabled) _repairLater();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CompletionStatus(
            key: const ValueKey('custom-workout-completed'),
            local: true,
            pending: pending,
          ),
          if (pending && c.error != null)
            TextButton(
              onPressed: enabled
                  ? () => c.reconcileCustomCompletion(
                      widget.plan,
                      date: widget.date,
                      canComplete: widget.canComplete,
                    )
                  : null,
              child: const Text('Retry checkmarks'),
            ),
          TextButton(
            key: const ValueKey('reopen-custom-workout'),
            onPressed: enabled ? _reopen : null,
            child: const Text('Reopen Workout'),
          ),
        ],
      );
    }
    return _completionButton(
      key: const ValueKey('complete-custom-workout-button'),
      onPressed: enabled ? _complete : null,
    );
  }
}

Widget _completionButton({
  required Key key,
  required VoidCallback? onPressed,
  Color? color,
  Color? foregroundColor,
  String label = 'Mark Workout as Completed',
}) => FilledButton.icon(
  key: key,
  onPressed: onPressed,
  style: color == null
      ? null
      : FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: foregroundColor,
        ),
  icon: const Icon(Icons.flag_outlined),
  label: Text(label),
);

class _CompletionStatus extends StatelessWidget {
  final bool local;
  final bool pending;
  final Color? color;
  const _CompletionStatus({
    super.key,
    required this.local,
    this.pending = false,
    this.color,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            pending ? Icons.sync : Icons.check_circle_outline,
            size: 22,
            color: color ?? Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              pending ? 'Saved · checkmarks pending' : 'Completed',
              style: TextStyle(fontWeight: FontWeight.w600, color: color),
            ),
          ),
          if (local) ...[
            const SizedBox(width: 8),
            Text(
              'Local only',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _LegacyLocalCompletionControls extends StatelessWidget {
  final WorkoutPlan plan;
  final WorkoutChecklistController checklist;
  final bool Function() canComplete;
  final DateTime date;
  const _LegacyLocalCompletionControls({
    required this.plan,
    required this.checklist,
    required this.canComplete,
    required this.date,
  });
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: checklist,
    builder: (context, _) {
      if (!canComplete()) return const SizedBox.shrink();
      if (checklist.isLocallyCompleted(plan)) {
        return WorkoutGlassCard(
          key: const ValueKey('custom-workout-completed'),
          child: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 10),
              const Expanded(child: Text('Completed on this device')),
            ],
          ),
        );
      }
      return FilledButton.icon(
        key: const ValueKey('complete-custom-workout-button'),
        onPressed: checklist.ready && !checklist.saving
            ? () => checklist.completeCustom(
                plan,
                date: date,
                canComplete: canComplete,
                markRemainingSets: false,
              )
            : null,
        icon: const Icon(Icons.flag_outlined),
        label: const Text('Mark Workout as Completed'),
      );
    },
  );
}
