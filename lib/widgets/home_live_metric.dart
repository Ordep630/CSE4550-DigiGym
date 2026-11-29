import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../models/workout_plan.dart';
import '../services/nutrition_controller.dart';
import '../services/workout_checklist_controller.dart';
import '../services/workout_schedule_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/nutrition_macro_colors.dart';
import 'dashboard_card_action.dart';
import 'stat_card.dart';
import 'duo_layout.dart';

/// Today's existing assigned prescription / consumed Food Diary projection.
/// No preferred-time substitution, planned nutrition or new calculation.
class HomeLiveMetric extends StatelessWidget {
  final bool protein;
  final UserProfile user;
  final WorkoutScheduleController? schedule;
  final NutritionController? nutrition;
  final WorkoutChecklistController? checklist;
  final DateTime Function()? clock;
  final VoidCallback? onTap;
  final StackFit fit;
  final double minimumHeight;
  final Widget Function(StatCard)? surface;
  const HomeLiveMetric({
    super.key,
    required this.protein,
    required this.user,
    this.schedule,
    this.nutrition,
    this.checklist,
    this.clock,
    this.onTap,
    this.fit = StackFit.loose,
    this.surface,
    this.minimumHeight = 0,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([?schedule, ?nutrition, ?checklist]),
    builder: (context, _) {
      final now = (clock ?? DateTime.now)().toLocal();
      final today = DateTime(now.year, now.month, now.day);
      String value = '—';
      var title = protein ? 'Protein' : 'Workout Time';
      if (protein) {
        final data = nutrition;
        if (user.accountId != null &&
            data?.accountId == user.accountId &&
            data!.current) {
          value = data.todayTotals?.protein.label ?? '—';
        }
      } else {
        final data = schedule;
        if (user.accountId != null &&
            data?.accountId == user.accountId &&
            data!.configured &&
            !data.assignmentLoading &&
            (data.usingCustomPlan ||
                data.hasTodayOverride ||
                data.error == null)) {
          final day = data
              .week(user: user, date: today)
              .firstWhere((d) => d.date == today);
          bool valid(WorkoutPlan? plan) =>
              plan != null &&
              plan.exercises.isNotEmpty &&
              plan.durationMinutes > 0;
          if (!day.isWorkout) {
            // Resolve each calendar date through the active assignment source.
            // Calendar arithmetic also handles daylight-saving boundaries.
            title = 'Rest Day';
            for (var offset = 1; offset <= 7; offset++) {
              final date = DateTime(
                today.year,
                today.month,
                today.day + offset,
              );
              final next = data
                  .week(user: user, date: date)
                  .firstWhere((d) => d.date == date);
              if (next.configured &&
                  next.isWorkout &&
                  valid(next.plan) &&
                  !next.plan!.isRecovery) {
                value = '${next.plan!.durationMinutes} min';
                title = 'Next Workout';
                break;
              }
            }
          } else {
            title = day.plan?.isRecovery == true
                ? 'Recovery Time'
                : 'Workout Time';
            if (valid(day.plan)) value = '${day.plan!.durationMinutes} min';
          }
        }
      }
      final landscape =
          Theme.of(context).platform == TargetPlatform.iOS &&
          DuoLayout.poseOf(context) == DuoPose.expandedLandscape;
      final folded =
          Theme.of(context).platform == TargetPlatform.iOS &&
          DuoLayout.isOuterDisplay(context);
      final card = StatCard(
        title: title,
        value: value,
        icon: protein ? Icons.restaurant_menu_rounded : Icons.timer_outlined,
        iconColor: protein
            ? NutritionMacroColors.of(context).protein
            : DigiGymSurfaces.of(context).accent,
        statisticTypography: true,
        iconGlowOnly: true,
        embedded: true,
        compactNumber: true,
        // A full-width row anchors the icon/value/label group to the card's
        // actual interior padding instead of centering its intrinsic width.
        centerContent: !landscape && !folded,
        fitNumber: true,
        dotted: RegExp(r'^\d').hasMatch(value),
      );
      return DashboardCardAction(
        key: ValueKey(
          protein
              ? 'dashboard-protein-action'
              : 'dashboard-workout-time-action',
        ),
        fit: fit,
        label: '$title: $value',
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minimumHeight),
          child: Align(
            alignment: Alignment.center,
            heightFactor: 1,
            child: surface?.call(card) ?? card,
          ),
        ),
      );
    },
  );
}
