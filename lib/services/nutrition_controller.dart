import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;

import 'local_meal_plan_preference.dart';

import 'dart:async';
import 'dart:math';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/foundation.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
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

  int? get activeMealPlanId =>
      current && plans.any((p) => p.id == mealPlanPreference.planId)
      ? mealPlanPreference.planId
      : null;
  Future<bool> useMealPlan(int id) async {
    if (!current || !plans.any((p) => p.id == id)) return false;
    return mealPlanPreference.select(id);
  }

  final DateTime Function() clock;
  final Map<DateTime, List<FoodEntry>> _days = {};
  final Set<DateTime> _staleDays = {};
  final Map<int, List<MealPlanItem>> _items = {};
  List<FoodEntry> _recent = const [];
  List<MealPlan> _plans = const [];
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
  }

  Future<void> loadItems(int planId) async {
    if (!current) throw StateError('Sign in again to view meal plans.');
    final epoch = (_itemEpoch[planId] ?? 0) + 1;
    _itemEpoch[planId] = epoch;
    final rows = await source.planItems(planId);
    if (!current || _itemEpoch[planId] != epoch) return;
    _items[planId] = List.unmodifiable(rows);
    notifyListeners();
  }

  Future<void> refreshToday() async {
    if (!current) return;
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
