import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    show CompletedWorkout;

import '../config/platform_features.dart';
import '../models/workout_checklist.dart';
import '../models/workout_record_details.dart';
import '../models/daily_overview.dart';
import '../services/workout_checklist_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import 'workout_metric_chips.dart';

import '../models/workout_plan.dart';
import 'workout_glass_card.dart';
import 'workout_confirmation_dialog.dart';

/// Shared read-only prescriptions. Expanding instructions records no work.
class _ReadOnlyExerciseList extends StatelessWidget {
  final WorkoutPlan plan;
  final int? limit;
  final bool prescriptionChips;
  const _ReadOnlyExerciseList({
    required this.plan,
    this.limit,
    this.prescriptionChips = false,
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = limit == null || limit! > plan.exercises.length
        ? plan.exercises.length
        : limit!;
    return Column(
      key: PageStorageKey(
        prescriptionChips
            ? workoutChecklistPlanId(plan)
            : 'exercise-list-${plan.title}',
      ),
      children: [
        for (var i = 0; i < count; i++)
          WorkoutGlassCard(
            margin: const EdgeInsets.only(bottom: 12),
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: ExpansionTile(
                key: PageStorageKey('exercise-$i'),
                title: Text(
                  plan.exercises[i].name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: prescriptionChips
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                        child: _PrescriptionChips(plan: plan, exercise: i),
                      )
                    : Text(plan.exercises[i].sets),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'How to perform',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(plan.exercises[i].description),
                        const SizedBox(height: 10),
                        Text(
                          'Estimated work and set rests: ${(plan.exercises[i].estimatedSeconds / 60).ceil()} min. '
                          '${plan.exercises[i].restSeconds} seconds rest between sets.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Android's simple per-day prescription checklist. Read-only consumers keep
/// the existing exercise presentation until this feature is explicitly enabled.
class WorkoutExerciseList extends StatefulWidget {
  final WorkoutPlan plan;
  final int? limit;
  final WorkoutChecklistController? checklist;
  final ValueListenable<List<CompletedWorkout>>? history;
  final bool prescriptionChips;
  final bool concise;
  final bool Function()? canRecord;

  /// Optional presentation state shared between a folded route and its pane.
  final Set<int>? expandedExercises;

  /// Optional presentation alongside Expand All; other callers keep the count.
  final Widget? headerLeading;
  final double headerBottomSpacing;
  const WorkoutExerciseList({
    super.key,
    required this.plan,
    this.limit,
    this.checklist,
    this.history,
    this.prescriptionChips = false,
    this.concise = false,
    this.canRecord,
    this.expandedExercises,
    this.headerLeading,
    this.headerBottomSpacing = 8,
  });
  @override
  State<WorkoutExerciseList> createState() => _WorkoutExerciseListState();
}

class _WorkoutExerciseListState extends State<WorkoutExerciseList> {
  final _expanded = <int>{};
  Set<int> get _expansion => widget.expandedExercises ?? _expanded;
  bool _reopening = false;
  @override
  void didUpdateWidget(WorkoutExerciseList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (workoutChecklistPlanId(oldWidget.plan) !=
            workoutChecklistPlanId(widget.plan) ||
        oldWidget.checklist != widget.checklist) {
      _expanded.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final checklist = widget.checklist;
    if ((!widget.prescriptionChips ||
            !(Theme.of(context).platform == TargetPlatform.iOS ||
                DigiGymFeatures.androidPresentation(context))) &&
        (checklist == null || widget.plan.isRecovery)) {
      return _ReadOnlyExerciseList(
        plan: widget.plan,
        limit: widget.limit,
        prescriptionChips: widget.prescriptionChips,
      );
    }
    if (checklist == null || widget.plan.isRecovery) {
      return _buildList(context, null);
    }
    return ListenableBuilder(
      listenable: Listenable.merge([checklist, ?widget.history]),
      builder: (context, _) => _buildList(context, checklist),
    );
  }

  Widget _buildList(
    BuildContext context,
    WorkoutChecklistController? checklist,
  ) {
    final plan = widget.plan;
    final theme = Theme.of(context);
    final green = DigiGymActionColors.of(context);
    final progress = checklist?.progressFor(plan);
    final count = widget.limit == null
        ? plan.exercises.length
        : widget.limit!.clamp(0, plan.exercises.length);
    final allExpanded =
        count > 0 && List.generate(count, (i) => i).every(_expansion.contains);
    final logged =
        checklist != null &&
        (widget.history?.value.any(
              (row) =>
                  row.authUserId.toString() == checklist.accountId &&
                  (row.id ?? 0) > 0 &&
                  workoutLocalDate(row.completedAt) == checklist.today &&
                  row.workoutName == plan.title &&
                  DailyOverviewData.isLegacyLog(row),
            ) ??
            false);
    Widget circles(int exercise) => Wrap(
      alignment: WrapAlignment.end,
      children: [
        for (var set = 0; set < checklistSetCount(plan, exercise); set++)
          _SetCircle(
            key: ValueKey('checklist-set-$exercise-$set'),
            label: '${plan.exercises[exercise].name}, set ${set + 1}',
            checked: checklist!.isChecked(plan, exercise, set),
            enabled:
                checklist.ready &&
                !checklist.saving &&
                !_reopening &&
                (widget.canRecord?.call() ?? true) &&
                !((Theme.of(context).platform == TargetPlatform.iOS ||
                        DigiGymFeatures.androidPresentation(context)) &&
                    checklist.isLocallyCompleted(plan) &&
                    progress!.fraction < 1),
            onTap: () async {
              if (!(widget.canRecord?.call() ?? true)) return;
              if ((Theme.of(context).platform == TargetPlatform.iOS ||
                      DigiGymFeatures.androidPresentation(context)) &&
                  checklist.isLocallyCompleted(plan) &&
                  checklist.isChecked(plan, exercise, set)) {
                setState(() => _reopening = true);
                try {
                  if (!await confirmReopenWorkout(context) ||
                      !mounted ||
                      !(widget.canRecord?.call() ?? true)) {
                    return;
                  }
                  await checklist.reopenCustom(
                    plan,
                    date: checklist.today,
                    canComplete: () =>
                        mounted && (widget.canRecord?.call() ?? true),
                    exercise: exercise,
                    set: set,
                  );
                } finally {
                  if (mounted) setState(() => _reopening = false);
                }
              } else {
                await checklist.toggle(plan, exercise, set);
              }
            },
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child:
                  widget.headerLeading ??
                  Text(
                    checklist == null
                        ? ''
                        : checklist.loading
                        ? 'Loading checkmarks…'
                        : progress!.label,
                    key: const ValueKey('workout-checklist-count'),
                    style: theme.textTheme.bodySmall,
                  ),
            ),
            if (widget.headerLeading != null) const SizedBox(width: 8),
            if (count > 0)
              TextButton.icon(
                key: const ValueKey('workout-expand-all'),
                onPressed: count == 0
                    ? null
                    : () => setState(() {
                        _expansion.clear();
                        if (!allExpanded) {
                          _expansion.addAll(List.generate(count, (i) => i));
                        }
                      }),
                icon: Icon(
                  allExpanded ? Icons.unfold_less : Icons.unfold_more,
                  size: 18,
                ),
                label: Text(allExpanded ? 'Collapse All' : 'Expand All'),
                style: TextButton.styleFrom(
                  foregroundColor: green,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
        ),
        if (checklist != null && !widget.concise)
          Text(
            logged
                ? 'Workout logged · local marks kept for reference.'
                : 'On this device · save the workout separately.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        if (checklist?.error != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  checklist!.error!,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              TextButton(
                onPressed: () => checklist.refreshDate(retry: true),
                child: const Text('Retry'),
              ),
            ],
          ),
        SizedBox(height: widget.headerBottomSpacing),
        for (var i = 0; i < count; i++)
          WorkoutGlassCard(
            key: ValueKey('checklist-exercise-$i'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(
                          () => _expansion.contains(i)
                              ? _expansion.remove(i)
                              : _expansion.add(i),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            plan.exercises[i].name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: _expansion.contains(i)
                                  ? green
                                  : DigiGymDashboardTheme.primaryTextOf(
                                      context,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: ValueKey('checklist-expand-$i'),
                      tooltip: _expansion.contains(i)
                          ? 'Collapse ${plan.exercises[i].name}'
                          : 'Expand ${plan.exercises[i].name}',
                      onPressed: () => setState(
                        () => _expansion.contains(i)
                            ? _expansion.remove(i)
                            : _expansion.add(i),
                      ),
                      icon: Icon(
                        _expansion.contains(i)
                            ? Icons.expand_less
                            : Icons.expand_more,
                        color: _expansion.contains(i)
                            ? green
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final chips = _PrescriptionChips(plan: plan, exercise: i);
                    if (checklist == null) return chips;
                    if (constraints.maxWidth >= 344 &&
                        checklistSetCount(plan, i) <= 3) {
                      return Row(
                        children: [
                          Expanded(child: chips),
                          const SizedBox(width: 8),
                          circles(i),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        chips,
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: circles(i),
                        ),
                      ],
                    );
                  },
                ),
                if (_expansion.contains(i))
                  Padding(
                    key: ValueKey('checklist-instructions-$i'),
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (plan.exercises[i].description
                            .trim()
                            .isNotEmpty) ...[
                          Text(
                            'How to perform',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(plan.exercises[i].description),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          'Estimated work and set rests: ${(plan.exercises[i].estimatedSeconds / 60).ceil()} min. '
                          '${plan.exercises[i].restSeconds} seconds rest between sets.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Identical prescription formatting for preview and the interactive checklist.
class _PrescriptionChips extends StatelessWidget {
  final WorkoutPlan plan;
  final int exercise;
  const _PrescriptionChips({required this.plan, required this.exercise});
  @override
  Widget build(BuildContext context) =>
      WorkoutMetricChips(exercise: plan.exercises[exercise]);
}

class _SetCircle extends StatelessWidget {
  final String label;
  final bool checked;
  final bool enabled;
  final VoidCallback onTap;
  const _SetCircle({
    super.key,
    required this.label,
    required this.checked,
    required this.enabled,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final green = DigiGymActionColors.of(context);
    return Semantics(
      label: label,
      checked: checked,
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 44,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: enabled ? onTap : null,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: checked
                      ? green
                      : colors.onSurface.withValues(alpha: .035),
                  border: Border.all(
                    color: checked
                        ? green
                        : colors.onSurfaceVariant.withValues(alpha: .4),
                  ),
                  boxShadow: checked
                      ? [
                          BoxShadow(
                            color: green.withValues(alpha: .12),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
                child: checked
                    ? Icon(Icons.check, size: 18, color: colors.onPrimary)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
