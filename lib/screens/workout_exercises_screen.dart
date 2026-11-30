import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../widgets/duo_layout.dart';
import '../widgets/workout_metric_chips.dart';
import '../widgets/recommended_workout_today_dialog.dart';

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
import '../widgets/workout_completion_controls.dart';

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
  final Set<int>? expandedExercises;
  final VoidCallback? onAddToPlan;
  final VoidCallback? onDoToday;
  final bool allowRecoveryCompletion;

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
    this.expandedExercises,
    this.onAddToPlan,
    this.onDoToday,
    this.allowRecoveryCompletion = false,
  });

  @override
  State<WorkoutExercisesScreen> createState() => _WorkoutExercisesScreenState();
}

class _WorkoutExercisesScreenState extends State<WorkoutExercisesScreen> {
  int _step = 0;
  bool get _canRecord => widget.canRecord?.call() ?? true;
  bool get _recoveryCompletion =>
      widget.allowRecoveryCompletion &&
      widget.plan.isRecovery &&
      widget.plan.customPlanId == null &&
      !kIsWeb &&
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.poseOf(context) != null &&
      DuoLayout.regionsOf(context) != null;
  bool get _canSave =>
      _canRecord &&
      widget.session != null &&
      (!widget.plan.isRecovery || _recoveryCompletion) &&
      widget.plan.exercises.isNotEmpty;

  Widget _completionControls() => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: WorkoutCompletionControls(
      plan: widget.plan,
      allowRecoveryCompletion: _recoveryCompletion,
      session: widget.session!,
      checklist:
          widget.prescriptionChips &&
              Theme.of(context).platform == TargetPlatform.iOS
          ? widget.checklist
          : null,
      date: widget.checklist?.today,
      canRecord: () => _canSave,
    ),
  );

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
    final foldedDetails =
        !kIsWeb &&
        !widget.walkthrough &&
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.isOuterDisplay(context) &&
        DuoLayout.regionsOf(context)?.display == DuoDisplay.outer;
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
              // Reserve the bottom safe area inside scroll content. The list
              // viewport reaches the edge and the final card can clear it.
              bottom: false,
              child: ListView(
                key: PageStorageKey(
                  widget.walkthrough ? 'walkthrough' : 'exercises',
                ),
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  if (widget.assignmentLabel != null) ...[
                    WorkoutAssignmentHeading(
                      label: widget.assignmentLabel!,
                      previewOnly:
                          !_canRecord ||
                          (plan.isRecovery && !_recoveryCompletion),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    plan.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: workoutDetailsSectionGap),
                  if (!foldedDetails) ...[
                    Text(
                      'Estimated ${plan.durationMinutes} min • ${plan.exercises.length} ${plan.exercises.length == 1 ? 'exercise' : 'exercises'}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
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
                    WorkoutExerciseList(
                      plan: plan,
                      checklist: _canRecord ? widget.checklist : null,
                      prescriptionChips:
                          foldedDetails || widget.prescriptionChips,
                      concise: foldedDetails || widget.prescriptionChips,
                      canRecord: widget.canRecord,
                      history: widget.session?.history,
                      expandedExercises: widget.expandedExercises,
                      headerBottomSpacing: foldedDetails ? 4 : 8,
                      headerLeading: foldedDetails
                          ? WorkoutRoutineMetrics(plan: plan)
                          : null,
                    ),
                    if (widget.onAddToPlan != null &&
                        !kIsWeb &&
                        theme.platform == TargetPlatform.iOS &&
                        DuoLayout.regionsOf(context) != null &&
                        DuoLayout.poseOf(context) != null) ...[
                      const SizedBox(height: 16),
                      RecommendedWorkoutActions(
                        onAddToPlan: widget.onAddToPlan!,
                        onDoToday: widget.onDoToday,
                      ),
                    ],
                    if (_canSave) _completionControls(),
                    if (_canRecord &&
                        plan.customPlanId != null &&
                        widget.checklist != null &&
                        !plan.isRecovery)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: LocalWorkoutCompletionControls(
                          plan: plan,
                          checklist: widget.checklist!,
                          date: widget.checklist!.today,
                          canComplete: () => _canRecord,
                        ),
                      ),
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
