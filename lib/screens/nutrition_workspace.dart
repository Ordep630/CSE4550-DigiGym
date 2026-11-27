import '../services/grocery_list_controller.dart';
import '../widgets/grocery_plan_actions.dart';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../models/meal_recipe.dart';
import '../models/user_profile.dart';
import '../services/nutrition_controller.dart';
import '../services/nutrition_goal_preferences.dart';
import '../widgets/diary_macro_goal_cards.dart';
import '../theme/meals_theme.dart';
import '../widgets/duo_layout.dart';
import '../widgets/daily_calorie_progress_card.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/meal_recommendation_card.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../widgets/meal_information_card.dart';
import '../widgets/workout_app_bar.dart';
import 'food_entry_editor.dart';
import 'food_history_screen.dart';
import 'quick_food_log_dialog.dart';
import 'meal_details_screen.dart';
import 'meal_plan_editor.dart';
import 'meal_actions.dart';
import 'meal_schedule_dialog.dart';
import '../widgets/digigym_plan_wordmark.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/workout_glass_card.dart';

enum _MealsDetail { diary, recipe, plan }

class NutritionWorkspace extends StatefulWidget {
  final UserProfile user;
  final int? calorieTarget;
  final NutritionGoalValues? nutritionGoals;
  final NutritionController controller;
  final List<Meal> recommendations;
  final GroceryListController? groceries;
  const NutritionWorkspace({
    super.key,
    required this.user,
    this.calorieTarget,
    this.nutritionGoals,
    required this.controller,
    required this.recommendations,
    this.groceries,
  });
  @override
  State<NutritionWorkspace> createState() => _NutritionWorkspaceState();
}

