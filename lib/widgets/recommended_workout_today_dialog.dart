import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../models/workout_checklist.dart';
import '../models/workout_plan.dart';
import '../services/local_workout_today.dart';
import '../services/workout_schedule_controller.dart';
import '../services/workout_session_controller.dart';
import 'digigym_dialog.dart';

/// The existing planning action and an equally sized explicit daily selection.
class RecommendedWorkoutActions extends StatelessWidget {
  final VoidCallback onAddToPlan;
  final VoidCallback? onDoToday;
  const RecommendedWorkoutActions({
    super.key,
    required this.onAddToPlan,
    this.onDoToday,
  });
  @override
  Widget build(BuildContext context) {
    final add = OutlinedButton.icon(
      key: const ValueKey('recommended-workout-add-to-plan'),
      onPressed: onAddToPlan,
      icon: const Icon(Icons.calendar_month_outlined),
      label: const Text('Add to Plan', textAlign: TextAlign.center),
    );
    if (onDoToday == null) return add;
    final today = OutlinedButton.icon(
      key: const ValueKey('recommended-workout-do-today'),
      onPressed: onDoToday,
      icon: const Icon(Icons.today_outlined),
      label: const Text('Do Today', textAlign: TextAlign.center),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        double labelWidth(String label) {
          final painter = TextPainter(
            text: TextSpan(
              text: label,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }

        final padding =
            Theme.of(context).outlinedButtonTheme.style?.padding?.resolve({}) ??
            const EdgeInsets.symmetric(horizontal: 24);
        final minimum =
            math.max(labelWidth('Add to Plan'), labelWidth('Do Today')) +
            24 +
            8 +
            padding.resolve(Directionality.of(context)).horizontal;
        return constraints.maxWidth >= minimum * 2 + 12
            ? Row(
                children: [
                  Expanded(child: add),
                  const SizedBox(width: 12),
                  Expanded(child: today),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [add, const SizedBox(height: 8), today],
              );
      },
    );
  }
}

class RecommendedWorkoutTodayDialog extends StatefulWidget {
  final LocalWorkoutToday source;
  final WorkoutScheduleController schedule;
  final WorkoutSessionController session;
  final UserProfile user;
  final WorkoutPlan routine;
  final bool Function() canAssign;
  const RecommendedWorkoutTodayDialog({
    super.key,
    required this.source,
    required this.schedule,
    required this.session,
    required this.user,
    required this.routine,
    required this.canAssign,
  });
  @override
  State<RecommendedWorkoutTodayDialog> createState() => _TodayDialogState();
}

class _TodayDialogState extends State<RecommendedWorkoutTodayDialog> {
  late final DateTime _date = widget.source.today;
  Object? _reviewed;
  bool _saving = false;
  String? _error;
  Object _assignment() {
    final day = widget.schedule
        .week(user: widget.user, date: _date)
        .firstWhere((day) => day.date == _date);
    return (
      day.date,
      day.configured,
      day.isWorkout,
      day.customPlanId,
      day.isTodayOverride,
      day.plan == null ? null : workoutChecklistPlanId(day.plan!),
    );
  }

  String? get _restriction {
    if (!widget.canAssign() ||
        widget.source.accountId != widget.session.accountId ||
        !widget.session.accountAvailable) {
      return 'This account is no longer available.';
    }
    if (_date != widget.source.today) {
      return 'The local date changed. Close this dialog and choose today’s workout again.';
    }
    if (!widget.source.ready) {
      return widget.source.error ?? 'Loading today’s workout selection…';
    }
    if (!widget.session.ready ||
        widget.session.storageFailed ||
        !widget.session.canStart ||
        widget.session.busy) {
      return 'Finish or discard your current workout, and resolve any pending save, before changing today’s workout.';
    }
    if (widget.schedule.customPlans?.busy == true || widget.schedule.saving) {
      return 'Wait for your plan or schedule to finish saving, then try again.';
    }
    if (_reviewed != null && _reviewed != _assignment()) {
      return 'Today’s workout changed while this dialog was open. Close it and review your selection again.';
    }
    return null;
  }

  Future<void> _assign() async {
    if (_saving || _restriction != null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final saved = await widget.source.assign(
      routine: widget.routine,
      date: _date,
      canAssign: () => mounted && _restriction == null,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (!saved) _error = _restriction ?? widget.source.error ?? 'Could not change today’s workout. Review your selection and try again.';
    });
    if (saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: ListenableBuilder(
      listenable: Listenable.merge([
        widget.source,
        widget.schedule,
        widget.session,
      ]),
      builder: (context, _) {
        if (widget.source.ready) _reviewed ??= _assignment();
        final restriction = _restriction;
        return DigiGymDialog.workoutConfirmation(
          title: 'Do Today?',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Use ${widget.routine.title} as today’s workout? This replaces today’s assignment only. '
                'Your active plan, other weekdays and saved completions will stay unchanged.',
              ),
              if (restriction != null || _error != null) ...[
                const SizedBox(height: 12),
                Text(
                  restriction ?? _error!,
                  key: const ValueKey('workout-today-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (!widget.source.ready && widget.source.error != null)
                TextButton(
                  onPressed: () => widget.source.refreshDate(retry: true),
                  child: const Text('Retry'),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _saving ? null : () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('confirm-workout-today'),
              onPressed: _saving || widget.source.saving || restriction != null
                  ? null
                  : _assign,
              child: Text(_saving ? 'Saving…' : 'Do Today'),
            ),
          ],
        );
      },
    ),
  );
}
