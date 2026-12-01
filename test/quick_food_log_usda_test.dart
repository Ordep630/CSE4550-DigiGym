import 'dart:async';

import 'package:digigym/screens/quick_food_log_dialog.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/digigym_dialog.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as native;
import 'support/memory_nutrition_source.dart';
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

class _CatalogSource extends MemoryNutritionSource {
  final queries = <String>[];
  FoodSearchResult response = FoodSearchResult(foods: [], status: 'ready');
  final pending = <String, Completer<FoodSearchResult>>{};
  bool fail = false;

  @override
  Future<FoodSearchResult> searchCatalog(String query) async {
    queries.add(query);
    if (fail) throw StateError('Isolated search failure');
    return pending[query]?.future ?? response;
  }
}

FoodSearchFood food(String name, {int id = 1234}) => FoodSearchFood(
  name: name,
  portion: FoodPortion(
    quantity: 100,
    unit: 'g',
    referenceQuantity: 100,
    referenceUnit: 'g',
    referenceCalories: 53.5,
    referenceProtein: 1.23456789,
    referenceCarbs: null,
    referenceFat: 0,
    sourceType: 'USDA',
    sourceId: '$id',
    description: 'USDA FoodData Central · nutrients per 100 g',
  ),
);

Finder k(String key) => find.byKey(ValueKey(key));

