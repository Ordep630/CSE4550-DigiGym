import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/daily_overview.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/home_activity_colors.dart';
import '../utils/calorie_format.dart';
import 'dashboard_card_action.dart';
import 'dashboard_glass_card.dart';
import 'soft_glow_icon.dart';

class DailyOverviewCard extends StatelessWidget {
  final DailyOverviewData data;
  final VoidCallback? onWorkout;
  final VoidCallback? onCalories;
  final VoidCallback? onConsistency;

  const DailyOverviewCard({
    super.key,
    required this.data,
    this.onWorkout,
    this.onCalories,
    this.onConsistency,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final surfaces = DigiGymSurfaces.of(context);
    final blue = light ? const Color(0xFF2375A3) : const Color(0xFF63B9EE);
    final calorieColor = HomeActivityColors.calories(theme.brightness);
    final neutral = data.workoutDay != OverviewWorkoutDay.training;
    final workoutColor = neutral
        ? (light ? const Color(0xFF5C6873) : const Color(0xFF9CA8B3))
        : surfaces.accent;
    final workoutTitle = switch (data.workoutDay) {
      OverviewWorkoutDay.rest => 'Rest Day',
      OverviewWorkoutDay.recovery => 'Recovery Day',
      OverviewWorkoutDay.training => 'Workout',
    };
    final workoutLabel = switch (data.workoutDay) {
      OverviewWorkoutDay.rest => 'Time to recover',
      OverviewWorkoutDay.recovery => 'Light movement & recovery',
      OverviewWorkoutDay.training => data.workoutLabel,
    };
    final calories = data.calories;
    final calorieLabel = calories == null
        ? data.caloriesLoading
              ? 'Loading calories…'
              : 'Calories unavailable'
        : data.target <= 0
        ? '${CalorieFormat.format(calories, grouped: true)} · no target'
        : '${CalorieFormat.format(calories, grouped: true).replaceFirst(' Cal', '')} / '
              '${CalorieFormat.format(data.target, grouped: true)}';

    Widget metric({
      required String key,
      required String title,
      required String value,
      required IconData icon,
      required Color color,
      required VoidCallback? onTap,
      bool flame = false,
      bool subdued = false,
    }) => DashboardCardAction(
      key: ValueKey(key),
      label:
          '$title: $value${title == 'Consistency' ? '. Weekly activity out of seven days' : ''}',
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            if (subdued)
              SizedBox.square(
                dimension: 32,
                child: Icon(icon, size: 32 * .64, color: color),
              )
            else
              SoftGlowIcon(
                icon: icon,
                color: color,
                solid: flame && light,
                lightShadow: flame
                    ? Shadow(
                        color: color.withValues(
                          alpha: DigiGymDashboardTheme
                              .calorieFlameLightShadow
                              .color
                              .a,
                        ),
                        offset: DigiGymDashboardTheme
                            .calorieFlameLightShadow
                            .offset,
                        blurRadius: DigiGymDashboardTheme
                            .calorieFlameLightShadow
                            .blurRadius,
                      )
                    : null,
              ),
            const SizedBox(width: 9),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        height: 1.3,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return DashboardGlassCard(
      key: const ValueKey('daily-overview-card'),
      variant: DashboardGlassVariant.pearl,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final diameter = math.min(162.0, constraints.maxWidth * .43);
              return Row(
                children: [
                  DashboardCardAction(
                    key: const ValueKey('dashboard-progress-action'),
                    label: neutral
                        ? '$workoutTitle: $workoutLabel. Scheduled status, no workout completion credit. Open Workout'
                        : 'Recorded workout: ${data.workoutLabel}. Open Workout',
                    onTap: onWorkout,
                    child: DailyOverviewRings(
                      data: data,
                      diameter: diameter,
                      workoutColor: workoutColor,
                      calorieColor: calorieColor,
                      consistencyColor: blue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        metric(
                          key: 'dashboard-workout-action',
                          title: workoutTitle,
                          value: workoutLabel,
                          icon: neutral
                              ? Icons.bedtime_outlined
                              : Icons.fitness_center,
                          color: workoutColor,
                          subdued: neutral,
                          onTap: onWorkout,
                        ),
                        metric(
                          key: 'dashboard-calories-action',
                          title: 'Calories',
                          value: calorieLabel,
                          icon: Icons.local_fire_department,
                          color: calorieColor,
                          onTap: onCalories,
                          flame: true,
                        ),
                        metric(
                          key: 'dashboard-consistency-action',
                          title: 'Consistency',
                          value: data.consistencyLabel,
                          icon: Icons.event_available_outlined,
                          color: blue,
                          onTap: onConsistency,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Three determinate tracks. A missing metric stays empty, never indeterminate.
/// No child is placed in the center of these concentric circles.
class DailyOverviewRings extends StatelessWidget {
  static const strokeWidth = 15.0;
  static const ringGap = 3.5;
  final DailyOverviewData data;
  final double diameter;
  final Color workoutColor;
  final Color calorieColor;
  final Color consistencyColor;

  const DailyOverviewRings({
    super.key,
    required this.data,
    required this.diameter,
    required this.workoutColor,
    required this.calorieColor,
    required this.consistencyColor,
  });

  @override
  Widget build(BuildContext context) {
    // Keep the same footprint. Scale strokes down on narrow phones so the
    // innermost ring retains an empty center while all radial gaps stay 3.5px.
    final stroke = math.min(strokeWidth, diameter * .1);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final trackOpacity = dark ? .182 : .112;
    return ExcludeSemantics(
      child: SizedBox.square(
        key: const ValueKey('daily-overview-rings'),
        dimension: diameter,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final (name, fraction, color, index) in [
              // A full neutral circle denotes schedule status only. The model's
              // actual workoutProgress remains unchanged and earns no credit.
              (
                'workout',
                data.workoutDay == OverviewWorkoutDay.training
                    ? data.workoutProgress
                    : 1.0,
                workoutColor,
                0,
              ),
              ('calories', data.calorieProgress, calorieColor, 1),
              ('consistency', data.consistencyProgress, consistencyColor, 2),
            ])
              SizedBox.square(
                dimension: diameter - index * 2 * (stroke + ringGap),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction ?? 0),
                  duration: const Duration(milliseconds: 350),
                  builder: (context, value, _) => CustomPaint(
                    painter: _ActiveArcFinish(
                      value,
                      stroke,
                      color,
                      dark,
                      false,
                    ),
                    foregroundPainter: _ActiveArcFinish(
                      value,
                      stroke,
                      color,
                      dark,
                      true,
                    ),
                    child: CircularProgressIndicator(
                      key: ValueKey('daily-overview-$name-ring'),
                      value: value,
                      color: color,
                      strokeWidth: stroke,
                      strokeAlign: CircularProgressIndicator.strokeAlignInside,
                      strokeCap: StrokeCap.round,
                      backgroundColor: color.withValues(alpha: trackOpacity),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lightweight finishing passes paint only the active arc, never its track.
/// Identical centerline/radius to the existing inside-aligned progress stroke.
class _ActiveArcFinish extends CustomPainter {
  final double value;
  final double stroke;
  final Color color;
  final bool dark;
  final bool highlight;
  const _ActiveArcFinish(
    this.value,
    this.stroke,
    this.color,
    this.dark,
    this.highlight,
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (value <= 0) return;
    final bounds = Offset.zero & size;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    if (radius <= 0) return;
    final arc = Rect.fromCircle(center: bounds.center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    if (highlight) {
      paint
        ..strokeWidth = stroke
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(
              color,
              Colors.white,
              .55,
            )!.withValues(alpha: dark ? .18 : .10),
            Colors.transparent,
            Colors.black.withValues(alpha: dark ? .045 : .025),
          ],
          stops: const [0, .55, 1],
        ).createShader(bounds);
    } else {
      paint
        ..strokeWidth = stroke * .72
        ..color = color.withValues(alpha: dark ? .12 : .055)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, dark ? 2 : 1);
    }
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawArc(arc, -math.pi / 2, value * math.pi * 2, false, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ActiveArcFinish oldDelegate) =>
      value != oldDelegate.value ||
      stroke != oldDelegate.stroke ||
      color != oldDelegate.color ||
      dark != oldDelegate.dark ||
      highlight != oldDelegate.highlight;
}
