import 'package:digigym/screens/meal_plan_editor.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/home_activity_colors.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/meal_recommendation_card.dart';
import 'package:digigym/widgets/meal_nutrition_summary.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/workout_glass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_diary_logged_card_layout_test.dart' as diary;
import 'duo_nutrition_summary_cards_test.dart' as summaries;
import 'recommended_workout_routines_widgets_test.dart'
    show revealAndTap, verticalIn;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String value) => find.byKey(ValueKey(value));
Finder get workspace => find.byType(NutritionWorkspace);

double contrast(Color a, Color b) {
  final values = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (values.last + .05) / (values.first + .05);
}

void accent(WidgetTester t, Finder target, bool dark) {
  final context = t.element(target);
  final theme = Theme.of(context);
  final expected = dark
      ? MealsTheme.diaryAccent(Brightness.dark)
      : DigiGymActionColors.of(context);
  expect(MealsTheme.actionColor(context), expected);
  expect(theme.colorScheme.primary, expected);
  expect(
    theme.textTheme.titleLarge!.color,
    dark ? MealsTheme.softPrimaryText : theme.colorScheme.onSurface,
  );
  expect(
    theme.textTheme.bodyMedium!.color,
    dark ? MealsTheme.softPrimaryText : theme.colorScheme.onSurface,
  );
  if (dark) {
    expect(theme.colorScheme.onSurface, DigiGymDarkColors.primaryText);
    expect(theme.colorScheme.onSurfaceVariant, DigiGymDarkColors.secondaryText);
    expect(
      contrast(expected, theme.colorScheme.surface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrast(theme.colorScheme.onPrimary, expected),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      theme.filledButtonTheme.style!.backgroundColor!.resolve({}),
      expected,
    );
    expect(
      theme.filledButtonTheme.style!.foregroundColor!.resolve({}),
      theme.colorScheme.onPrimary,
    );
    expect(theme.outlinedButtonTheme.style!.side!.resolve({})!.color, expected);
    // Disabled controls still delegate to their existing Material disabled styles.
    expect(
      theme.filledButtonTheme.style!.backgroundColor!.resolve({
        WidgetState.disabled,
      }),
      isNull,
    );
    expect(
      theme.iconButtonTheme.style!.foregroundColor!.resolve({
        WidgetState.disabled,
      }),
      isNull,
    );
  }
}

Future<void> cancel(WidgetTester t) async {
  await t.tap(find.text('Cancel'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Duo Meals uses scoped sage across tabs and dialogs wide=$wide dark=$dark',
        (t) async {
          final f = diary.DiaryFixture();
          await f.initialize();
          addTearDown(f.data.dispose);
          await diary.host(t, f, wide: wide, dark: dark);
          final rootTheme = t
              .widget<MaterialApp>(find.byType(MaterialApp))
              .theme;
          final first = f.items.first;
          final second = f.items[1];
          final log = key('log-scheduled-${first.id}');
          await revealAndTap(t, log, diary.diaryScroll(t, diary.card(first)));
          final confirm = find.widgetWithText(FilledButton, 'Confirm');
          accent(t, confirm, dark);
          await t.tap(confirm);
          await t.pumpAndSettle();
          final status = diary.status(diary.card(first));
          final success = DigiGymActionColors.of(t.element(status));
          expect(
            t
                .widget<Icon>(
                  find.descendant(of: status, matching: find.byType(Icon)),
                )
                .color,
            success,
          );
          expect(
            t
                .widget<Text>(
                  find.descendant(of: status, matching: find.text('Logged')),
                )
                .style!
                .color,
            success,
          );
          if (dark) {
            final menuIcon = find
                .descendant(
                  of: key('logged-scheduled-options-${first.id}'),
                  matching: find.byType(Icon),
                )
                .first;
            expect(
              IconTheme.of(t.element(menuIcon)).color,
              MealsTheme.diaryAccent(Brightness.dark),
            );
          }
          final chips = find.descendant(
            of: diary.card(first),
            matching: find.byType(MealMacroChip),
          );
          for (final element in chips.evaluate()) {
            final chip = find.byWidget(element.widget);
            final text = t.widget<Text>(
              find.descendant(of: chip, matching: find.byType(Text)),
            );
            final spans = (text.textSpan! as TextSpan).children!
                .cast<TextSpan>();
            final colors = Theme.of(element).colorScheme;
            expect(spans.first.style!.color, colors.onSurfaceVariant);
            expect(
              spans.last.style!.color,
              dark ? MealsTheme.softPrimaryText : colors.onSurface,
            );
            final container = t.widget<Container>(
              find.descendant(of: chip, matching: find.byType(Container)),
            );
            expect(
              (container.decoration! as BoxDecoration).color,
              colors.onSurface.withValues(alpha: .045),
            );
          }
          final remainingLog = key('log-scheduled-${second.id}');
          expect(
            t
                .widget<IconButton>(remainingLog)
                .style!
                .foregroundColor!
                .resolve({}),
            MealsTheme.actionColor(t.element(remainingLog)),
          );
          final calorie = find.descendant(
            of: diary.card(first),
            matching: find.text('420 Cal'),
          );
          expect(
            t.widget<Text>(calorie).style!.color,
            HomeActivityColors.calories(
              dark ? Brightness.dark : Brightness.light,
            ),
          );
          if (!wide) {
            await t.pageBack();
            await t.pumpAndSettle();
          }
          t.state<ScrollableState>(verticalIn(workspace)).position.jumpTo(0);
          await t.pumpAndSettle();
          final colors = Theme.of(t.element(workspace)).colorScheme;
          expect(
            t.widget<DashboardNumber>(key('nutrition-consumed')).color,
            dark ? MealsTheme.softPrimaryText : colors.onSurface,
          );
          expect(
            t.widget<Container>(key('calorie-progress-track')).color,
            colors.onSurface.withValues(alpha: dark ? .13 : .06),
          );
          final tabs = t.widget<TabBar>(find.byType(TabBar));
          expect(
            tabs.labelColor,
            MealsTheme.diaryAccent(dark ? Brightness.dark : Brightness.light),
          );
          expect(tabs.indicatorColor, tabs.labelColor);
          await revealAndTap(t, key('quick-log'), verticalIn(workspace));
          accent(t, key('save-quick-log'), dark);
          final search = t.widget<IconButton>(key('quick-log-usda-open'));
          expect(
            search.color,
            MealsTheme.actionColor(t.element(key('quick-log-usda-open'))),
          );
          final save = t.widget<FilledButton>(key('save-quick-log'));
          expect(
            save.style!.backgroundColor!.resolve({}),
            dark
                ? MealsTheme.diaryAccent(Brightness.dark)
                : DigiGymSurfaces.light.accent,
          );
          expect(
            save.style!.foregroundColor!.resolve({}),
            dark ? DigiGymDarkColors.graphite : Colors.white,
          );
          await t.tap(key('quick-log-usda-open'));
          await t.pumpAndSettle();
          expect(
            t.widget<IconButton>(key('quick-log-usda-submit')).color,
            MealsTheme.actionColor(t.element(key('quick-log-usda-submit'))),
          );
          await t.tap(key('quick-log-usda-back'));
          await t.pumpAndSettle();
          await cancel(t);
          await t.tap(find.widgetWithText(Tab, 'Recommended'));
          await t.pumpAndSettle();
          final recommendation = find.byType(MealRecommendationCard).first;
          accent(t, recommendation, dark);
          await revealAndTap(t, recommendation, verticalIn(workspace));
          final logMeal = find.widgetWithText(FilledButton, 'Log Meal');
          accent(t, logMeal, dark);
          final addPlan = find.widgetWithText(OutlinedButton, 'Add to Plan');
          if (dark) {
            expect(
              Theme.of(t.element(addPlan))
                  .outlinedButtonTheme
                  .style!
                  .foregroundColor!
                  .resolve({}),
              MealsTheme.diaryAccent(Brightness.dark),
            );
          }
          if (!wide) {
            await t.pageBack();
            await t.pumpAndSettle();
          }
          await t.tap(find.widgetWithText(Tab, 'My Plans'));
          await t.pumpAndSettle();
          final selectedCard = key('meal-plan-select-${f.plan.id}');
          await revealAndTap(t, selectedCard, verticalIn(workspace));
          final editor = find.byType(MealPlanEditor);
          if (wide && dark) {
            final planMenu = find.descendant(
              of: key('meal-plan-select-${f.plan.id}'),
              matching: find.byType(PopupMenuButton<String>),
            );
            expect(
              (t.widget<PopupMenuButton<String>>(planMenu).icon! as Icon).color,
              MealsTheme.diaryAccent(Brightness.dark),
            );
          }
          await summaries.show(t, key('edit-meal-plan'));
          accent(t, key('edit-meal-plan'), dark);
          expect(
            t.widget<IconButton>(key('edit-meal-plan')).color,
            MealsTheme.actionColor(t.element(editor)),
          );
          await summaries.show(t, key('plan-day-1'));
          if (dark) {
            expect(
              t.widget<ChoiceChip>(key('plan-day-1')).side!.color,
              MealsTheme.diaryAccent(Brightness.dark),
            );
          }
          await summaries.show(t, key('edit-meal-plan'));
          await t.tap(key('edit-meal-plan'));
          await t.pumpAndSettle();
          accent(t, key('save-plan-name'), dark);
          await cancel(t);
          await summaries.show(t, key('add-planned-meal'));
          accent(t, key('add-planned-meal'), dark);
          await t.tap(key('add-planned-meal'));
          await t.pumpAndSettle();
          accent(t, find.widgetWithText(FilledButton, 'Save'), dark);
          await cancel(t);
          // The source recipe's ingredient editor is a pushed route, not a dialog.
          await summaries.show(t, key('expand-planned-meal-${first.id}'));
          await t.tap(key('expand-planned-meal-${first.id}'));
          await t.pumpAndSettle();
          await summaries.show(t, key('edit-meal-ingredients-${first.id}'));
          await t.tap(key('edit-meal-ingredients-${first.id}'));
          await t.pumpAndSettle();
          await t.scrollUntilVisible(
            key('save-food'),
            160,
            scrollable: verticalIn(find.byType(FoodEntryEditor)),
          );
          await t.pumpAndSettle();
          accent(t, key('save-food'), dark);
          await t.pageBack();
          await t.pumpAndSettle();
          expect(f.source.rows, hasLength(1));
          expect(f.data.activeMealPlanId, f.plan.id);
          expect(f.source.savedPlans.single.name, f.plan.name);
          expect(
            t.widget<MaterialApp>(find.byType(MaterialApp)).theme,
            same(rootTheme),
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'Android Meals and non-Meals shared controls keep their previous accents',
    (t) async {
      final f = diary.DiaryFixture();
      await f.initialize();
      addTearDown(f.data.dispose);
      await diary.host(
        t,
        f,
        wide: true,
        dark: true,
        platform: TargetPlatform.android,
      );
      expect(MealsTheme.sageAccentOf(t.element(workspace)), isNull);
      expect(
        Theme.of(t.element(workspace)).textTheme.titleLarge!.color,
        DigiGymDarkColors.primaryText,
      );
      expect(
        Theme.of(t.element(workspace)).colorScheme.primary,
        DigiGymDarkColors.loginGreen,
      );
      final original = DigiGymDashboardTheme.content(
        DigiGymDashboardTheme.dark(ThemeData(platform: TargetPlatform.iOS)),
      );
      final surfaces = original.extension<DigiGymSurfaces>()!;
      await t.pumpWidget(
        MaterialApp(
          theme: original,
          home: const Scaffold(
            body: WorkoutGlassCard(
              selectionOutline: true,
              child: Text('Workout'),
            ),
          ),
        ),
      );
      final context = t.element(find.byType(WorkoutGlassCard));
      expect(MealsTheme.sageAccentOf(context), isNull);
      expect(DigiGymActionColors.of(context), DigiGymDarkColors.loginGreen);
      expect(
        Theme.of(context).extension<DigiGymSurfaces>()!.glass,
        surfaces.glass,
      );
      expect(
        MealsTheme.apply(
          original.copyWith(brightness: Brightness.light),
          sage: true,
        ).brightness,
        Brightness.light,
      );
      await t.pumpWidget(const SizedBox());
    },
  );
}