String value(WidgetTester t, String field) =>
    t.widget<TextFormField>(k('quick-log-$field')).controller!.text;

Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<({NutritionController data, ValueNotifier<bool> pose})> _host(
  WidgetTester t,
  _CatalogSource source, {
  bool wide = false,
  bool dark = false,
  TargetPlatform platform = TargetPlatform.iOS,
  bool geometry = true,
  double keyboard = 0,
}) async {
  final data = NutritionController(
    source: source,
    accountId: source.ownerId!,
    clock: () => DateTime(2026, 11, 29, 12, 34, 56),
    mealPlanPreferenceStorage: MemoryScheduleStorage(),
  );
  data.date = DateTime(2026, 11, 28);
  await data.initialize();
  final pose = ValueNotifier(wide);
  addTearDown(() async {
    await t.pumpWidget(const SizedBox());
    data.dispose();
    pose.dispose();
  });
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = wide ? native.rightRegions.size : const Size(466, 778);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  final base = ThemeData(platform: platform, useMaterial3: true);
  await t.pumpWidget(
    MaterialApp(
      theme: DigiGymDashboardTheme.content(
        dark
            ? DigiGymDashboardTheme.dark(base)
            : DigiGymDashboardTheme.light(base),
      ),
      builder: (context, child) => ValueListenableBuilder<bool>(
        valueListenable: pose,
        builder: (context, wide, _) {
          final regions = wide
              ? native.rightRegions
              : native.outerPortraitRegions;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: regions.safeArea,
              viewPadding: regions.safeArea,
              viewInsets: EdgeInsets.only(bottom: keyboard),
            ),
            child: DuoLayout(
              pose: regions.pose,
              expandedLandscape: wide,
              sideNavigation: wide,
              navigationRegions: geometry ? regions : null,
              child: child!,
            ),
          );
        },
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: const ValueKey('open-quick-log'),
            onPressed: () => showDialog<QuickFoodLogResult>(
              context: context,
              barrierDismissible: false,
              builder: (_) => QuickFoodLogDialog(controller: data),
            ),
            child: const Text('Open Quick Log'),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  await tap(t, k('open-quick-log'));
  return (data: data, pose: pose);
}

Future<void> search(WidgetTester t, String query) async {
  await t.enterText(k('quick-log-usda-query'), query);
  await t.pump();
  await t.tap(k('quick-log-usda-submit'));
  await t.pump();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);

  testWidgets(
    'ranked USDA rows select the original food and preserve its nutrition and one-save workflow',
    (t) async {
      final pastry = food('Croissants, apple', id: 11);
      final raw = food('Apples, raw, with skin', id: 22);
      final source = _CatalogSource()
        ..response = FoodSearchResult(foods: [pastry, raw], status: 'ready');
      await _host(t, source);
      await tap(t, k('quick-log-usda-open'));
      await search(t, 'Apple');
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: k('quick-log-usda-result-0'),
          matching: find.text(raw.name),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: k('quick-log-usda-result-1'),
          matching: find.text(pastry.name),
        ),
        findsOneWidget,
      );
      expect(source.response.foods, [pastry, raw]);
      await tap(t, k('quick-log-usda-result-0'));
      expect(value(t, 'name'), raw.name);
      expect(value(t, 'calories'), '53.5');
      expect(value(t, 'protein'), '1.23456789');
      expect(value(t, 'carbs'), isEmpty);
      await tap(t, k('save-quick-log'));
      expect(source.writes, 1);
      final saved = source.rows.single;
      expect(saved.portion!.sourceId, raw.portion.sourceId);
      expect(saved.portion!.referenceCalories, raw.portion.referenceCalories);
      expect(saved.portion!.referenceQuantity, 100);
      expect(saved.portion!.referenceUnit, 'g');
      expect(t.takeException(), isNull);
    },
  );

  for (final wide in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'USDA selection uses explicit grams, editable known nutrients and one Quick Log save wide=$wide dark=$dark',
        (t) async {
          final source = _CatalogSource()
            ..response = FoodSearchResult(
              foods: [food('USDA example food')],
              status: 'ready',
            );
          final h = await _host(t, source, wide: wide, dark: dark);
          final nameHeight = t.getSize(k('quick-log-name')).height;
          expect(nameHeight, t.getSize(k('quick-log-calories')).height);
          expect(
            t.widget<IconButton>(k('quick-log-usda-open')).color,
            DigiGymActionColors.of(t.element(k('quick-log-usda-open'))),
          );
          await t.enterText(k('quick-log-name'), 'Existing manual name');
          await t.enterText(k('quick-log-carbs'), '99');
          await tap(t, k('quick-log-usda-open'));
          expect(source.queries, ['Existing manual name']);
          expect(find.byType(Dialog), findsOneWidget);
          expect(find.byType(DigiGymDialog), findsOneWidget);
          expect(find.text('USDA Food Search'), findsOneWidget);
          expect(find.text('53.5 Cal per 100 g'), findsOneWidget);
          expect(source.writes, 0);
          await tap(t, k('quick-log-usda-result-0'));
          expect(value(t, 'name'), 'USDA example food');
          expect(value(t, 'calories'), '53.5');
          expect(value(t, 'protein'), '1.23456789');
          expect(value(t, 'carbs'), isEmpty);
          expect(value(t, 'fat'), '0');
          expect(find.text('Nutrition for 100 g · editable'), findsOneWidget);
          expect(t.getSize(k('quick-log-name')).height, nameHeight);
          await t.enterText(k('quick-log-name'), 'Edited food name');
          await t.enterText(k('quick-log-calories'), '60.5');
          await t.enterText(k('quick-log-protein'), '3.75');
          await tap(t, k('save-quick-log'));
          expect(source.writes, 1);
          final saved = source.rows.single;
          expect(saved.name, 'Edited food name');
          expect(saved.calories, 61);
          expect(saved.proteinGrams, 3.75);
          expect(saved.carbohydrateGrams, isNull);
          expect(saved.fatGrams, 0);
          expect(saved.portion!.quantity, 100);
          expect(saved.portion!.unit, 'g');
          expect(saved.portion!.referenceQuantity, 100);
          expect(saved.portion!.referenceUnit, 'g');
          expect(saved.portion!.sourceType, 'USDA');
          expect(saved.portion!.sourceId, '1234');
          expect(saved.mealCategory, 'Snacks');
          expect(saved.requestId, isNotEmpty);
          expect(saved.consumedAt, DateTime(2026, 11, 28, 12, 34, 56));
          expect(h.data.totals!.calories, 61);
          expect(h.data.totals!.protein.known, 3.75);
          expect(find.byType(QuickFoodLogDialog), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'USDA Back and system Back retain manual input and discard late results',
    (t) async {
      final source = _CatalogSource();
      await _host(t, source);
      final draft = {
        'name': 'Manual draft',
        'calories': '222',
        'protein': '5.5',
        'carbs': '17',
        'fat': '9',
      };
      for (final field in draft.entries) {
        await t.enterText(k('quick-log-${field.key}'), field.value);
      }
      final delayed = Completer<FoodSearchResult>();
      source.pending['Manual draft'] = delayed;
      await t.tap(k('quick-log-usda-open'));
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tap(t, k('quick-log-usda-back'));
      delayed.complete(
        FoodSearchResult(foods: [food('Late result')], status: 'ready'),
      );
      await t.pumpAndSettle();
      for (final field in draft.entries) {
        expect(value(t, field.key), field.value);
      }
      await tap(t, k('quick-log-usda-open'));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(QuickFoodLogDialog), findsOneWidget);
      for (final field in draft.entries) {
        expect(value(t, field.key), field.value);
      }
      await tap(t, k('cancel-quick-log'));
      expect(source.writes, 0);
      expect(source.rows, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'USDA query validation, empty results, unavailable search and Retry remain distinct',
    (t) async {
      final source = _CatalogSource();
      await _host(t, source);
      await tap(t, k('quick-log-usda-open'));
      await tap(t, k('quick-log-usda-submit'));
      expect(source.queries, isEmpty);
      expect(
        find.text('Enter 2–100 characters to search USDA.'),
        findsOneWidget,
      );
      await search(t, 'apple');
      await t.pumpAndSettle();
      expect(
        find.text('No matching foods with reported calories.'),
        findsOneWidget,
      );
      source.response = FoodSearchResult(foods: [], status: 'unconfigured');
      await tap(t, k('quick-log-usda-submit'));
      expect(
        find.textContaining('USDA search is not configured'),
        findsOneWidget,
      );
      expect(
        find.text('No matching foods with reported calories.'),
        findsNothing,
      );
      source.response = FoodSearchResult(foods: [], status: 'unavailable');
      await tap(t, find.text('Retry search'));
      expect(find.textContaining('USDA search is unavailable'), findsOneWidget);
      source.fail = true;
      await tap(t, find.text('Retry search'));
      expect(
        find.textContaining('Could not search USDA foods.'),
        findsOneWidget,
      );
      source.fail = false;
      source.response = FoodSearchResult(
        foods: [food('Apple')],
        status: 'ready',
      );
      await tap(t, find.text('Retry search'));
      expect(find.text('Apple'), findsOneWidget);
      expect(source.writes, 0);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'USDA ignores older requests and never populates a changed account or day',
    (t) async {
      final source = _CatalogSource();
      final h = await _host(t, source);
      await tap(t, k('quick-log-usda-open'));
      final older = Completer<FoodSearchResult>();
      final newer = Completer<FoodSearchResult>();
      source.pending['old query'] = older;
      source.pending['new query'] = newer;
      await search(t, 'old query');
      await search(t, 'new query');
      expect(source.queries, ['old query', 'new query']);
      newer.complete(
        FoodSearchResult(foods: [food('New result')], status: 'ready'),
      );
      await t.pumpAndSettle();
      older.complete(
        FoodSearchResult(foods: [food('Old result')], status: 'ready'),
      );
      await t.pumpAndSettle();
      expect(find.text('New result'), findsOneWidget);
      expect(find.text('Old result'), findsNothing);
      h.data.date = DateTime(2026, 11, 27);
      await tap(t, k('quick-log-usda-result-0'));
      expect(
        find.textContaining('account or diary date changed'),
        findsOneWidget,
      );
      await tap(t, k('quick-log-usda-back'));
      expect(value(t, 'name'), isEmpty);
      await tap(t, k('cancel-quick-log'));
      h.data.date = DateTime(2026, 11, 28);
      await tap(t, k('open-quick-log'));
      await tap(t, k('quick-log-usda-open'));
      final pending = Completer<FoodSearchResult>();
      source.pending['account change'] = pending;
      await search(t, 'account change');
      source.ownerId = '00000000-0000-4000-8000-000000000121';
      pending.complete(
        FoodSearchResult(
          foods: [food('Wrong account result')],
          status: 'ready',
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.textContaining('account or diary date changed'),
        findsOneWidget,
      );
      expect(find.text('Wrong account result'), findsNothing);
      expect(source.writes, 0);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'USDA search keeps one responsive popup through Duo posture changes and keyboard scrolling',
    (t) async {
      final source = _CatalogSource()
        ..response = FoodSearchResult(
          foods: [
            for (var i = 0; i < 15; i++)
              food('Long descriptive USDA food result number $i', id: i + 1),
          ],
          status: 'ready',
        );
      final h = await _host(t, source, keyboard: 220);
      await tap(t, k('quick-log-usda-open'));
      final state = t.state(find.byType(QuickFoodLogDialog));
      await search(t, 'food');
      await t.pumpAndSettle();
      expect(
        t.getRect(k('quick-log-usda-back')).bottom,
        lessThanOrEqualTo(778 - 220),
      );
      t.view.physicalSize = native.rightRegions.size;
      h.pose.value = true;
      await t.pumpAndSettle();
      expect(t.state(find.byType(QuickFoodLogDialog)), same(state));
      expect(find.byType(Dialog), findsOneWidget);
      expect(
        t.getRect(k('quick-log-usda-back')).bottom,
        lessThanOrEqualTo(native.rightRegions.size.height - 220),
      );
      await tap(t, k('quick-log-usda-result-14'));
      expect(value(t, 'name'), 'Long descriptive USDA food result number 14');
      expect(t.state(find.byType(QuickFoodLogDialog)), same(state));
      await tap(t, k('save-quick-log'));
      expect(source.rows.single.portion!.sourceId, '15');
      expect(t.takeException(), isNull);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'native Android gains USDA while non-Duo iOS keeps manual entry platform=$platform',
      (t) async {
        final source = _CatalogSource();
        await _host(
          t,
          source,
          platform: platform,
          geometry: platform == TargetPlatform.android,
        );
        expect(
          k('quick-log-usda-open'),
          platform == TargetPlatform.android ? findsOneWidget : findsNothing,
        );
        await t.enterText(k('quick-log-name'), 'Manual food');
        await t.enterText(k('quick-log-calories'), '90');
        await tap(t, k('save-quick-log'));
        expect(source.queries, isEmpty);
        expect(source.writes, 1);
        expect(source.rows.single.portion!.unit, 'serving');
        expect(source.rows.single.proteinGrams, isNull);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Android selects USDA grams and preserves unknown macros through the existing save',
    (t) async {
      final source = _CatalogSource()
        ..response = FoodSearchResult(
          foods: [food('Apples, raw, with skin', id: 987)],
          status: 'ready',
        );
      await _host(t, source, platform: TargetPlatform.android, geometry: false);
      await tap(t, k('quick-log-usda-open'));
      await search(t, 'Apple');
      await t.pumpAndSettle();
      await tap(t, k('quick-log-usda-result-0'));
      expect(value(t, 'name'), 'Apples, raw, with skin');
      expect(value(t, 'carbs'), isEmpty);
      await tap(t, k('save-quick-log'));
      expect(source.rows.single.portion!.sourceId, '987');
      expect(source.rows.single.portion!.referenceQuantity, 100);
      expect(source.rows.single.portion!.referenceUnit, 'g');
      expect(source.rows.single.carbohydrateGrams, isNull);
      expect(source.writes, 1);
      expect(t.takeException(), isNull);
    },
  );
}
