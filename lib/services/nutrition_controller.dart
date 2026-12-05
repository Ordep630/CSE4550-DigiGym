import 'dart:convert';

import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;

import 'local_meal_plan_preference.dart';

import 'dart:async';
import 'dart:math';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/foundation.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../models/meal_recipe.dart';
import '../models/grocery_amount.dart';
import '../data/meal_data.dart';
import 'local_meal_recipes.dart';
import 'nutrition_workspace_data_source.dart';

DateTime nutritionLocalDate(DateTime at) {
  final local = at.toLocal();
  return DateTime(local.year, local.month, local.day);
}

String nutritionRequestId() => List.generate(
  24,
  (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();

/// One account-scoped cache is shared by Meals and Home. Persisted records,
/// never provisional form values, are the authoritative nutrition totals.
class NutritionController extends ChangeNotifier {
  final NutritionWorkspaceDataSource source;
  final String accountId;
  final KeyValueStorage? mealPlanPreferenceStorage;
  LocalMealRecipes? _mealRecipes;
  LocalMealRecipes get mealRecipes => _mealRecipes ??= LocalMealRecipes(
    accountId: accountId,
    storage: mealPlanPreferenceStorage,
  );
  Map<String, Meal>? _sourceRecipes;
  void registerSourceRecipes(Iterable<Meal> meals) {
    (_sourceRecipes ??= {}).addEntries(
      meals
          .where((meal) => meal.sourceIngredients != null)
          .map((meal) => MapEntry(meal.id, meal)),
    );
  }

  bool hasSourceRecipe(FoodPortion portion) =>
      portion.sourceType == 'recipe' &&
      (_sourceRecipes ?? const <String, Meal>{})[portion.sourceId] != null;

  List<RecipeIngredient> recipeIngredients(FoodPortion portion) {
    if (portion.sourceType == 'custom-recipe') {
      return mealRecipes.find(portion.sourceId)?.ingredients ?? const [];
    }
    final meal =
        mealCatalog
            .where(
              (m) => portion.sourceType == 'recipe' && m.id == portion.sourceId,
            )
            .firstOrNull ??
        (portion.sourceType == 'recipe'
            ? (_sourceRecipes ?? const <String, Meal>{})[portion.sourceId]
            : null);
    return meal == null
        ? const []
        : meal.sourceIngredients ??
              [
                for (final i in meal.ingredients)
                  RecipeIngredient(
                    name: i.ingredient.name,
                    category: i.ingredient.category,
                    amount: GroceryAmount.ingredient(i.quantity),
                    ingredientId: i.ingredient.id,
                  ),
              ];
  }

  LocalMealPlanPreference? _mealPlanPreference;
  LocalMealPlanPreference get mealPlanPreference {
    if (_mealPlanPreference == null) {
      final preference = LocalMealPlanPreference(
        accountId: accountId,
        storage: mealPlanPreferenceStorage,
      );
      _mealPlanPreference = preference;
      preference.addListener(_mealPlanPreferenceChanged);
      unawaited(preference.initialize());
    }
    return _mealPlanPreference!;
  }

  void _mealPlanPreferenceChanged() {
    if (current) notifyListeners();
  }

  List<Meal> _recommendations = const [];
  bool _recipeLoadRequested = false;
  void configureMeals(List<Meal> meals) {
    _recommendations = List.unmodifiable(meals);
    if (_recommendations.isNotEmpty) _items[0] = _builtInItems();
    if (!_recipeLoadRequested) {
      _recipeLoadRequested = true;
      unawaited(
        mealRecipes.initialize().then((_) {
          if (current) notifyListeners();
        }),
      );
    }
    // Configuration is also used when a kept-alive Meals pane receives a new
    // profile. Never notify synchronously during its widget build.
    unawaited(_ensureActivePlan());
  }

  List<RecipeIngredient> ingredientsForItem(MealPlanItem item) {
    if (item.recipeSnapshot != null) {
      try {
        final doc = jsonDecode(item.recipeSnapshot!) as Map;
        if (doc['version'] != 1) return const [];
        return [
          for (final row in doc['ingredients'] as List)
            RecipeIngredient.fromJson(Map<String, dynamic>.from(row as Map)),
        ];
      } catch (_) {
        return const [];
      }
    }
    return recipeIngredients(item.portion);
  }

  Future<MealPlanItem> savePlannedMeal({
    int? id,
    required int planId,
    required int day,
    required String category,
    required String name,
    required FoodPortion portion,
    String? requestId,
  }) {
    final repository = source;
    final existing = id == null
        ? null
        : itemsFor(planId).where((item) => item.id == id).firstOrNull;
    final sameSource =
        existing != null &&
        existing.portion.sourceType == portion.sourceType &&
        existing.portion.sourceId == portion.sourceId;
    final rows = recipeIngredients(portion);
    final snapshot = sameSource && existing.recipeSnapshot != null
        ? existing.recipeSnapshot
        : rows.isNotEmpty || id == null
        ? jsonEncode({
            'version': 1,
            'ingredients': rows.map((i) => i.toJson()).toList(),
          })
        : null;
    if (repository is MealPlanSnapshotDataSource && snapshot != null) {
      return (repository as MealPlanSnapshotDataSource).savePlanItemSnapshot(
        id: id,
        planId: planId,
        day: day,
        category: category,
        name: name,
        portion: portion,
        recipeSnapshot: snapshot,
        requestId: requestId,
      );
    }
    return source.savePlanItem(
      id: id,
      planId: planId,
      day: day,
      category: category,
      name: name,
      portion: portion,
    );
  }

  Map<String, String>? _planRequests;
  Future<MealPlan> createMealPlan(String name, {int? copyPlanId}) async {
    final repository = source;
    if (repository is! MealPlanSnapshotDataSource) {
      return copyPlanId == null
          ? source.createPlan(name)
          : source.duplicatePlan(copyPlanId, name);
    }
    final key = '${copyPlanId ?? 'new'}:$name';
    final requests = _planRequests ??= {};
    final request = requests.putIfAbsent(key, nutritionRequestId);
    final capability = repository as MealPlanSnapshotDataSource;
    final result = copyPlanId == null
        ? await capability.createPlanOnce(name, request)
        : await capability.duplicatePlanOnce(copyPlanId, name, request);
    if (!current) throw StateError('The active account changed.');
    requests.remove(key);
    return result;
  }

  MealPlan get builtInPlan => MealPlan(
    id: 0,
    authUserId: UuidValue.fromString(
      const Uuid().v5(Namespace.url.value, accountId),
    ),
    name: 'DigiGym Plan',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );
  List<MealPlan> get availablePlans => [
    if (_recommendations.isNotEmpty) builtInPlan,
    ...plans,
  ];
  List<MealPlanItem> _builtInItems() => [
    for (var day = 1; day <= 7; day++)
      for (var slot = 0; slot < 3; slot++)
        MealPlanItem(
          id: -int.parse(
            const Uuid()
                .v5(
                  Namespace.url.value,
                  'meal:$day:$slot:${_recommendations[(day + slot - 1) % _recommendations.length].id}',
                )
                .substring(0, 8),
            radix: 16,
          ),
          planId: 0,
          dayOfWeek: day,
          mealCategory: ['Breakfast', 'Lunch', 'Dinner'][slot],
          name:
              _recommendations[(day + slot - 1) % _recommendations.length].name,
          portion: FoodTemplate.meal(
            _recommendations[(day + slot - 1) % _recommendations.length],
          ).portion,
        ),
  ];

  int? get activeMealPlanId =>
      current &&
          mealPlanPreference.ready &&
          availablePlans.any((p) => p.id == mealPlanPreference.planId)
      ? mealPlanPreference.planId
      : null;
  Future<void> _ensureActivePlan() async {
    // Home and non-UI clients can read consumption without waiting on a
    // platform secure-store channel. Meals configures this capability on open.
    if (_recommendations.isEmpty) return;
    await mealPlanPreference.initialize();
    if (!current ||
        !mealPlanPreference.ready ||
        !_libraryLoaded ||
        libraryLoading ||
        libraryError != null) {
      return;
    }
    if (activeMealPlanId == null && _recommendations.isNotEmpty) {
      await mealPlanPreference.select(0);
    }
    final id = activeMealPlanId;
    if (id != null && !_items.containsKey(id)) {
      try {
        await loadItems(id);
      } catch (_) {
        if (current) {
          libraryError =
              'Could not load the active meal schedule. Retry saved plans.';
          notifyListeners();
        }
      }
    }
  }

  Future<bool> useMealPlan(int id) async {
    if (!current || !availablePlans.any((p) => p.id == id)) return false;
    await loadItems(id);
    return mealPlanPreference.select(id);
  }

  final Map<int, int> _viewedPlanDays = {};
  final Set<int> expandedMealItems = {};
  int viewedPlanDay(int id) => _viewedPlanDays[id] ?? 1;
  void selectPlanDay(int id, int day) {
    _viewedPlanDays[id] = day;
    if (current) notifyListeners();
  }

  List<MealPlanItem> get scheduledMeals => activeMealPlanId == null
      ? const []
      : itemsFor(activeMealPlanId!)
            .where((i) => i.dayOfWeek == date.weekday)
            .toList();
  String scheduledSource(MealPlanItem item) =>
      '${item.planId}:${item.id}:${item.mealCategory}:${item.portion.sourceType ?? ''}:${item.portion.sourceId ?? ''}';
  FoodEntry? loggedMeal(MealPlanItem item) {
    final exact = entries
        .where(
          (e) =>
              (e.portion?.sourceType == 'scheduled' &&
                  e.portion?.sourceId == scheduledSource(item)) ||
              (e.mealCategory == item.mealCategory &&
                  e.portion?.sourceType == 'plan' &&
                  e.portion?.sourceId == '${item.id}'),
        )
        .firstOrNull;
    if (exact != null) return exact;
    // Reliable legacy association: recipe identity, portion and category, with
    // exactly one candidate on each side. Never guess from a display name.
    if (item.portion.sourceType != 'recipe') return null;
    bool same(FoodPortion? p) =>
        p?.sourceType == 'recipe' &&
        p?.sourceId == item.portion.sourceId &&
        p?.quantity == item.portion.quantity &&
        p?.unit == item.portion.unit &&
        p?.referenceCalories == item.portion.referenceCalories;
    final candidates = scheduledMeals.where(
      (i) => i.mealCategory == item.mealCategory && same(i.portion),
    );
    final logs = entries.where(
      (e) => e.mealCategory == item.mealCategory && same(e.portion),
    );
    return candidates.length == 1 && logs.length == 1 ? logs.single : null;
  }

  final Map<String, _ScheduledMealAttempt> _scheduledAttempts = {};

  bool _samePlannedMeal(MealPlanItem a, MealPlanItem b) =>
      a.id == b.id &&
      a.planId == b.planId &&
      a.dayOfWeek == b.dayOfWeek &&
      a.mealCategory == b.mealCategory &&
      a.name == b.name &&
      mapEquals(a.portion.toJson(), b.portion.toJson());
  Future<FoodEntry?> logScheduledMeal(
    MealPlanItem item,
    DateTime selectedDate,
    double servings, {
    bool another = false,
    String? additionalRequestId,
  }) async {
    final day = nutritionLocalDate(selectedDate);
    if (!current || date != day || item.dayOfWeek != day.weekday) {
      throw StateError('The selected diary day changed. Open Log Meal again.');
    }
    if (!hasKnownMealCalories(item.portion)) {
      throw StateError('Enter nutrition before logging this custom meal.');
    }
    if (!another && loggedMeal(item) != null) return loggedMeal(item);
    if (!servings.isFinite || servings <= 0 || servings > 1000000) {
      throw ArgumentError('Enter a valid serving quantity.');
    }
    final identity =
        '$accountId:${day.toIso8601String()}:${scheduledSource(item)}';
    final request = another
        ? (additionalRequestId ?? nutritionRequestId())
        : const Uuid().v5(Namespace.url.value, identity);
    final portion = item.portion.copyWith(
      quantity: servings,
      sourceType: 'scheduled',
      sourceId: scheduledSource(item),
    );
    portionTotals(portion);
    final attempt = _scheduledAttempts.putIfAbsent(request, () {
      final persisted =
          source is MealPlanItemLoggingDataSource &&
          (item.id ?? 0) > 0 &&
          item.planId > 0 &&
          servings == item.portion.quantity &&
          plans.any(
            (p) => p.id == item.planId && p.authUserId.toString() == accountId,
          ) &&
          itemsFor(item.planId).any((saved) => _samePlannedMeal(saved, item));
      return _ScheduledMealAttempt(
        item.copyWith(portion: item.portion.copyWith()),
        portion,
        usePlanItem: persisted ? null : false,
      );
    });
    if (attempt.portion.quantity != servings) {
      throw StateError('Retry the original serving amount before changing it.');
    }
    final at = DateTime(day.year, day.month, day.day, 12);
    return mutate(() async {
      final planned = attempt.item;
      if (attempt.usePlanItem != false) {
        // The endpoint logs the stored portion, not the caller's snapshot.
        // Verify it still matches before using it, including on retries.
        final saved = await source.planItems(planned.planId);
        if (!current) throw StateError('The active account changed.');
        final matches = saved.any((row) => _samePlannedMeal(row, planned));
        if (attempt.usePlanItem == true && !matches) {
          throw StateError('The planned meal changed. Reopen Log Meal.');
        }
        attempt.usePlanItem = matches;
      }
      if (attempt.usePlanItem == true) {
        // Never switch write paths after a failed/ambiguous endpoint result.
        return (source as MealPlanItemLoggingDataSource).logPlanItem(
          planned.id!,
          at,
          request,
        );
      }
      return source.saveFood(
        name: planned.name,
        portion: attempt.portion,
        consumedAt: at,
        category: planned.mealCategory,
        requestId: request,
      );
    }, food: true);
  }

  /// Remove exactly one persisted intake record, never its scheduled meal.
  Future<bool?> removeFoodLog(FoodEntry entry) {
    if (!current ||
        entry.id == null ||
        entry.authUserId.toString() != accountId) {
      throw StateError(
        'This food log is not available for the active account.',
      );
    }
    return mutate(() async {
      if (!await source.deleteFoodEntry(entry.id!)) {
        throw StateError('Food log unavailable.');
      }
      // A confirmed removal ends this request's retry lifetime. A later log
      // can use a different serving amount without reviving the old attempt.
      _scheduledAttempts.remove(entry.requestId);
      return true;
    }, food: true);
  }

  final DateTime Function() clock;
  final Map<DateTime, List<FoodEntry>> _days = {};
  final Set<DateTime> _staleDays = {};
  final Map<int, List<MealPlanItem>> _items = {};
  List<FoodEntry> _recent = const [];
  List<MealPlan> _plans = const [];
  bool _libraryLoaded = false;
  // Keep the selected calendar label independent of its old timezone offset.
  // Reconstruct its local midnight before every query (including after travel).
  late DateTime _dateLabel;
  DateTime get date =>
      DateTime(_dateLabel.year, _dateLabel.month, _dateLabel.day);
  set date(DateTime value) {
    final local = value.toLocal();
    _dateLabel = DateTime.utc(local.year, local.month, local.day);
  }

  bool loading = false;
  bool libraryLoading = false;
  bool busy = false;
  int section = 0;
  String? error;
  String? libraryError;
  String? catalogMessage;
  bool searchingCatalog = false;
  Timer? _searchTimer;
  int _searchEpoch = 0;
  String _catalogQuery = '';
  List<FoodTemplate> _catalog = const [];
  bool _closed = false;
  int _epoch = 0;
  int _libraryEpoch = 0;
  final Map<int, int> _itemEpoch = {};
  Future<void>? _pending;
  Future<bool>? _planRefresh;
  static const _planRefreshError =
      'Could not refresh meal plans. Your last loaded plans and unsaved changes have been kept. Please retry.';

  NutritionController({
    required this.source,
    required this.accountId,
    this.mealPlanPreferenceStorage,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now {
    date = nutritionLocalDate(this.clock());
  }
  bool get current => !_closed && source.ownerId == accountId;
  List<FoodEntry> get recent => current ? _recent : const [];
  List<MealPlan> get plans => current ? _plans : const [];
  List<FoodEntry> get entries =>
      current ? List.unmodifiable(_days[date] ?? const []) : const [];
  DailyNutrition? totalsFor(DateTime day) {
    final date = nutritionLocalDate(day);
    final rows = current && !_staleDays.contains(date) ? _days[date] : null;
    return rows == null ? null : DailyNutrition.entries(rows);
  }

  DailyNutrition? get totals => totalsFor(date);
  DailyNutrition? get todayTotals => totalsFor(clock());
  bool loggedToday(int itemId) =>
      (_days[nutritionLocalDate(clock())] ?? const <FoodEntry>[]).any(
        (entry) =>
            entry.portion?.sourceType == 'plan' &&
            entry.portion?.sourceId == '$itemId',
      );
  List<MealPlanItem> itemsFor(int planId) =>
      current ? List.unmodifiable(_items[planId] ?? const []) : const [];

  Future<void> initialize() async =>
      Future.wait([loadDay(date), loadLibrary()]);

  // Nullable storage keeps already-running controllers safe across hot reload.
  int? _foodHistoryRevision;
  int get foodHistoryRevision => _foodHistoryRevision ?? 0;
  void _invalidateFoodHistory() =>
      _foodHistoryRevision = foodHistoryRevision + 1;

  Future<List<FoodEntry>> foodHistory() async {
    if (!current) throw StateError('Sign in again to view food history.');
    final rows = await source.foodHistory();
    if (!current) throw StateError('The active account changed.');
    return rows.where((row) => row.authUserId.toString() == accountId).toList();
  }

  Future<void> loadDay(DateTime day) async {
    if (!current) return;
    date = nutritionLocalDate(day);
    final requested = date;
    final epoch = ++_epoch;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final rows = await source.findFoodEntries(requested);
      if (!current || epoch != _epoch) return;
      _days[requested] = List.unmodifiable(rows);
      _staleDays.remove(requested);
    } catch (_) {
      if (!current || epoch != _epoch) return;
      error = 'Could not refresh this day. Any displayed entries are from the last successful load. Please retry.';
    } finally {
      if (current && epoch == _epoch) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadLibrary() async {
    if (!current) return;
    final epoch = ++_libraryEpoch;
    libraryLoading = true;
    libraryError = null;
    notifyListeners();
    try {
      final result = await Future.wait([
        source.recentFoods(),
        source.listPlans(),
      ]);
      if (!current || epoch != _libraryEpoch) return;
      _recent = List<FoodEntry>.unmodifiable(result[0] as List<FoodEntry>);
      _plans = List<MealPlan>.unmodifiable(result[1] as List<MealPlan>);
      _libraryLoaded = true;
    } catch (_) {
      if (current && epoch == _libraryEpoch) {
        libraryError =
            'Could not load saved foods and plans. Retry when connected.';
      }
    } finally {
      if (current && epoch == _libraryEpoch) {
        libraryLoading = false;
        notifyListeners();
      }
    }
    if (current && epoch == _libraryEpoch && _recommendations.isNotEmpty) {
      // Optional device preferences must not hold a successfully saved backend
      // plan/food operation open while the platform channel is unavailable.
      if (mealPlanPreference.ready) {
        await _ensureActivePlan();
      } else {
        unawaited(_ensureActivePlan());
      }
    }
  }

  /// Passive, account-scoped refresh. Never recreates missing plans, writes a
  /// default active selection, or replaces the saved recipe document.
  bool get refreshingMealPlans => _planRefresh != null;

  Future<bool> refreshMealPlans({bool Function()? canApply}) {
    if (!current || busy || libraryLoading) return Future.value(false);
    return _planRefresh ??= _refreshMealPlans(canApply)
        .whenComplete(() => _planRefresh = null);
  }

  Future<bool> _refreshMealPlans(bool Function()? canApply) async {
    final epoch = _libraryEpoch;
    bool applicable() =>
        current &&
        !busy &&
        epoch == _libraryEpoch &&
        (canApply?.call() ?? true);
    try {
      final rows = await source.listPlans();
      if (!applicable()) return false;
      if (rows.any((plan) => plan.authUserId.toString() != accountId)) {
        throw StateError('Meal plan account changed.');
      }
      final changed =
          jsonEncode(rows.map((p) => p.toJson()).toList()) !=
          jsonEncode(_plans.map((p) => p.toJson()).toList());
      final hadError = libraryError == _planRefreshError;
      if (changed) {
        final ids = rows.map((p) => p.id).toSet();
        for (final old in _plans) {
          if (old.id != null && !ids.contains(old.id)) {
            _items.remove(old.id);
            _itemEpoch[old.id!] = (_itemEpoch[old.id!] ?? 0) + 1;
          }
        }
        _plans = List.unmodifiable(rows);
      }
      _libraryLoaded = true;
      if (hadError) libraryError = null;
      if (changed || hadError) notifyListeners();
      // Read the existing selection through its revision-protected adapter;
      // conflicts/outboxes remain owned by that adapter, never merged here.
      final selection = _mealPlanPreference;
      if (selection != null && selection.ready && !selection.busy) {
        await selection.retry();
      }
      if (!applicable()) return false;
      final active = selection?.ready == true ? activeMealPlanId : null;
      if (active == 0 && !_items.containsKey(0)) await loadItems(0);
      final ids = _plans.map((plan) => plan.id).toSet();
      final schedules = <int>{
        ..._items.keys.where((id) => id > 0 && ids.contains(id)),
        if (active != null && active > 0 && ids.contains(active)) active,
      };
      for (final planId in schedules) {
        if (!applicable()) return false;
        final itemEpoch = (_itemEpoch[planId] ?? 0) + 1;
        _itemEpoch[planId] = itemEpoch;
        final items = await source.planItems(planId);
        if (!applicable() || _itemEpoch[planId] != itemEpoch) {
          return false;
        }
        if (items.any((item) => item.planId != planId)) {
          throw StateError('Meal schedule does not belong to this plan.');
        }
        // Keep unchanged lists mounted; a remote item edit need not rename its plan.
        if (jsonEncode(items.map((item) => item.toJson()).toList()) !=
            jsonEncode(
              (_items[planId] ?? const <MealPlanItem>[])
                  .map((item) => item.toJson())
                  .toList(),
            )) {
          _items[planId] = List.unmodifiable(items);
          notifyListeners();
        }
      }
      return applicable();
    } catch (_) {
      if (current && epoch == _libraryEpoch && !busy) {
        libraryError = _planRefreshError;
        notifyListeners();
      }
      return false;
    }
  }

  Future<void> loadItems(int planId) async {
    if (!current) throw StateError('Sign in again to view meal plans.');
    if (planId == 0) {
      await Future<void>.value();
      if (!current) return;
      _items[0] = _recommendations.isEmpty ? const [] : _builtInItems();
      notifyListeners();
      return;
    }
    final epoch = (_itemEpoch[planId] ?? 0) + 1;
    _itemEpoch[planId] = epoch;
    final rows = await source.planItems(planId);
    if (!current || _itemEpoch[planId] != epoch) return;
    _items[planId] = List.unmodifiable(rows);
    notifyListeners();
  }

  Future<void> refreshToday() async {
    if (!current) return;
    _invalidateFoodHistory();
    _staleDays.addAll(_days.keys);
    await loadDay(date);
    if (!current) return;
    final today = nutritionLocalDate(clock());
    if (date == today) return;
    final epoch = _epoch;
    try {
      final rows = await source.findFoodEntries(today);
      if (current && epoch == _epoch) {
        _days[today] = List.unmodifiable(rows);
        _staleDays.remove(today);
        notifyListeners();
      }
    } catch (_) {
      /* The diary surfaces its own load failures; never invent Home totals. */
    }
  }

  List<FoodTemplate> foods(List<Meal> recommendations, String query) {
    final indexed = <String, FoodTemplate>{};
    for (final item in [
      ...recommendations.map(FoodTemplate.meal),
      ...mealRecipes.recipes.map((r) => FoodTemplate(r.name, r.portion)),
      ...recent.map(FoodTemplate.entry),
    ]) {
      indexed.putIfAbsent(
        '${item.name.toLowerCase()}|${item.portion.referenceUnit}|'
        '${item.portion.referenceQuantity}|${item.portion.referenceCalories}|${item.portion.sourceType}',
        () => item,
      );
    }
    final text = query.trim().toLowerCase();
    final local = indexed.values
        .where((food) => food.name.toLowerCase().contains(text))
        .toList();
    if (text.isNotEmpty && text == _catalogQuery) {
      final existing = local
          .map((food) => '${food.portion.sourceType}:${food.portion.sourceId}')
          .toSet();
      local.addAll(
        _catalog.where(
          (food) => !existing.contains(
            '${food.portion.sourceType}:${food.portion.sourceId}',
          ),
        ),
      );
    }
    return local;
  }

  void searchCatalog(String query) {
    _searchTimer?.cancel();
    final epoch = ++_searchEpoch;
    _catalogQuery = query.trim().toLowerCase();
    _catalog = [];
    catalogMessage = null;
    searchingCatalog = false;
    if (!current || _catalogQuery.length < 2) {
      if (current) notifyListeners();
      return;
    }
    final text = _catalogQuery;
    _searchTimer = Timer(const Duration(milliseconds: 550), () async {
      if (!current) return;
      searchingCatalog = true;
      notifyListeners();
      try {
        final result = await source.searchCatalog(text);
        if (!current || epoch != _searchEpoch) return;
        _catalog = result.foods
            .map((food) => FoodTemplate(food.name, food.portion))
            .toList();
        catalogMessage = result.message;
      } catch (_) {
        if (current && epoch == _searchEpoch) catalogMessage = 'Online lookup is unavailable. Your saved foods and manual entry still work.';
      } finally {
        if (current && epoch == _searchEpoch) {
          searchingCatalog = false;
          notifyListeners();
        }
      }
    });
    notifyListeners();
  }

  Future<T?> mutate<T>(
    Future<T> Function() operation, {
    bool food = false,
    int? planId,
  }) async {
    if (!current) throw StateError('Sign in again to manage nutrition.');
    if (busy) return null;
    busy = true;
    notifyListeners();
    final completer = Completer<void>();
    _pending = completer.future;
    try {
      final result = await operation();
      if (!current) throw StateError('The active account changed.');
      if (food) _invalidateFoodHistory();
      try {
        if (food) {
          // Keep the last persisted rows visible while refreshing. Emptying the
          // list would collapse its scroll extent and lose the user's position.
          // Known-stale totals are unavailable until the refresh succeeds.
          final today = nutritionLocalDate(clock());
          _days.removeWhere((day, _) => day != date && day != today);
          _staleDays.addAll(_days.keys);
          await loadDay(date);
          if (date != today) {
            final rows = await source.findFoodEntries(today);
            if (current) {
              _days[today] = List.unmodifiable(rows);
              _staleDays.remove(today);
            }
          }
        }
        if (planId != null) await loadItems(planId);
        await loadLibrary();
      } catch (_) {
        if (current) libraryError = 'Saved successfully, but refresh failed. Please retry loading your saved data.';
      }
      return result;
    } finally {
      completer.complete();
      _pending = null;
      if (current) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> waitForIdle() async => _pending;

  @override
  void dispose() {
    _closed = true;
    _mealPlanPreference?.removeListener(_mealPlanPreferenceChanged);
    _mealPlanPreference?.dispose();
    _mealRecipes?.dispose();
    _epoch++;
    _libraryEpoch++;
    _searchTimer?.cancel();
    _searchEpoch++;
    _catalog = [];
    _days.clear();
    _staleDays.clear();
    _items.clear();
    _recent = [];
    _plans = [];
    super.dispose();
  }
}

/// Pins the original snapshot and write path for this request's retries.
class _ScheduledMealAttempt {
  final MealPlanItem item;
  final FoodPortion portion;
  bool? usePlanItem;

  _ScheduledMealAttempt(this.item, this.portion, {required this.usePlanItem});
}
