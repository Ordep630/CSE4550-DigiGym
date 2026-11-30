import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'duo_layout.dart';

import '../models/workout_plan.dart';
import '../models/workout_checklist.dart';
import '../services/workout_checklist_controller.dart';
import '../theme/digigym_dashboard_theme.dart';

/// Local prescription marks or neutral schedule status, never a saved receipt.
class WorkoutSetProgress extends StatelessWidget {
  final WorkoutPlan? plan;
  final WorkoutChecklistController? checklist;
  final String? status;
  final bool showLabel;

  /// Legacy attribution input, retained for compatibility but no longer shown.
  final String? planName;
  final bool? recoveryCompleted;
  const WorkoutSetProgress({
    super.key,
    this.plan,
    this.checklist,
    this.status,
    this.showLabel = true,
    this.planName,
    this.recoveryCompleted,
  });

  @override
  Widget build(BuildContext context) {
    final controller = checklist;
    return controller == null
        ? _build(context)
        : ListenableBuilder(
            listenable: controller,
            builder: (context, _) => _build(context),
          );
  }

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final neutral =
        status ?? (plan?.isRecovery == true ? 'Recovery Day' : null);
    final progress = plan == null ? null : checklist?.progressFor(plan!);
    final total =
        progress?.total ??
        (plan == null
            ? 0
            : List.generate(
                plan!.exercises.length,
                (i) => checklistSetCount(plan!, i),
              ).fold<int>(0, (n, count) => n + count));
    final checked = progress?.checked ?? 0;
    final nativeCard =
        plan != null &&
        !kIsWeb &&
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.poseOf(context) != null &&
        DuoLayout.regionsOf(context) != null;
    // Keep the progress block's height while retaining the thicker Today track.
    final labelGap = nativeCard ? 8.0 - (12 - 9) : 8.0;
    return Column(
      key: const ValueKey('workout-set-progress'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          key: const ValueKey('workout-set-progress-bar'),
          value: neutral != null
              ? plan?.isRecovery == true && recoveryCompleted != null
                    ? (recoveryCompleted! ? 1 : 0)
                    : 1
              : progress?.fraction ?? 0,
          color: neutral == null
              ? DigiGymActionColors.of(context)
              : theme.brightness == Brightness.light
              ? const Color(0xFF5C6873)
              : const Color(0xFF9CA8B3),
          backgroundColor: theme.brightness == Brightness.light
              ? DigiGymSurfaces.light.progressTrack
              : null,
          borderRadius: BorderRadius.circular(20),
          minHeight: nativeCard ? 12 : 9,
          semanticsLabel: neutral ?? '$checked of $total sets marked locally',
        ),
        if (showLabel) ...[
          SizedBox(height: labelGap),
          Text(
            neutral ?? '$checked / $total sets',
            key: const ValueKey('workout-set-progress-label'),
            textAlign: TextAlign.right,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
