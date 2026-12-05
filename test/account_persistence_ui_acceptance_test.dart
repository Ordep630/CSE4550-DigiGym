import 'dart:convert';
import 'dart:io';

import 'package:digigym/models/meal.dart';
import 'package:digigym/models/nutrition.dart';
import 'package:digigym/models/grocery_amount.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/custom_workouts_workspace.dart';
import 'package:digigym/screens/food_entry_editor.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/nutrition_goals_screen.dart';
import 'package:digigym/screens/login_screen.dart';
import 'package:digigym/screens/quick_food_log_dialog.dart';
import 'package:digigym/screens/saved_grocery_lists_screen.dart';
import 'package:digigym/screens/workout_preferences_screen.dart';
import 'package:digigym/services/account_document_storage.dart';
import 'package:digigym/services/digigym_api.dart';
import 'package:digigym/services/grocery_list_controller.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/services/nutrition_controller.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/services/recommendation_preferences.dart';
import 'package:digigym/services/serverpod_digigym_data_source.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/grocery_unit_selector.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart'
    hide IngredientUnit;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_persistence_http_test.dart'
    show DisposablePersistenceBackend, persistenceClient;
import 'duo_custom_exercise_picker_test.dart' show choose;
import 'duo_home_layout_test.dart' as native;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));

// Real HTTP is restricted by the fixture URL to an isolated loopback server;
// the working apps and port 8180 are never used by these tests.
class _LocalHttp extends HttpOverrides {
  // A real local client is needed inside the widget-test HTTP override zone.
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.connectionTimeout = const Duration(seconds: 8);
    return client;
  }
}

// Only the search candidate is synthetic. Selection, portion calculation, saving,
// editing and all subsequent reads use the production HTTP endpoints.
class _SearchSource extends ServerpodDigiGymDataSource {
  _SearchSource(DigiGymApi api) : super(api: api);
  @override
  Future<FoodSearchResult> searchCatalog(String query) async =>
      FoodSearchResult(
        status: 'ready',
        foods: [
          FoodSearchFood(
            name: 'Synthetic apple fixture',
            portion: FoodPortion(
              quantity: 100,
              unit: 'g',
              referenceQuantity: 100,
              referenceUnit: 'g',
              referenceCalories: 52,
              referenceProtein: null,
              referenceCarbs: 14,
              referenceFat: .2,
              sourceType: 'USDA',
              sourceId: '171688',
            ),
          ),
        ],
      );
}

Future<void> network(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 120; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await t.pump(const Duration(milliseconds: 40));
    if (done()) {
      await t.pump(const Duration(milliseconds: 300));
      return;
    }
  }
  final messages = t
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data ?? '')
      .where(
        (v) => RegExp(
          'Could not|Enter|Keep|Invalid|valid|unknown|Retry',
          caseSensitive: false,
        ).hasMatch(v),
      )
      .toList();
  fail(
    'The isolated HTTP operation did not finish. Visible validation: $messages',
  );
}

Future<T> persist<T>(WidgetTester t, Future<T> Function() operation) async {
  var done = false;
  T? result;
  Object? failure;
  StackTrace? trace;
  operation().then(
    (value) {
      result = value;
      done = true;
    },
    onError: (Object e, StackTrace st) {
      failure = e;
      trace = st;
      done = true;
    },
  );
  await network(t, () => done);
  if (failure != null) Error.throwWithStackTrace(failure!, trace!);
  return result as T;
}

Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  for (var i = 0; i < 20 && target.hitTestable().evaluate().isEmpty; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump();
}

