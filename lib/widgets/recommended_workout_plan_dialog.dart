import 'dart:async';

import 'package:flutter/material.dart';

import '../models/custom_workout_plan.dart';
import '../models/workout_plan.dart';
import '../services/local_workout_plans.dart';
import 'digigym_dialog.dart';
import 'plan_weekday_selector.dart';

/// Planning only: never activates a plan or starts/records a workout.
class RecommendedWorkoutPlanDialog extends StatefulWidget {
  final LocalWorkoutPlans store;
  final WorkoutPlan routine;
  final bool Function() canSave;
  const RecommendedWorkoutPlanDialog({
    super.key,
    required this.store,
    required this.routine,
    required this.canSave,
  });

  @override
  State<RecommendedWorkoutPlanDialog> createState() =>
      _RecommendedWorkoutPlanDialogState();
}

class _RecommendedWorkoutPlanDialogState
    extends State<RecommendedWorkoutPlanDialog> {
  String? _planId;
  int _weekday = 0;
  bool _saving = false;
  String? _error;
  ({String id, String name, int weekday, CustomWorkoutDay day})? _replacement;

  @override
  void initState() {
    super.initState();
    unawaited(widget.store.initialize());
  }

  void _submit(CustomWorkoutPlan plan) {
    if (_saving || !widget.canSave()) return;
    final day = plan.days[_weekday];
    if (day.exercises.isNotEmpty) {
      setState(() {
        _error = null;
        _replacement = (
          id: plan.id,
          name: plan.name,
          weekday: _weekday,
          day: day,
        );
      });
    } else {
      unawaited(_save(plan.id, _weekday, day, replace: false));
    }
  }

  Future<void> _save(
    String id,
    int weekday,
    CustomWorkoutDay expected, {
    required bool replace,
  }) async {
    if (_saving || !widget.canSave()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.store.copyRecommendedToDay(
      planId: id,
      weekday: weekday,
      expectedDay: expected,
      exercises: widget.routine.exercises,
      workoutTitle: widget.routine.title,
      replaceExisting: replace,
      canSave: () => mounted && widget.canSave(),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _replacement = null;
      _error = switch (result) {
        WorkoutPlanCopyResult.saved => null,
        WorkoutPlanCopyResult.destinationChanged => 'That day changed while this dialog was open. Review it and try again.',
        WorkoutPlanCopyResult.unavailable => 'The selected plan or account is no longer available. Nothing was changed.',
        WorkoutPlanCopyResult.failed => 'Could not save this workout. Your previous plan is unchanged. Please retry.',
      };
    });
    if (result == WorkoutPlanCopyResult.saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final selected = store.plans.where((p) => p.id == _planId).firstOrNull;
        final replacement = _replacement;
        final available = widget.canSave();
        final enabled = available && store.ready && !store.busy && !_saving;
        final hasPlans = store.ready && store.plans.isNotEmpty;
        final cancel = TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(hasPlans ? 'Cancel' : 'Close'),
        );
        if (replacement != null) {
          return DigiGymDialog.workoutConfirmation(
            title: 'Replace exercises?',
            content: Text(
              'Replace the exercises in ${replacement.name} on '
              '${PlanWeekdaySelector.labels[replacement.weekday]} with '
              '${widget.routine.title}? Other weekdays will stay unchanged.',
            ),
            actions: [
              cancel,
              FilledButton(
                key: const ValueKey('recommended-workout-replace'),
                onPressed: enabled
                    ? () => _save(
                        replacement.id,
                        replacement.weekday,
                        replacement.day,
                        replace: true,
                      )
                    : null,
                child: Text(_saving ? 'Saving…' : 'Replace'),
              ),
            ],
          );
        }
        return DigiGymDialog(
          title: 'Add to Plan',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!available)
                const Text(
                  'This account is no longer available. Close this dialog and try again.',
                )
              else if (!store.ready) ...[
                Text(store.error ?? 'Loading your custom workout plans…'),
                if (store.error != null)
                  TextButton(
                    onPressed: store.retry,
                    child: const Text('Retry'),
                  ),
              ] else if (!hasPlans)
                const Text(
                  'Create a custom workout plan in My Plans before adding a recommended workout.',
                )
              else ...[
                Text('Choose a plan and weekday for ${widget.routine.title}.'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey(('recommended-workout-plan', selected?.id)),
                  initialValue: selected?.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Workout plan'),
                  items: [
                    for (final plan in store.plans)
                      DropdownMenuItem(
                        value: plan.id,
                        child: Text(plan.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: enabled
                      ? (id) => setState(() {
                          _planId = id;
                          _error = null;
                        })
                      : null,
                ),
                const SizedBox(height: 16),
                const Text('Weekday'),
                const SizedBox(height: 8),
                PlanWeekdaySelector(
                  selected: _weekday,
                  keyPrefix: 'recommended-workout-day',
                  onSelected: (day) {
                    if (enabled) {
                      setState(() {
                        _weekday = day;
                        _error = null;
                      });
                    }
                  },
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  key: const ValueKey('recommended-workout-copy-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
          actions: [
            cancel,
            if (hasPlans && available)
              FilledButton(
                key: const ValueKey('recommended-workout-copy'),
                onPressed: enabled && selected != null
                    ? () => _submit(selected)
                    : null,
                child: Text(_saving ? 'Saving…' : 'Add to Plan'),
              ),
          ],
        );
      },
    ),
  );
}
