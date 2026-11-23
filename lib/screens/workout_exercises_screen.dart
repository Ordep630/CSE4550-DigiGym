import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

import '../services/workout_checklist_controller.dart';

import '../models/workout_plan.dart';
import '../services/workout_session_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_workout_theme.dart';
import '../widgets/workout_glass_card.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/workout_exercise_list.dart';
import '../widgets/workout_assignment_heading.dart';
import '../widgets/workout_session_controls.dart';

/// Ordered instructions with explicit completion for signed-in workouts.
/// Navigation between steps does not mean an exercise has been completed.
class WorkoutExercisesScreen extends StatefulWidget {
  final WorkoutPlan plan;
  final bool walkthrough;
  final bool offersWalkthrough;
  final WorkoutSessionController? session;
  final WorkoutChecklistController? checklist;
  final bool prescriptionChips;
  final bool Function()? canRecord;
  final Listenable? assignmentChanges;
  final String? assignmentLabel;

  const WorkoutExercisesScreen({
    super.key,
    required this.plan,
    this.walkthrough = false,
    this.offersWalkthrough = false,
    this.session,
    this.checklist,
    this.prescriptionChips = false,
    this.canRecord,
    this.assignmentChanges,
    this.assignmentLabel,
  });

  @override
  State<WorkoutExercisesScreen> createState() => _WorkoutExercisesScreenState();
}

class _WorkoutExercisesScreenState extends State<WorkoutExercisesScreen> {
  int _step = 0;
  bool get _canRecord => widget.canRecord?.call() ?? true;
  bool get _canSave =>
      _canRecord &&
      widget.session != null &&
      !widget.plan.isRecovery &&
      widget.plan.exercises.isNotEmpty;

  Widget _completionControls() {
    final session = widget.session!;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          if (session.phase != null && !session.timed)
            WorkoutGlassCard(child: WorkoutSessionControls(session: session)),
          if (session.canStart &&
              (session.phase != WorkoutSessionPhase.saved ||
                  session.title != widget.plan.title))
            FilledButton.icon(
              key: const ValueKey('complete-workout-button'),
              onPressed: () {
                if (_canSave) session.markCompleted(widget.plan);
              },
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

  void _openWalkthrough() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorkoutExercisesScreen(
          plan: widget.plan,
          walkthrough: true,
          session: widget.session,
          checklist: widget.checklist,
          prescriptionChips: widget.prescriptionChips,
          canRecord: widget.canRecord,
          assignmentChanges: widget.assignmentChanges,
          assignmentLabel: widget.assignmentLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.assignmentChanges == null
      ? _build(context)
      : ListenableBuilder(
          listenable: widget.assignmentChanges!,
          builder: (context, _) => _build(context),
        );

  Widget _build(BuildContext context) {
    final base = Theme.of(context);
    final resolved = DigiGymDashboardTheme.resolve(base);
    final baseTheme = DigiGymDashboardTheme.content(
      resolved.brightness == Brightness.light
          ? resolved
          : DigiGymDashboardTheme.dark(base),
    );
    final theme = DigiGymWorkoutTheme.apply(baseTheme);
    final plan = widget.plan;
    return DuoSafeRoute(
      child: Theme(
        data: theme,
        child: DigiGymAtmosphericBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: workoutAppBar(
              context,
              title: widget.walkthrough ? 'Workout walkthrough' : 'Exercises',
              showBack: true,
              theme: theme,
            ),
            body: SafeArea(
              top: false,
              child: ListView(
                key: PageStorageKey(
                  widget.walkthrough ? 'walkthrough' : 'exercises',
                ),
                padding: const EdgeInsets.all(20),
                children: [
                  if (widget.assignmentLabel != null) ...[
                    WorkoutAssignmentHeading(
                      label: widget.assignmentLabel!,
                      previewOnly: !_canRecord || plan.isRecovery,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    plan.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Estimated ${plan.durationMinutes} min • ${plan.exercises.length} exercises',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(
                    height: widget.offersWalkthrough && !widget.walkthrough
                        ? 4
                        : 20,
                  ),
                  if (widget.walkthrough && plan.exercises.isNotEmpty) ...[
                    Text(
                      _canSave
                          ? 'Follow the instructions at your own pace. Use the workout controls to save it to History.'
                          : 'Follow the instructions at your own pace. No workout session or completions are recorded.',
                      key: const ValueKey('workout-walkthrough-notice'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    WorkoutGlassCard(
                      key: const ValueKey('workout-walkthrough-step'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Exercise ${_step + 1} of ${plan.exercises.length}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            plan.exercises[_step].name,
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            plan.exercises[_step].sets,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(plan.exercises[_step].description),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (_step > 0) ...[
                      OutlinedButton(
                        key: const ValueKey('workout-step-previous'),
                        onPressed: () => setState(() => _step--),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.all(12),
                        ),
                        child: const Text('Previous Exercise'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      key: const ValueKey('workout-step-next'),
                      onPressed: _step < plan.exercises.length - 1
                          ? () => setState(() => _step++)
                          : () => Navigator.pop(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.all(12),
                      ),
                      child: Text(
                        _step < plan.exercises.length - 1
                            ? 'Next Exercise'
                            : 'Back to Plan',
                      ),
                    ),
                    if (_canSave && _step == plan.exercises.length - 1)
                      _completionControls(),
                  ] else ...[
                    if (widget.offersWalkthrough &&
                        plan.exercises.isNotEmpty) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          key: const ValueKey('workout-start'),
                          onPressed: _openWalkthrough,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                          icon: const Icon(Icons.menu_book_outlined, size: 17),
                          label: const Text('Guide'),
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    WorkoutExerciseList(
                      plan: plan,
                      checklist: _canRecord ? widget.checklist : null,
                      prescriptionChips: widget.prescriptionChips,
                      canRecord: widget.canRecord,
                      history: widget.session?.history,
                    ),
                    if (_canSave) _completionControls(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
