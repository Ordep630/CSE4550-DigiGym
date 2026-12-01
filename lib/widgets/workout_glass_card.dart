import 'package:flutter/material.dart';

import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_workout_theme.dart';
import 'dashboard_glass_card.dart';

/// One light Workout material, retaining Home's tint, edge, shadow and geometry.
/// Dark cards delegate to the unchanged shared defaults.
class WorkoutGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool selectionOutline;
  final Color? selectionColor;

  const WorkoutGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.selectionOutline = false,
    this.selectionColor,
  });

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    return Container(
      margin: margin,
      foregroundDecoration: selectionOutline
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(
                DigiGymDashboardTheme.cardRadius,
              ),
              border: Border.all(
                color: (selectionColor ?? DigiGymActionColors.of(context))
                    .withValues(alpha: .5),
              ),
            )
          : null,
      child: DashboardGlassCard(
        padding: padding,
        cornerRadius: DigiGymDashboardTheme.cardRadius,
        surfaceOpacity: light ? DigiGymWorkoutTheme.cardSurfaceOpacity : 1,
        lightingOpacity: light ? DigiGymWorkoutTheme.cardLightingOpacity : 1,
        backdropSigma: light ? DigiGymWorkoutTheme.cardBackdropSigma : 0,
        child: child,
      ),
    );
  }
}
