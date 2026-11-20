import 'package:flutter/material.dart';

import '../models/nutrition.dart';
import '../models/user_profile.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../utils/calorie_format.dart';
import 'dashboard_glass_card.dart';
import 'dashboard_number.dart';

class DailyCalorieProgressCard extends StatelessWidget {
  final UserProfile user;
  final int? consumed;
  const DailyCalorieProgressCard({
    super.key,
    required this.user,
    required this.consumed,
  });
  static const orange = Color(0xFFFF8800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final target = user.estimatedCalories;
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
    final muted = theme.colorScheme.onSurfaceVariant;
    final accent = DigiGymSurfaces.of(context).accent;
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
                      center: const Alignment(.9, -.65),
                      radius: 1.3,
                      colors: [
                        orange.withValues(alpha: dark ? .085 : .055),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: -12,
              right: -22,
              width: 185,
              height: 185,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: dark ? .24 : .12,
                    child: Image.asset(
                      'assets/images/nutrition_flame.png',
                      fit: BoxFit.contain,
                    ),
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
                        color: ink,
                        fitToWidth: true,
                        shrinkWrap: true,
                      );
                      final goal = Text(
                        '/ ${CalorieFormat.format(target, grouped: true)}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          color: ink,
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
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 20,
                      runSpacing: 5,
                      children: [
                        Text(
                          value == null
                              ? 'Consumed: unavailable'
                              : 'Consumed: ${CalorieFormat.format(value, grouped: true)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                        Text(
                          remaining,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                      ],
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
  const DailyMacroSummary({super.key, required this.totals});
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
          for (final (name, value) in [
            ('Protein', totals?.protein),
            ('Carbs', totals?.carbs),
            ('Fat', totals?.fat),
          ])
            SizedBox(
              width: width,
              child: DashboardGlassCard(
                cornerRadius: 17,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: Theme.of(context).textTheme.labelMedium),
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
