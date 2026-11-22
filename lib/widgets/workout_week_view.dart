import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/workout_schedule_controller.dart';
import '../services/workout_scheduling.dart';
import '../theme/digigym_dashboard_theme.dart';
import 'workout_glass_card.dart';
import 'weekly_workout_schedule.dart';
import 'workout_schedule_editor.dart';
import 'workout_schedule_details.dart';

class WorkoutWeekView extends StatelessWidget {
  final UserProfile user;
  final WorkoutScheduleController controller;
  final DateTime Function()? clock;
  final bool showDayHint;
  final bool showDayPopup;
  final ValueChanged<AssignedWorkoutDay>? onDaySelected;
  final ValueChanged<AssignedWorkoutDay>? onViewWorkout;
  const WorkoutWeekView({
    super.key,
    required this.user,
    required this.controller,
    this.clock,
    this.showDayHint = true,
    this.showDayPopup = true,
    this.onDaySelected,
    this.onViewWorkout,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final accent = Theme.of(context).brightness == Brightness.light
          ? DigiGymSurfaces.of(context).accent
          : DigiGymActionColors.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WeeklyWorkoutSchedule(
            cardBuilder: (child, padding) =>
                WorkoutGlassCard(padding: padding, child: child),
            title: 'Weekly Schedule',
            showAction: controller.configured,
            actionLabel: controller.configured
                ? 'Edit Schedule'
                : 'Set Up Schedule',
            actionKey: const ValueKey('workout-edit-schedule'),
            clock: clock,
            daysForWeek: (date) => WorkoutScheduling.week(
              user: user,
              workoutDays: controller.workoutDays,
              date: date,
            ).map((day) => day.presentation).toList(),
            currentDayColor: accent,
            scheduledColor: accent,
            seeAllColor: accent,
            onSeeAll: controller.canEdit
                ? () => editWorkoutSchedule(context, controller)
                : null,
            onDaySelected: (day) {
              final assignment = WorkoutScheduling.week(
                user: user,
                workoutDays: controller.workoutDays,
                date: day.date,
              ).firstWhere((assignment) => assignment.date == day.date);
              onDaySelected?.call(assignment);
              if (!showDayPopup) return;
              showWorkoutDay(
                context,
                assignment,
                onViewWorkout: onViewWorkout == null
                    ? null
                    : () => onViewWorkout!(assignment),
                frostLightSurface: true,
                onSetUp: controller.canEdit
                    ? () => editWorkoutSchedule(context, controller)
                    : null,
              );
            },
          ),
          if (controller.loading || !controller.configured || showDayHint)
            const SizedBox(height: 10),
          if (controller.loading)
            const Text('Loading your saved schedule…')
          else if (!controller.configured)
            WorkoutGlassCard(
              key: const ValueKey('workout-week-empty'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Choose your workout days to build your weekly schedule.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('workout-edit-schedule'),
                    onPressed: controller.canEdit
                        ? () => editWorkoutSchedule(context, controller)
                        : null,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Set Up Schedule'),
                  ),
                ],
              ),
            )
          else if (showDayHint)
            Text(
              'Tap a day to view its workout or rest day.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (controller.error != null) ...[
            const SizedBox(height: 8),
            Semantics(liveRegion: true, child: Text(controller.error!)),
            if (controller.hasIdentity)
              TextButton(
                onPressed: controller.loading ? null : controller.reload,
                child: const Text('Retry loading schedule'),
              ),
          ],
        ],
      );
    },
  );
}
