import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';

import '../models/nutrition.dart';
import '../services/nutrition_goal_preferences.dart';
import '../theme/nutrition_macro_colors.dart';
import 'dashboard_glass_card.dart';

/// Food Diary presentation only. Totals retain their existing unknown counts;
/// goals are the current account's saved overrides, never recommendations.
class DiaryMacroGoalCards extends StatelessWidget {
  final DailyNutrition? totals;
  final NutritionGoalValues? goals;

  const DiaryMacroGoalCards({super.key, required this.totals, this.goals});

  @override
  Widget build(BuildContext context) {
    final colors = NutritionMacroColors.of(context);
    return IntrinsicHeight(
      key: const ValueKey('diary-macro-cards'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _MacroGoalCard(
              id: 'protein',
              label: 'Protein',
              value: totals?.protein,
              goal: goals?.proteinGrams,
              color: colors.protein,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _MacroGoalCard(
              id: 'carbs',
              label: 'Carbs',
              value: totals?.carbs,
              goal: goals?.carbohydrateGrams,
              color: colors.carbs,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _MacroGoalCard(
              id: 'fat',
              label: 'Fat',
              value: totals?.fat,
              goal: goals?.fatGrams,
              color: colors.fat,
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroGoalCard extends StatelessWidget {
  final String id;
  final String label;
  final MacroTotal? value;
  final double? goal;
  final Color color;

  const _MacroGoalCard({
    required this.id,
    required this.label,
    required this.value,
    required this.goal,
    required this.color,
  });

  String _goalGrams(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  Widget _header(BuildContext context, double? target) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelMedium?.copyWith(
      color: color,
      fontWeight: NutritionMacroColors.labelWeight,
    );
    final name = Text(label, key: ValueKey('macro-$id-label'), style: style);
    if (target == null) return name;
    return Stack(
      children: [
        // Keep the approved label's line box, so goals cannot resize the card.
        ExcludeSemantics(
          child: Opacity(opacity: 0, child: Text(label, style: style)),
        ),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final painter = TextPainter(
                text: TextSpan(text: label, style: style),
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
              )..layout();
              final nameWidth = painter.width.clamp(
                0.0,
                (constraints.maxWidth - 4).clamp(0.0, double.infinity) * .75,
              );
              painter.dispose();
              return Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: nameWidth,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: name,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '/ ${_goalGrams(target)} g',
                          key: ValueKey('macro-$id-goal'),
                          maxLines: 1,
                          softWrap: false,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w400,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final target = goal != null && goal!.isFinite && goal! > 0 ? goal : null;
    final unknown = value?.unknownEntries ?? 0;
    final knownQuantity = value != null && (unknown == 0 || value!.known > 0);
    // An incomplete total is a lower bound. Entirely unknown intake is never
    // drawn as zero progress, and an unset goal never creates a filled bar.
    final progress = target == null || !knownQuantity
        ? null
        : (value!.known / target).clamp(0.0, 1.0);
    final progressLabel = target == null
        ? '$label: No goal set'
        : !knownQuantity
        ? '$label progress unavailable: ${value?.label ?? 'not loaded'}. Goal: ${_goalGrams(target)} g'
        : '$label progress: ${unknown > 0 ? 'at least ' : ''}${value!.label} of ${_goalGrams(target)} g';
    return DashboardGlassCard(
      key: ValueKey('macro-$id-card'),
      cornerRadius: 17,
      padding: const EdgeInsets.all(12),
      surfaceOpacity: .88,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context, target),
          const SizedBox(height: 5),
          Text(
            value == null ? '—' : '${NutritionMath.format(value!.known)} g',
            key: ValueKey('macro-$id-value'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            key: ValueKey('macro-$id-progress'),
            label: progressLabel,
            child: ClipRRect(
              key: ValueKey('macro-$id-track'),
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: Container(
                width: double.infinity,
                height: 6,
                color: ink.withValues(
                  alpha: theme.brightness == Brightness.dark ? .13 : .06,
                ),
                alignment: Alignment.centerLeft,
                child: progress == null
                    ? null
                    : FractionallySizedBox(
                        key: ValueKey('macro-$id-fill'),
                        widthFactor: progress,
                        heightFactor: 1,
                        alignment: Alignment.centerLeft,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          clipBehavior: Clip.antiAlias,
                          child: ColoredBox(color: color),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
