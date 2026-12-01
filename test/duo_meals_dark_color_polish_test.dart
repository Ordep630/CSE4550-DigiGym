import 'dart:convert';

import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_nutrition_summary_cards_test.dart' as summaries;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder status(Finder parent) =>
    find.descendant(of: parent, matching: find.text('Active Plan'));

List<TextStyle?> styles(TextTheme t) => [
  t.displayLarge,
  t.displayMedium,
  t.displaySmall,
  t.headlineLarge,
  t.headlineMedium,
  t.headlineSmall,
  t.titleLarge,
  t.titleMedium,
  t.titleSmall,
  t.bodyLarge,
  t.bodyMedium,
  t.bodySmall,
  t.labelLarge,
  t.labelMedium,
  t.labelSmall,
];

void main() {
  setUpAll(loadWorkoutVisualFonts);
  test('Meals softens only primary text, preserving typography and surface/semantic colors', () {
    final original = DigiGymDashboardTheme.content(
      DigiGymDashboardTheme.dark(ThemeData(platform: TargetPlatform.iOS)),
    );
    final base = original.copyWith(
      textTheme: original.textTheme.copyWith(
        bodySmall: original.textTheme.bodySmall!.copyWith(
          color: original.colorScheme.onSurfaceVariant,
        ),
        labelSmall: original.textTheme.labelSmall!.copyWith(
          color: original.colorScheme.error,
        ),
      ),
    );
    final result = MealsTheme.apply(base, sage: true);
    expect(result.textTheme.titleLarge!.color, MealsTheme.softPrimaryText);
    expect(result.textTheme.bodySmall, base.textTheme.bodySmall);
    expect(result.textTheme.labelSmall, base.textTheme.labelSmall);
    final before = styles(base.textTheme), after = styles(result.textTheme);
    for (var i = 0; i < before.length; i++) {
      expect(after[i]!.copyWith(color: before[i]!.color), before[i]);
    }
    expect(result.colorScheme.onSurface, base.colorScheme.onSurface);
    expect(
      result.colorScheme.onSurfaceVariant,
      base.colorScheme.onSurfaceVariant,
    );
    expect(result.colorScheme.error, base.colorScheme.error);
    expect(result.colorScheme.outlineVariant, base.colorScheme.outlineVariant);
    expect(
      result.appBarTheme.foregroundColor,
      base.appBarTheme.foregroundColor,
    );
    final prior = base.extension<DigiGymSurfaces>()!,
        surfaces = result.extension<DigiGymSurfaces>()!;
    expect(surfaces.glass, prior.glass);
    expect(surfaces.glassLighting, prior.glassLighting);
    expect(surfaces.glassEdge, prior.glassEdge);
    expect(surfaces.glassShadow, prior.glassShadow);
    expect(surfaces.background, prior.background);
    expect(surfaces.atmosphere, prior.atmosphere);
    expect(MealsTheme.apply(base).textTheme, same(base.textTheme));
    final light = DigiGymDashboardTheme.content(
      DigiGymDashboardTheme.light(ThemeData(platform: TargetPlatform.iOS)),
    );
    expect(MealsTheme.apply(light, sage: true), same(light));
  });

  for (final wide in [false, true]) {
    testWidgets(
      'Duo dark Active Plan remains vibrant in built-in/custom cards and headers wide=$wide',
      (t) async {
        final f = diary.DiaryFixture();
        await f.initialize();
        addTearDown(f.data.dispose);
        final saved = jsonEncode(
          f.source.savedPlans.map((p) => p.toJson()).toList(),
        );
        await summaries.openPlan(t, f, wide: wide, dark: true);
        final editor = find.byType(MealPlanEditor);
        await summaries.show(t, key('meal-plan-active-status'));
        expect(
          t.widget<Text>(key('meal-plan-active-status')).style!.color,
          DigiGymActionColors.of(t.element(editor)),
        );
        expect(
          t.widget<Text>(key('meal-plan-title')).style!.color,
          MealsTheme.softPrimaryText,
        );
        expect(
          t.widget<IconButton>(key('edit-meal-plan')).color,
          MealsTheme.diaryAccent(Brightness.dark),
        );
        if (!wide) {
          await t.pageBack();
          await t.pumpAndSettle();
        }
        final workspace = find.byType(NutritionWorkspace);
        final custom = key('meal-plan-select-${f.plan.id}');
        await revealAndTap(t, custom, verticalIn(workspace));
        if (!wide) {
          await t.pageBack();
          await t.pumpAndSettle();
        }
        expect(
          t.widget<Text>(status(custom)).style!.color,
          DigiGymActionColors.of(t.element(custom)),
        );
        await f.data.useMealPlan(0);
        await t.pumpAndSettle();
        final builtIn = key('recommended-meal-plan');
        await t.scrollUntilVisible(
          builtIn,
          -100,
          scrollable: verticalIn(workspace),
        );
        await t.pumpAndSettle();
        expect(
          t.widget<Text>(status(builtIn)).style!.color,
          DigiGymActionColors.of(t.element(builtIn)),
        );
        await t.tap(builtIn);
        await t.pumpAndSettle();
        await summaries.show(t, key('meal-plan-active-status'));
        expect(
          t.widget<Text>(key('meal-plan-active-status')).style!.color,
          DigiGymActionColors.of(t.element(editor)),
        );
        expect(key('edit-meal-plan'), findsNothing);
        expect(
          jsonEncode(f.source.savedPlans.map((p) => p.toJson()).toList()),
          saved,
        );
        expect(f.source.rows, isEmpty);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