class _NutritionWorkspaceState extends State<NutritionWorkspace>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String _query = '';
  final _search = TextEditingController();
  String? _selectedMealId;
  int? _selectedPlanId;
  bool _plansEmbedded = false;
  bool _postureSyncScheduled = false;
  int _planInteractions = 0;
  final _foldedDetails = <_MealsDetail, Route<void>>{};
  Route<void>? _foodHistory;
  bool get _foldedDuo =>
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.isOuterDisplay(context);
  NutritionController get data => widget.controller;
  bool get _refinedPresentation =>
      !widget.user.isDemo &&
      (Theme.of(context).platform == TargetPlatform.android ||
          Theme.of(context).platform == TargetPlatform.iOS);
  @override
  void initState() {
    super.initState();
    data.configureMeals(widget.recommendations);
    _tabs = TabController(length: 3, vsync: this, initialIndex: data.section);
    _tabs.addListener(() => data.section = _tabs.index);
  }

  @override
  void didUpdateWidget(NutritionWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != data) _closeFoodHistory();
    if (oldWidget.recommendations != widget.recommendations) {
      data.configureMeals(widget.recommendations);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFoldedDetails();
  }

  bool _inlineDetail(_MealsDetail kind) {
    if (Theme.of(context).platform != TargetPlatform.iOS ||
        DuoLayout.poseOf(context) != DuoPose.expandedLandscape) {
      return false;
    }
    // A covered route's LayoutBuilders may still have folded constraints. Use
    // the matching native display frame, as the visible workspace will do.
    final regions = DuoLayout.regionsOf(context);
    final media = MediaQuery.of(context);
    final width = regions == null
        ? media.size.width - media.padding.horizontal - 40
        : regions.size.width - regions.safeArea.horizontal - 40;
    return kind == _MealsDetail.plan
        ? DuoLayout.fitsColumns(context, width, firstMin: 280, secondMin: 320)
        : DuoLayout.columns(context, width, firstMin: 300, secondMin: 320) !=
              null;
  }

  void _syncFoldedDetails() {
    if (_postureSyncScheduled) return;
    _postureSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postureSyncScheduled = false;
      if (!mounted ||
          Theme.of(context).platform != TargetPlatform.iOS ||
          DuoLayout.poseOf(context) != DuoPose.expandedLandscape) {
        return;
      }
      for (final kind in _MealsDetail.values) {
        final inline =
            _inlineDetail(kind) &&
            (kind != _MealsDetail.plan || _planInteractions == 0);
        final route = _foldedDetails[kind];
        if (!inline || route == null || !route.isActive) continue;
        _foldedDetails.remove(kind);
        // Like Workout, posture changes resolve presentation without Back.
        route.navigator?.removeRoute(route);
      }
    });
  }

  Future<void> _pushDetail(_MealsDetail kind, MaterialPageRoute<void> route) {
    if (_foldedDuo) {
      if (_foldedDetails[kind]?.isActive == true) return Future.value();
      _foldedDetails[kind] = route;
    }
    return Navigator.of(context).push<void>(route).whenComplete(() {
      if (identical(_foldedDetails[kind], route)) {
        _foldedDetails.remove(kind);
        if (kind == _MealsDetail.plan) _planInteractions = 0;
      }
    });
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void _openFoodHistory() {
    if (!data.current || _foodHistory?.isActive == true) return;
    final controller = data;
    final day = data.date;
    final route = MaterialPageRoute<void>(
      builder: (_) => FoodHistoryScreen(controller: controller, day: day),
    );
    _foodHistory = route;
    Navigator.of(context).push(route).whenComplete(() {
      if (identical(_foodHistory, route)) _foodHistory = null;
    });
  }

  void _closeFoodHistory() {
    final route = _foodHistory;
    _foodHistory = null;
    if (route == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive) route.navigator?.removeRoute(route);
    });
  }

  Future<void> _editor({
    FoodTemplate? template,
    FoodEntry? entry,
    String? category,
    int? planId,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MealsTheme(
          child: FoodEntryEditor(
            controller: data,
            template: template,
            entry: entry,
            category: category,
            planId: planId,
          ),
        ),
      ),
    );
    if (saved == true) {
      _message(planId == null ? 'Food saved.' : 'Meal added to plan.');
    }
  }

  Future<void> _add({String? category}) async {
    final food = await chooseNutritionFood(
      context,
      data,
      widget.recommendations,
    );
    if (food != null && mounted) {
      await _editor(template: food, category: category);
    }
  }

  Future<void> _quickLog() async {
    final result = await showDialog<QuickFoodLogResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => QuickFoodLogDialog(controller: data),
    );
    if (!mounted) return;
    if (result == QuickFoodLogResult.saved) _message('Food saved.');
    if (result == QuickFoodLogResult.detailed) await _add();
  }

  Future<void> _delete(FoodEntry entry) async {
    if (!await confirmNutritionDelete(context, 'Delete food entry?') ||
        !mounted) {
      return;
    }
    try {
      await data.mutate(() async {
        if (!await data.source.deleteFoodEntry(entry.id!)) {
          throw StateError('Food unavailable.');
        }
      }, food: true);
      _message('Food entry deleted.');
    } catch (_) {
      _message('Could not delete. Please retry.');
    }
  }

  Future<MealPlan?> _createPlan() async {
    final name = await promptMealPlanName(context);
    if (name == null || !mounted) return null;
    try {
      return await data.mutate(() => data.source.createPlan(name));
    } catch (_) {
      _message('Could not create the plan. Please retry.');
      return null;
    }
  }

  Future<void> _planFood(FoodTemplate template) async {
    var id =
        data.plans
            .where((p) => p.id == data.activeMealPlanId)
            .firstOrNull
            ?.id ??
        data.plans.firstOrNull?.id;
    id ??= (await _createPlan())?.id;
    if (id != null && mounted) {
      await scheduleMeal(
        context,
        data,
        widget.recommendations,
        planId: id,
        template: template,
      );
    }
  }

  void _details(Meal meal, {bool expanded = false}) {
    final inline = expanded || _inlineDetail(_MealsDetail.recipe);
    if (inline || _foldedDuo) {
      setState(() => _selectedMealId = meal.id);
      if (inline) return;
    }
    _pushDetail(
      _MealsDetail.recipe,
      MaterialPageRoute<void>(
        builder: (_) => MealDetailsScreen(
          meal: meal,
          onLog: () => confirmLogMeal(context, data, FoodTemplate.meal(meal)),
          onAddToPlan: () => _planFood(FoodTemplate.meal(meal)),
          onAddIngredients: widget.groceries == null
              ? null
              : () => addRecipeGroceries(context, widget.groceries!, meal),
        ),
      ),
    );
  }

  Future<void> _openPlan(MealPlan plan) async {
    setState(() => _selectedPlanId = plan.id);
    if (_plansEmbedded || _inlineDetail(_MealsDetail.plan)) return;
    late final MaterialPageRoute<void> route;
    route = MaterialPageRoute<void>(
      builder: (_) => MealsTheme(
        child: MealPlanEditor(
          controller: data,
          plan: plan,
          groceries: widget.groceries,
          user: widget.user,
          recommendations: widget.recommendations,
          onInteractionChanged: (active) {
            if (!mounted ||
                !identical(_foldedDetails[_MealsDetail.plan], route)) {
              return;
            }
            _planInteractions += active ? 1 : -1;
            if (!active) _syncFoldedDetails();
          },
        ),
      ),
    );
    await _pushDetail(_MealsDetail.plan, route);
  }

  Future<void> _planAction(MealPlan plan, String action) async {
    if (action == 'active') {
      await data.useMealPlan(plan.id!);
      return;
    }
    if (action == 'delete') {
      if (!await confirmNutritionDelete(context, 'Delete meal plan?') ||
          !mounted) {
        return;
      }
      try {
        await data.mutate(() => data.source.deletePlan(plan.id!));
      } catch (_) {
        _message('Could not delete the plan. Please retry.');
      }
      return;
    }
    final name = await promptMealPlanName(
      context,
      initial: action == 'copy' ? '${plan.name} copy' : plan.name,
    );
    if (name == null || !mounted) return;
    try {
      await data.mutate(
        () => action == 'copy'
            ? data.source.duplicatePlan(plan.id!, name)
            : data.source.renamePlan(plan.id!, name),
      );
    } catch (_) {
      _message('Could not save the plan. Please retry.');
    }
  }

  void _viewDailyPlan() {
    _pushDetail(
      _MealsDetail.diary,
      MaterialPageRoute<void>(
        builder: (_) => DuoSafeRoute(
          child: MealsTheme(
            child: DigiGymAtmosphericBackground(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: workoutAppBar(
                  context,
                  title: 'Daily Meal Plan',
                  showBack: true,
                ),
                body: SafeArea(
                  top: false,
                  child: AnimatedBuilder(
                    animation: data,
                    builder: (context, _) => RefreshIndicator(
                      onRefresh: () => data.loadDay(data.date),
                      child: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          Text(
                            MaterialLocalizations.of(context)
                                .formatMediumDate(data.date),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          ..._mealSections(onPlanScreen: true),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _mealSections({bool onPlanScreen = false}) {
    final theme = Theme.of(context);
    final rows = data.entries;
    final scheduled = data.scheduledMeals;
    final linked = {
      for (final item in scheduled)
        if (data.loggedMeal(item)?.id != null) data.loggedMeal(item)!.id!,
    };
    return <Widget>[
      if (data.activeMealPlanId == null && !data.libraryLoading)
        TextButton(
          onPressed: () {
            if (onPlanScreen) Navigator.of(context).pop();
            _tabs.animateTo(2);
          },
          child: const Text('Choose a meal plan in My Plans'),
        ),
      if (data.libraryError != null) ...[
        Text(data.libraryError!),
        TextButton(
          onPressed: data.loadLibrary,
          child: const Text('Retry schedule'),
        ),
      ],
      for (final category in [
        ...NutritionMath.categories,
        if (rows.any((row) => row.mealCategory == null)) 'Unassigned',
      ]) ...[
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                category,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${rows.where((row) => (row.mealCategory ?? 'Unassigned') == category).fold(0, (n, row) => n + row.calories)} Cal logged',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        for (final item in scheduled.where((i) => i.mealCategory == category))
          _scheduledCard(item),
        for (final entry in rows.where(
          (row) =>
              !linked.contains(row.id) &&
              (row.mealCategory ?? 'Unassigned') == category,
        ))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MealInformationCard(
              key: ValueKey('diary-entry-${entry.id}'),
              name: entry.name,
              serving:
                  '${entry.portion == null ? 'Legacy serving' : '${NutritionMath.format(entry.portion!.quantity)} ${entry.portion!.unit}'} · ${TimeOfDay.fromDateTime(entry.consumedAt.toLocal()).format(context)}',
              servingKey: ValueKey('diary-entry-serving-${entry.id}'),
              macrosKey: ValueKey('diary-entry-macros-${entry.id}'),
              calories: '${entry.calories} Cal',
              protein: MealMacroPills.amount(entry.proteinGrams),
              carbs: MealMacroPills.amount(entry.carbohydrateGrams),
              fat: MealMacroPills.amount(entry.fatGrams),
              onTap: data.busy ? null : () => _editor(entry: entry),
              footer: Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  enabled: !data.busy,
                  onSelected: (action) =>
                      action == 'edit' ? _editor(entry: entry) : _delete(entry),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
            ),
          ),
        if (!rows.any(
              (row) => (row.mealCategory ?? 'Unassigned') == category,
            ) &&
            !scheduled.any((i) => i.mealCategory == category))
          Text('No meals planned.', style: theme.textTheme.bodySmall),
      ],
    ];
  }

  Widget _diary() {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final diaryAccent = MealsTheme.diaryAccent(theme.brightness);
    final planFill = dark ? const Color(0xFF38494F) : const Color(0xFFD2DCE0);
    final planBorder = dark ? const Color(0xFF53686C) : const Color(0xFFA3B2BA);
    final planInk = dark ? const Color(0xFFD0DEE0) : const Color(0xFF395662);
    final quickLog =
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.poseOf(context) != null;
    final folded =
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.isOuterDisplay(context);
    final date = data.date;
    final summary = <Widget>[
      Row(
        children: [
          IconButton(
            tooltip: 'Previous day',
            color: diaryAccent,
            onPressed: data.busy
                ? null
                : () => data.loadDay(
                    DateTime(date.year, date.month, date.day - 1),
                  ),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: TextButton(
              key: const ValueKey('diary-date'),
              style: TextButton.styleFrom(foregroundColor: diaryAccent),
              onPressed: data.busy
                  ? null
                  : () async {
                      if (Theme.of(context).platform == TargetPlatform.iOS &&
                          DuoLayout.poseOf(context) != null) {
                        _openFoodHistory();
                        return;
                      }
                      final day = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2200),
                      );
                      if (day != null) await data.loadDay(day);
                    },
              child: Text(
                nutritionLocalDate(data.clock()) == date
                    ? 'Today · ${MaterialLocalizations.of(context).formatMediumDate(date)}'
                    : MaterialLocalizations.of(context).formatMediumDate(date),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next day',
            color: diaryAccent,
            onPressed: data.busy
                ? null
                : () => data.loadDay(
                    DateTime(date.year, date.month, date.day + 1),
                  ),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      const SizedBox(height: 10),
      DailyCalorieProgressCard(
        user: widget.user,
        calorieTarget: widget.calorieTarget,
        detailIconColor: diaryAccent,
        consumed: data.totals?.calories,
      ),
      const SizedBox(height: 14),
      if (theme.platform == TargetPlatform.iOS &&
          DuoLayout.poseOf(context) != null)
        DiaryMacroGoalCards(totals: data.totals, goals: widget.nutritionGoals)
      else
        DailyMacroSummary(totals: data.totals, colorLabels: true),
      if (data.loading)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: LinearProgressIndicator(),
        ),
      if (data.error != null) ...[
        const SizedBox(height: 12),
        Text(data.error!),
        TextButton(
          onPressed: () => data.loadDay(date),
          child: const Text('Retry'),
        ),
      ],
      const SizedBox(height: 18),
      if (folded) ...[
        FilledButton.icon(
          key: const ValueKey('view-daily-meal-plan'),
          onPressed: _viewDailyPlan,
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            backgroundColor: planFill,
            foregroundColor: planInk,
            iconColor: planInk,
            side: BorderSide(color: planBorder),
          ),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('View Plan'),
        ),
        const SizedBox(height: 10),
      ],
      OutlinedButton.icon(
        key: ValueKey(quickLog ? 'quick-log' : 'add-food'),
        onPressed: data.busy
            ? null
            : quickLog
            ? _quickLog
            : () => _add(),
        style: quickLog
            ? OutlinedButton.styleFrom(
                backgroundColor: theme.brightness == Brightness.dark
                    ? const Color(0xFF3E4A54)
                    : const Color(0xFF303A43),
                foregroundColor: Colors.white,
                iconColor: Colors.white,
                side: BorderSide.none,
              )
            : null,
        icon: Icon(quickLog ? Icons.edit_note_rounded : Icons.add),
        label: Text(quickLog ? 'Quick Log' : 'Add Food'),
      ),
    ];
    final entries = _mealSections();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = DuoLayout.columns(
          context,
          constraints.maxWidth - 40,
          firstMin: 300,
          secondMin: 320,
          firstFraction: .48,
        );
        if (folded || columns == null) {
          return RefreshIndicator(
            onRefresh: () => data.loadDay(date),
            child: ListView(
              primary: false,
              key: PageStorageKey('food-diary-${data.accountId}-$date'),
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [...summary, if (!folded) ...entries],
            ),
          );
        }
        return Padding(
          key: const ValueKey('duo-nutrition-diary'),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DuoColumns(
            firstMin: 300,
            secondMin: 320,
            firstFraction: .48,
            fillHeight: true,
            first: RefreshIndicator(
              onRefresh: () => data.loadDay(date),
              child: ListView(
                primary: false,
                key: PageStorageKey('diary-summary-${data.accountId}'),
                padding: const EdgeInsets.symmetric(vertical: 16),
                children: summary,
              ),
            ),
            second: ListView(
              primary: false,
              key: PageStorageKey('diary-entries-${data.accountId}-$date'),
              padding: EdgeInsets.only(
                bottom: 28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: entries,
            ),
          ),
        );
      },
    );
  }

  Widget _scheduledCard(MealPlanItem item) {
    final logged = data.loggedMeal(item);
    final totals = portionTotals(item.portion);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MealInformationCard(
        key: ValueKey('scheduled-meal-${item.id}'),
        name: item.name,
        serving:
            '${NutritionMath.format(logged?.portion?.quantity ?? item.portion.quantity)} ${item.portion.unit}',
        calories: logged != null
            ? '${logged.calories} Cal'
            : hasKnownMealCalories(item.portion)
            ? '${totals.calories} Cal'
            : 'Nutrition unknown',
        protein: MealMacroPills.amount(
          logged == null ? totals.protein : logged.proteinGrams,
        ),
        carbs: MealMacroPills.amount(
          logged == null ? totals.carbs : logged.carbohydrateGrams,
        ),
        fat: MealMacroPills.amount(
          logged == null ? totals.fat : logged.fatGrams,
        ),
        footer: logged == null
            ? Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: ValueKey('log-scheduled-${item.id}'),
                  icon: const Icon(Icons.add),
                  onPressed: data.busy
                      ? null
                      : () {
                          if (!hasKnownMealCalories(item.portion)) {
                            _editor(
                              template: FoodTemplate(
                                item.name,
                                item.portion.copyWith(
                                  sourceType: 'scheduled',
                                  sourceId: data.scheduledSource(item),
                                ),
                              ),
                              category: item.mealCategory,
                            );
                          } else {
                            confirmLogMeal(
                              context,
                              data,
                              FoodTemplate(item.name, item.portion),
                              scheduled: item,
                              category: item.mealCategory,
                            );
                          }
                        },
                  label: const Text('Log Meal'),
                ),
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: Theme.of(context).colorScheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Logged')),
                    PopupMenuButton<String>(
                      tooltip: 'Logged meal options',
                      onSelected: (action) {
                        if (action == 'edit') {
                          _editor(entry: logged);
                        } else {
                          confirmLogMeal(
                            context,
                            data,
                            FoodTemplate(item.name, item.portion),
                            scheduled: item,
                            category: item.mealCategory,
                            another: true,
                          );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit logged food'),
                        ),
                        PopupMenuItem(
                          value: 'another',
                          child: Text('Log another serving'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _discover() => LayoutBuilder(
    builder: (context, constraints) {
      final wide =
          DuoLayout.columns(
            context,
            constraints.maxWidth - 40,
            firstMin: 300,
            secondMin: 320,
          ) !=
          null;
      final matches = widget.recommendations
          .where(
            (meal) =>
                meal.name.toLowerCase().contains(_query.trim().toLowerCase()),
          )
          .toList();
      final selected =
          matches.where((meal) => meal.id == _selectedMealId).firstOrNull ??
          matches.firstOrNull;
      _selectedMealId = selected?.id;
      final listing = ListView(
        primary: false,
        key: PageStorageKey('nutrition-discover-${data.accountId}'),
        padding: EdgeInsets.fromLTRB(
          wide ? 0 : 20,
          20,
          wide ? 0 : 20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          TextField(
            controller: _search,
            key: const ValueKey('discover-food-search'),
            decoration: const InputDecoration(
              labelText: 'Search meals',
              prefixIcon: Icon(Icons.search),
            ),
            maxLength: 100,
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 12),
          if (matches.isEmpty) const Text('No meals match your search.'),
          for (final (index, meal) in matches.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: MealRecommendationCard(
                key: ValueKey('meal-${meal.id}'),
                meal: meal,
                iconIndex: index,
                refinedPresentation: _refinedPresentation,
                selected: wide ? meal.id == selected?.id : null,
                onTap: () => _details(meal, expanded: wide),
              ),
            ),
        ],
      );
      if (!wide) return listing;
      return Padding(
        key: const ValueKey('duo-nutrition-discover'),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: DuoColumns(
          firstMin: 300,
          secondMin: 320,
          fillHeight: true,
          first: listing,
          second: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 20),
            child: selected == null
                ? const Align(
                    alignment: Alignment.topLeft,
                    child: Text('No matching meals.'),
                  )
                : MealDetailsContent(
                    key: ValueKey(selected.id),
                    meal: selected,
                    embedded: true,
                    padding: EdgeInsets.zero,
                    onLog: () => confirmLogMeal(
                      context,
                      data,
                      FoodTemplate.meal(selected),
                    ),
                    onAddToPlan: () => _planFood(FoodTemplate.meal(selected)),
                    onAddIngredients: widget.groceries == null
                        ? null
                        : () => addRecipeGroceries(
                            context,
                            widget.groceries!,
                            selected,
                          ),
                  ),
          ),
        ),
      );
    },
  );

  Widget _plans() {
    final wide = DuoLayout.poseOf(context) == DuoPose.expandedLandscape;
    final selected =
        data.availablePlans.where((p) => p.id == _selectedPlanId).firstOrNull ??
        data.availablePlans
            .where((p) => p.id == data.activeMealPlanId)
            .firstOrNull ??
        data.availablePlans.firstOrNull;
    // Do not pin the first list item before the persisted preference loads.
    // An explicit user preview remains independent of the active preference.
    if (data.mealPlanPreference.ready) _selectedPlanId = selected?.id;
    final children = <Widget>[
      Text(
        'My Meal Plans',
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      const Text('Create and manage your meal routines.'),
      const SizedBox(height: 18),
      FilledButton.icon(
        key: const ValueKey('create-meal-plan'),
        onPressed: data.busy
            ? null
            : () async {
                final plan = await _createPlan();
                if (plan != null && mounted) await _openPlan(plan);
              },
        icon: const Icon(Icons.add),
        label: const Text('Create Plan'),
      ),
      if (data.mealPlanPreference.error != null) ...[
        Text(data.mealPlanPreference.error!),
        TextButton(
          onPressed: data.mealPlanPreference.ready && selected != null
              ? () => data.useMealPlan(selected.id!)
              : data.mealPlanPreference.retry,
          child: const Text('Retry active plan'),
        ),
      ],
      if (data.libraryLoading) const LinearProgressIndicator(),
      if (data.libraryError != null) ...[
        Text(data.libraryError!),
        TextButton(onPressed: data.loadLibrary, child: const Text('Retry')),
      ],
      if (!data.libraryLoading &&
          data.libraryError == null &&
          data.plans.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 20),
          child: Text('No saved plans yet. Create your first meal plan.'),
        ),
      const SizedBox(height: 12),
      WorkoutGlassCard(
        key: const ValueKey('recommended-meal-plan'),
        selectionOutline: wide && selected?.id == 0,
        child: InkWell(
          onTap: () => _openPlan(data.builtInPlan),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DigiGymPlanWordmark(),
              const Text('Recommended'),
              const SizedBox(height: 8),
              if (data.activeMealPlanId == 0)
                Text(
                  'Active Plan',
                  style: TextStyle(
                    color: DigiGymSurfaces.of(context).accent,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                OutlinedButton(
                  onPressed: data.mealPlanPreference.ready
                      ? () => data.useMealPlan(0)
                      : null,
                  child: const Text('Use DigiGym Plan'),
                ),
            ],
          ),
        ),
      ),
      for (final plan in data.plans)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: WorkoutGlassCard(
            selectionOutline: wide && selected?.id == plan.id,
            padding: const EdgeInsets.all(8),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.calendar_month_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              key: ValueKey('meal-plan-select-${plan.id}'),
              selected: wide && selected?.id == plan.id,
              title: Text(
                plan.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                data.activeMealPlanId == plan.id ? 'Active Plan' : '7-day plan',
              ),
              onTap: () => _openPlan(plan),
              trailing: PopupMenuButton<String>(
                enabled: !data.busy,
                onSelected: (value) => _planAction(plan, value),
                itemBuilder: (_) => [
                  if (data.activeMealPlanId != plan.id)
                    const PopupMenuItem(
                      value: 'active',
                      child: Text('Set as Active Plan'),
                    ),
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'copy', child: Text('Duplicate')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          ),
        ),
    ];
    Widget list(bool columns) => ListView(
      primary: false,
      key: PageStorageKey('nutrition-plans-${data.accountId}'),
      padding: EdgeInsets.fromLTRB(
        columns ? 0 : 20,
        20,
        columns ? 0 : 20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: children,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        _plansEmbedded =
            wide &&
            DuoLayout.fitsColumns(
              context,
              constraints.maxWidth - 40,
              firstMin: 280,
              secondMin: 320,
            );
        if (!_plansEmbedded) return list(false);
        return Padding(
          key: const ValueKey('duo-meal-plans'),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DuoColumns(
            firstMin: 280,
            secondMin: 320,
            firstFraction: .4,
            fillHeight: true,
            first: list(true),
            second: selected == null
                ? const Center(
                    child: Text(
                      'Select a saved plan to view its weekly meals.',
                    ),
                  )
                : MealPlanEditor(
                    key: ValueKey('embedded-meal-plan-${selected.id}'),
                    embedded: true,
                    controller: data,
                    plan: selected,
                    groceries: widget.groceries,
                    user: widget.user,
                    recommendations: widget.recommendations,
                  ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: workoutAppBar(
      context,
      title: 'Meals',
      large: true,
      centerTitle: false,
    ),
    body: SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          DuoLayout.safePanel(
            context,
            TabBar(
              controller: _tabs,
              labelColor: MealsTheme.diaryAccent(Theme.of(context).brightness),
              indicatorColor: MealsTheme.diaryAccent(
                Theme.of(context).brightness,
              ),
              labelPadding: Theme.of(context).platform == TargetPlatform.iOS
                  ? const EdgeInsets.symmetric(horizontal: 6)
                  : null,
              isScrollable: MediaQuery.textScalerOf(context).scale(14) > 21,
              tabAlignment: MediaQuery.textScalerOf(context).scale(14) > 21
                  ? TabAlignment.start
                  : TabAlignment.fill,
              tabs: [
                for (final label in [
                  'Food Diary',
                  Theme.of(context).platform == TargetPlatform.iOS
                      ? 'Recommended'
                      : 'Discover',
                  'My Plans',
                ])
                  Tab(
                    height: MediaQuery.textScalerOf(context).scale(16) + 28,
                    text: label,
                  ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: data,
              builder: (_, _) => TabBarView(
                controller: _tabs,
                children: [
                  _KeepNutritionPage(child: _diary()),
                  _KeepNutritionPage(child: _discover()),
                  _KeepNutritionPage(
                    child: DuoLayout.safePanel(context, _plans()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
  @override
  void dispose() {
    _closeFoodHistory();
    _search.dispose();
    _tabs.dispose();
    super.dispose();
  }
}

class _KeepNutritionPage extends StatefulWidget {
  final Widget child;
  const _KeepNutritionPage({required this.child});
  @override
  State<_KeepNutritionPage> createState() => _KeepNutritionPageState();
}

class _KeepNutritionPageState extends State<_KeepNutritionPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
