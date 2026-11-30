import 'package:flutter/material.dart';

import '../models/nutrition.dart';
import '../models/user_profile.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/nutrition_macro_colors.dart';
import '../utils/calorie_format.dart';
import 'dashboard_glass_card.dart';
import 'dashboard_number.dart';

class DailyCalorieProgressCard extends StatelessWidget {
  final UserProfile user;
  final int? calorieTarget;
  final Color? detailIconColor;
  final Color? primaryTextColor;
  final int? consumed;
  const DailyCalorieProgressCard({
    super.key,
    required this.user,
    this.calorieTarget,
    this.detailIconColor,
    this.primaryTextColor,
    required this.consumed,
  });
  static const orange = Color(0xFFFF8800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final target = calorieTarget ?? user.estimatedCalories;
    final value = consumed;
    final fill = value == null || target <= 0
        ? 0.0
        : (value / target).clamp(0.0, 1.0);
    final difference = value == null ? null : target - value;
    final remaining = difference == null
        ? 'Not loaded'
        : difference >= 0
        ? '${CalorieFormat.format(difference, grouped: true).replaceFirst(' Cal', '')} remaining'
        : '${CalorieFormat.format(-difference, grouped: true).replaceFirst(' Cal', '')} over goal';
    final ink = theme.colorScheme.onSurface;
    final textInk =
        primaryTextColor ?? DigiGymDashboardTheme.primaryTextOf(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final accent = detailIconColor ?? DigiGymSurfaces.of(context).accent;
    return DashboardGlassCard(
      key: const ValueKey('daily-calorie-progress'),
      padding: EdgeInsets.zero,
      cornerRadius: 24,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(.78, -.4),
                      radius: dark ? 1.18 : 1.1,
                      colors: [
                        const Color(0xFFCD731F)
                            .withValues(alpha: dark ? .06875 : .17),
                        const Color(0xFFB55224)
                            .withValues(alpha: dark ? .0225 : .085),
                        Colors.transparent,
                      ],
                      stops: const [0, .58, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final height =
                          (constraints.maxHeight * .8).clamp(
                            0.0,
                            constraints.maxWidth * .66,
                          ) *
                          .95 *
                          .65;
                      return Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6, right: 19),
                          child: Opacity(
                            opacity: dark ? .075 : .105,
                            child: Image.asset(
                              'assets/images/nutrition_flame_approved.png',
                              key: const ValueKey('calorie-flame-watermark'),
                              height: height,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DAILY CALORIE PROGRESS',
                    style: theme.textTheme.labelMedium?.copyWith(
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 17),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final digits = value == null
                          ? '—'
                          : CalorieFormat.format(
                              value,
                              grouped: true,
                            ).replaceFirst(' Cal', '');
                      final main = DashboardNumber(
                        key: const ValueKey('nutrition-consumed'),
                        value: digits,
                        fontSize: 48,
                        dotWeight: 860,
                        color: textInk,
                        fitToWidth: true,
                        shrinkWrap: true,
                      );
                      final goal = Text(
                        '/ ${CalorieFormat.format(target, grouped: true)}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          color: textInk,
                        ),
                      );
                      if (constraints.maxWidth < 260 ||
                          MediaQuery.textScalerOf(context).scale(14) > 21) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [main, goal],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(flex: 3, child: main),
                          const SizedBox(width: 8),
                          Flexible(flex: 2, child: goal),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 17),
                  Semantics(
                    label: value == null
                        ? 'Calorie progress unavailable'
                        : '$value of $target calories consumed',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        key: const ValueKey('calorie-progress-track'),
                        height: 12,
                        color: ink.withValues(alpha: dark ? .13 : .06),
                        alignment: Alignment.centerLeft,
                        child: TweenAnimationBuilder<double>(
                          duration: const Duration(milliseconds: 350),
                          tween: Tween(begin: 0, end: fill),
                          builder: (context, progress, _) =>
                              FractionallySizedBox(
                                widthFactor: progress,
                                heightFactor: 1,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFFF6D00),
                                        Color(0xFFFFAA00),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _CalorieProgressLabels(
                    consumed: value == null
                        ? 'Consumed: unavailable'
                        : 'Consumed: ${CalorieFormat.format(value, grouped: true)}',
                    remaining: remaining,
                    consumedStyle: theme.textTheme.bodySmall!.copyWith(
                      color: muted,
                    ),
                    remainingStyle: theme.textTheme.bodySmall!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: textInk,
                    ),
                  ),
                  const SizedBox(height: 13),
                  Divider(height: 1, color: ink.withValues(alpha: .1)),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.fitness_center_rounded,
                        size: 18,
                        color: accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          user.fitnessGoal,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 20,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        color: ink.withValues(alpha: .12),
                      ),
                      Icon(Icons.eco_rounded, size: 18, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          user.dietaryPreference,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DailyMacroSummary extends StatelessWidget {
  final DailyNutrition? totals;
  final bool colorLabels;
  const DailyMacroSummary({
    super.key,
    required this.totals,
    this.colorLabels = false,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final narrow =
          constraints.maxWidth < 300 ||
          MediaQuery.textScalerOf(context).scale(14) > 21;
      final width = narrow
          ? constraints.maxWidth
          : (constraints.maxWidth - 16) / 3;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (name, value, color) in [
            (
              'Protein',
              totals?.protein,
              NutritionMacroColors.of(context).protein,
            ),
            ('Carbs', totals?.carbs, NutritionMacroColors.of(context).carbs),
            ('Fat', totals?.fat, NutritionMacroColors.of(context).fat),
          ])
            SizedBox(
              width: width,
              child: DashboardGlassCard(
                cornerRadius: 17,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorLabels ? color : null,
                        fontWeight: colorLabels
                            ? NutritionMacroColors.labelWeight
                            : null,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      value?.label ?? '—',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if ((value?.unknownEntries ?? 0) > 0)
                      Text(
                        '${value!.unknownEntries} incomplete',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _CalorieProgressLabels extends StatelessWidget {
  final String consumed;
  final String remaining;
  final TextStyle consumedStyle;
  final TextStyle remainingStyle;
  const _CalorieProgressLabels({
    required this.consumed,
    required this.remaining,
    required this.consumedStyle,
    required this.remainingStyle,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      double width(String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
          maxLines: 1,
        )..layout();
        final result = painter.width;
        painter.dispose();
        return result;
      }

      final left = Text(
        consumed,
        key: const ValueKey('calorie-consumed-label'),
        style: consumedStyle,
      );
      final right = Text(
        remaining,
        key: const ValueKey('calorie-remaining-label'),
        style: remainingStyle,
        textAlign: TextAlign.end,
      );
      if (width(consumed, consumedStyle) +
              width(remaining, remainingStyle) +
              16 <=
          constraints.maxWidth) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [left, right],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [left, const SizedBox(height: 5), right],
      );
    },
  );
}