void main() {
  late DisposablePersistenceBackend backend;
  setUpAll(() async {
    await loadWorkoutVisualFonts();
    backend = DisposablePersistenceBackend();
    await backend.start();
  });
  tearDownAll(() async => backend.stop());

  for (final android in [true, false]) {
    testWidgets(
      '${android ? 'Android' : 'Duo portrait'} forms persist through real HTTP and a fresh cache',
      (t) async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final url = backend.ready['url'] as String;
          final parsed = Uri.parse(url);
          expect(parsed.host, anyOf('127.0.0.1', 'localhost'));
          expect(parsed.port, isNot(8180));
          final email =
              'synthetic-ui-${android ? 'android' : 'duo'}@example.test';
          const password = 'SyntheticUiPassword123!';
          final client = await t.runAsync(() => persistenceClient(url));
          final api = DigiGymApi(client: client!);
          await t.runAsync(() async {
            final request = await api.startRegistration(email);
            final code = File('${backend.root.path}/registration-$request')
                .readAsStringSync();
            await api.finishRegistration(
              requestId: request,
              verificationCode: code,
              password: password,
            );
            await api.updateProfile(
              UserProfile(
                accountId: api.authenticatedAccountId,
                name: 'Synthetic UI',
                email: email,
                fitnessGoal: 'Build Muscle',
              ),
            );
          });
          final user = (await t.runAsync(api.restoreProfile))!;
          final account = api.authenticatedAccountId!;
          late AccountDocumentStorage storage;
          late _SearchSource source;
          late NutritionController nutrition;
          late GroceryListController groceries;
          late LocalWorkoutPlans plans;
          late NutritionGoalPreferences goals;
          late RecommendationPreferences preferences;
          await t.runAsync(() async {
            storage = AccountDocumentStorage(
              accountId: account,
              remote: api,
              cache: MemoryScheduleStorage(),
            );
            source = _SearchSource(api);
            nutrition = NutritionController(
              source: source,
              accountId: account,
              mealPlanPreferenceStorage: storage,
            );
            groceries = GroceryListController(
              accountKey: account,
              storage: storage,
            );
            plans = LocalWorkoutPlans(accountId: account, storage: storage);
            goals = NutritionGoalPreferences(
              accountId: account,
              storage: storage,
            );
            preferences = RecommendationPreferences(
              accountId: account,
              storage: storage,
            );
            await nutrition.initialize();
            await nutrition.mealRecipes.initialize();
            await groceries.initialize();
            await plans.initialize();
            await goals.initialize();
            await preferences.initialize();
          });
          final size = android
              ? const Size(430, 900)
              : native.innerPortraitRegions.size;
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = size;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          Future<void> mount(Widget child) async {
            await t.pumpWidget(
              MaterialApp(
                key: UniqueKey(),
                theme: DigiGymDashboardTheme.light(
                  ThemeData(
                    platform: android
                        ? TargetPlatform.android
                        : TargetPlatform.iOS,
                  ),
                ),
                builder: (_, content) => MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    padding: android
                        ? const EdgeInsets.only(bottom: 24)
                        : native.innerPortraitRegions.safeArea,
                    viewPadding: android
                        ? const EdgeInsets.only(bottom: 24)
                        : native.innerPortraitRegions.safeArea,
                  ),
                  child: DuoPoseScope(
                    deviceProfile: android
                        ? DeviceLayoutProfile.standard
                        : DeviceLayoutProfile.iPhoneDuo,
                    navigationRegions: android
                        ? null
                        : native.innerPortraitRegions,
                    observeNativeRegions: false,
                    child: content!,
                  ),
                ),
                home: Scaffold(body: child),
              ),
            );
            await t.pump(const Duration(milliseconds: 300));
          }

          // The actual Quick Log selection and Save handlers write a USDA-backed log.
          await mount(
            Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const ValueKey('open-quick'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => QuickFoodLogDialog(controller: nutrition),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          );
          await tap(t, key('open-quick'));
          await tap(t, key('quick-log-usda-open'));
          await t.enterText(key('quick-log-usda-query'), 'apple');
          await tap(t, key('quick-log-usda-submit'));
          await tap(t, key('quick-log-usda-result-0'));
          await tap(t, key('save-quick-log'));
          await network(
            t,
            () => find.byType(QuickFoodLogDialog).evaluate().isEmpty,
          );
          var food = (await t.runAsync(api.foodHistory))!.single;
          expect(food.calories, 52);
          expect(food.fdcId, 171688);
          expect(food.proteinGrams, isNull);
          var saved = false;
          await mount(
            FoodEntryEditor(
              controller: nutrition,
              entry: food,
              onFinished: (_) => saved = true,
              duoDiary: !android,
            ),
          );
          await t.enterText(key('food-quantity'), '150');
          await tap(t, key('save-food'));
          await network(t, () => saved);
          final edited = (await t.runAsync(api.foodHistory))!.single;
          expect(edited.id, food.id);
          expect(edited.calories, 78);

          // Create the meal plan through its existing name dialog.
          await mount(
            NutritionWorkspace(
              user: user,
              controller: nutrition,
              recommendations: const [],
              groceries: groceries,
            ),
          );
          await tap(t, find.widgetWithText(Tab, 'My Plans'));
          await tap(t, key('create-meal-plan'));
          await t.enterText(key('meal-plan-name'), 'Synthetic reusable plan');
          await tap(t, key('save-plan-name'));
          await network(t, () => nutrition.plans.isNotEmpty && !nutrition.busy);
          final plan = nutrition.plans.single;
          saved = false;
          await mount(
            FoodEntryEditor(
              controller: nutrition,
              planId: plan.id,
              template: FoodTemplate(
                'Synthetic recipe',
                manualFoodPortion().copyWith(
                  referenceCalories: 420,
                  referenceCarbs: 55,
                ),
              ),
              onFinished: (_) => saved = true,
            ),
          );
          await tap(t, key('add-recipe-ingredient'));
          await t.enterText(key('recipe-ingredient-name'), 'Synthetic sauce');
          await tap(t, find.byType(GroceryUnitSelector));
          await tap(t, key('grocery-unit-milliliter'));
          await t.enterText(key('recipe-ingredient-quantity'), '15');
          await tap(t, key('save-recipe-ingredient'));
          await tap(t, key('save-food'));
          await network(t, () => saved);
          await persist(t, () => nutrition.mealPlanPreference.select(plan.id));
          final item = (await t.runAsync(() => api.planItems(plan.id!)))!
              .single;
          var recipe = nutrition.mealRecipes.recipes.single;
          expect(recipe.ingredients.single.amount.unit, GroceryUnit.milliliter);
          expect(recipe.portion.referenceProtein, isNull);
          expect(item.recipeSnapshot, contains('milliliter'));
          final originalRecipe = recipe;
          saved = false;
          await mount(
            FoodEntryEditor(
              controller: nutrition,
              planId: plan.id,
              planItem: item,
              onFinished: (_) => saved = true,
            ),
          );
          await tap(t, find.widgetWithText(ListTile, 'Synthetic sauce'));
          await t.enterText(key('recipe-ingredient-quantity'), '20');
          await tap(t, key('save-recipe-ingredient'));
          await tap(t, key('save-food'));
          await network(t, () => saved);
          final changedItem = (await t.runAsync(() => api.planItems(plan.id!)))!
              .single;
          expect(changedItem.id, item.id);
          recipe = nutrition.mealRecipes.find(changedItem.portion.sourceId)!;
          expect(recipe.ingredients.single.amount.value, 20);
          expect(recipe.ingredients.single.amount.unit, GroceryUnit.milliliter);
          expect(
            nutrition.mealRecipes.find(originalRecipe.id)!.toJson(),
            originalRecipe.toJson(),
          );

          // Actual plan editor and in-popup 64-exercise browser.
          var workoutSaved = false;
          await mount(
            CustomWorkoutPlanEditor(
              store: plans,
              user: user,
              onSaved: (_) => workoutSaved = true,
            ),
          );
          await t.enterText(key('custom-workout-name'), 'Synthetic strength');
          await tap(t, key('add-custom-exercise'));
          await choose(t, 'Goblet Squat');
          await tap(t, key('confirm-custom-exercise'));
          await t.enterText(
            find.byKey(const ValueKey(('custom-workout-title', 0))),
            'Synthetic training day',
          );
          await tap(t, key('save-custom-workout'));
          await network(t, () => workoutSaved);
          final workout = plans.plans.single;
          await persist(t, () => plans.usePlan(workout.id));

          // Existing grocery checkbox and saved-list name dialog persist together.
          final grocery = (await t.runAsync(() async {
            final item = groceries.addCustom(
              'Synthetic sauce',
              quantity: const IngredientQuantity(25, IngredientUnit.milliliter),
            );
            await groceries.flush();
            return item;
          }))!;
          await mount(GroceryScreen(controller: groceries, user: user));
          await tap(t, key('grocery-edit-${grocery.id}'));
          await t.enterText(key('grocery-custom-quantity'), '35');
          await tap(t, key('grocery-save-item'));
          var quantitySaved = false;
          groceries.flush().then((_) => quantitySaved = true);
          await network(t, () => quantitySaved);
          expect(groceries.items.single.amount!.value, 35);

          await tap(t, key('grocery-check-${grocery.id}'));
          var flushed = false;
          groceries.flush().then((_) => flushed = true);
          await network(t, () => flushed);
          expect(groceries.items.single.purchased, isTrue);
          await mount(
            SavedGroceryListsScreen(controller: groceries, onLoaded: () {}),
          );
          await tap(t, key('save-current-grocery-list'));
          await t.enterText(key('saved-list-name'), 'Synthetic saved list');
          await tap(t, key('saved-list-save-name'));
          await network(
            t,
            () => groceries.savedLists.isNotEmpty && groceries.error == null,
          );

          final firstList = groceries.savedLists.single;
          final firstSnapshot = firstList.toJson();
          await tap(t, key('saved-list-manage-${firstList.id}'));
          await tap(t, find.text('Save Current List'));
          await t.enterText(key('saved-list-name'), 'Synthetic second list');
          await tap(t, key('saved-list-save-name'));
          await network(
            t,
            () => groceries.savedLists.length == 2 && groceries.error == null,
          );
          expect(
            groceries.savedLists
                .singleWhere((l) => l.id == firstList.id)
                .toJson(),
            firstSnapshot,
          );

          await mount(
            SingleChildScrollView(
              child: NutritionGoalsScreen(
                user: user,
                preference: goals,
                embedded: true,
              ),
            ),
          );
          // Screen entry refreshes the server revision before enabling edits.
          // pumpAndSettle alone does not complete real HTTP in the test clock.
          await network(
            t,
            () => goals.ready && !goals.refreshing && !goals.busy,
          );
          await t.enterText(key('nutrition-goal-calories'), '2300');
          await tap(t, key('save-nutrition-goals'));
          await network(t, () => goals.values.calories == 2300 && !goals.busy);
          final start = WorkoutStartPreference(
            accountId: account,
            storage: MemoryScheduleStorage(),
          );
          await mount(
            SingleChildScrollView(
              child: WorkoutPreferencesScreen(
                preference: start,
                recommendations: preferences,
                embedded: true,
              ),
            ),
          );
          await tap(t, key('show-workout-recommendations'));
          await network(
            t,
            () => !preferences.showWorkouts && !preferences.busy,
          );

          // No originating app storage or controller is reused for retrieval.
          final fresh = (await t.runAsync(() => persistenceClient(url)))!;
          final freshApi = DigiGymApi(client: fresh);
          var loggedIn = false;
          await mount(
            LoginScreen(api: freshApi, onLogin: (_) => loggedIn = true),
          );
          await t.enterText(key('login-email'), email);
          await t.enterText(
            key('login-password'),
            'IncorrectSyntheticPassword!',
          );
          await tap(t, find.widgetWithText(ElevatedButton, 'Login'));
          await network(
            t,
            () => find
                .text('Incorrect email or password. Please try again.')
                .evaluate()
                .isNotEmpty,
          );
          t
              .state<ScaffoldMessengerState>(
                find.byType(ScaffoldMessenger).last,
              )
              .removeCurrentSnackBar();
          await t.enterText(key('login-password'), password);
          await tap(t, find.widgetWithText(ElevatedButton, 'Login'));
          await network(t, () => loggedIn);
          expect(freshApi.authenticatedAccountId, account);
          final cleanStorage = AccountDocumentStorage(
            accountId: account,
            remote: freshApi,
            cache: MemoryScheduleStorage(),
          );
          final freshNutrition = NutritionController(
            source: ServerpodDigiGymDataSource(api: freshApi),
            accountId: account,
            mealPlanPreferenceStorage: cleanStorage,
          );
          final freshWorkouts = LocalWorkoutPlans(
            accountId: account,
            storage: cleanStorage,
          );
          final freshGroceries = GroceryListController(
            accountKey: account,
            storage: cleanStorage,
          );
          await t.runAsync(() async {
            await freshNutrition.initialize();
            await freshNutrition.mealRecipes.initialize();
            await freshNutrition.mealPlanPreference.initialize();
            await freshWorkouts.initialize();
            await freshGroceries.initialize();
          });
          expect(freshNutrition.mealPlanPreference.planId, plan.id);
          expect(
            freshNutrition.mealRecipes.find(recipe.id)!.toJson(),
            recipe.toJson(),
          );
          expect(freshWorkouts.activePlanId, workout.id);
          expect(freshWorkouts.plans.single.toJson(), workout.toJson());
          expect(
            freshWorkouts.plans.single.days.first.workoutTitle,
            'Synthetic training day',
          );
          expect(freshGroceries.items.single.purchased, isTrue);
          expect(freshGroceries.items.single.amount!.value, 35);
          expect(
            freshGroceries.items.single.amount!.unit,
            GroceryUnit.milliliter,
          );
          expect(freshGroceries.savedLists.map((l) => l.name).toSet(), {
            'Synthetic saved list',
            'Synthetic second list',
          });
          final docs = await t.runAsync(
            () async => [
              for (final scope in [
                'nutrition-goals',
                'recommendation-visibility',
              ])
                (await freshApi.readAccountDocument(account, scope))!.payload,
            ],
          );
          expect(jsonDecode(docs!.first)['calories'], 2300);
          expect(jsonDecode(docs.last)['workouts'], isFalse);
          expect(jsonDecode(docs.last)['meals'], isTrue);
          expect((await t.runAsync(freshApi.foodHistory))!.single.calories, 78);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
          nutrition.dispose();
          groceries.dispose();
          plans.dispose();
          goals.dispose();
          preferences.dispose();
          freshNutrition.dispose();
          freshWorkouts.dispose();
          freshGroceries.dispose();
          storage.close();
          cleanStorage.close();
          client.close();
          fresh.close();
        }, _LocalHttp());
      },
    );
  }
}
