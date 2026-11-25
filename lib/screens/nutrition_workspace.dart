import '../services/grocery_list_controller.dart';
import '../widgets/grocery_plan_actions.dart';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../models/user_profile.dart';
import '../services/nutrition_controller.dart';
import '../theme/nutrition_macro_colors.dart';
import '../theme/meals_theme.dart';
import '../theme/home_activity_colors.dart';
import '../widgets/duo_layout.dart';
import '../widgets/daily_calorie_progress_card.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/meal_recommendation_card.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../widgets/workout_app_bar.dart';
import 'food_entry_editor.dart';
import 'meal_details_screen.dart';
import 'meal_plan_editor.dart';

class NutritionWorkspace extends StatefulWidget {
  final UserProfile user;
  final NutritionController controller;
  final List<Meal> recommendations;
  final GroceryListController? groceries;
  const NutritionWorkspace({
    super.key,
    required this.user,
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
  NutritionController get data => widget.controller;
  bool get _refinedPresentation =>
      !widget.user.isDemo &&
      (Theme.of(context).platform == TargetPlatform.android ||
          Theme.of(context).platform == TargetPlatform.iOS);
  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this, initialIndex: data.section);
    _tabs.addListener(() => data.section = _tabs.index);
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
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
    final chosen = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Add to meal plan',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final plan in data.plans)
              ListTile(
                title: Text(plan.name),
                onTap: () => Navigator.pop(context, plan.id),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Create new plan'),
              onTap: () => Navigator.pop(context, -1),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    final id = chosen == -1 ? (await _createPlan())?.id : chosen;
    if (id != null && mounted) await _editor(template: template, planId: id);
  }

  void _details(Meal meal, {bool expanded = false}) {
    if (expanded) {
      setState(() => _selectedMealId = meal.id);
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MealDetailsScreen(
          meal: meal,
          onLog: () => _editor(template: FoodTemplate.meal(meal)),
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
    if (_plansEmbedded) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MealsTheme(
          child: MealPlanEditor(
            controller: data,
            plan: plan,
            user: widget.user,
            recommendations: widget.recommendations,
          ),
        ),
      ),
    );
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

  Widget _diary() {
    final theme = Theme.of(context);
    final macroColors = NutritionMacroColors.of(context);
    final date = data.date;
    final rows = data.entries;
    final summary = <Widget>[
      Row(
        children: [
          IconButton(
            tooltip: 'Previous day',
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
              onPressed: data.busy
                  ? null
                  : () async {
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
        consumed: data.totals?.calories,
      ),
      const SizedBox(height: 14),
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
      OutlinedButton.icon(
        key: const ValueKey('add-food'),
        onPressed: data.busy ? null : () => _add(),
        icon: const Icon(Icons.add),
        label: const Text('Add Food'),
      ),
      if (!data.loading && data.error == null && rows.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 18),
          child: Text(
            'Nothing logged yet. Add what you actually ate to track this day.',
          ),
        ),
    ];
    final entries = <Widget>[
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
              '${rows.where((row) => (row.mealCategory ?? 'Unassigned') == category).fold(0, (n, row) => n + row.calories)} Cal',
              style: theme.textTheme.labelLarge,
            ),
          ],
        ),
        const SizedBox(height: 9),
        for (final entry in rows.where(
          (row) => (row.mealCategory ?? 'Unassigned') == category,
        ))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DashboardGlassCard(
              key: ValueKey('diary-entry-${entry.id}'),
              padding: const EdgeInsets.all(14),
              child: InkWell(
                onTap: data.busy ? null : () => _editor(entry: entry),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: _refinedPresentation
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          if (_refinedPresentation)
                            Text.rich(
                              TextSpan(
                                children: [
                                  if (entry.portion == null)
                                    const TextSpan(text: 'Legacy serving')
                                  else ...[
                                    TextSpan(
                                      text: NutritionMath.format(
                                        entry.portion!.quantity,
                                      ),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    TextSpan(text: ' ${entry.portion!.unit}'),
                                  ],
                                  TextSpan(
                                    text:
                                        ' · ${TimeOfDay.fromDateTime(entry.consumedAt.toLocal()).format(context)}',
                                  ),
                                ],
                              ),
                              key: ValueKey('diary-entry-serving-${entry.id}'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            )
                          else
                            Text(
                              '${entry.portion == null ? 'Legacy serving' : '${NutritionMath.format(entry.portion!.quantity)} ${entry.portion!.unit}'} · '
                              '${TimeOfDay.fromDateTime(entry.consumedAt.toLocal()).format(context)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          const SizedBox(height: 6),
                          Text(
                            '${entry.calories} Cal',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: _refinedPresentation
                                  ? HomeActivityColors.calories(
                                      theme.brightness,
                                    )
                                  : DailyCalorieProgressCard.orange,
                              fontWeight: _refinedPresentation
                                  ? FontWeight.w600
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            key: ValueKey('diary-entry-macros-${entry.id}'),
                            spacing: 7,
                            runSpacing: 8,
                            children: [
                              for (final (label, value, color) in [
                                ('P', entry.proteinGrams, macroColors.protein),
                                (
                                  'C',
                                  entry.carbohydrateGrams,
                                  macroColors.carbs,
                                ),
                                ('F', entry.fatGrams, macroColors.fat),
                              ])
                                MealMacroChip(
                                  label: label,
                                  value:
                                      '${value == null ? '?' : NutritionMath.format(value)} g',
                                  labelColor: color,
                                  labelWeight: NutritionMacroColors.labelWeight,
                                  valueWeight: _refinedPresentation
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      enabled: !data.busy,
                      onSelected: (action) => action == 'edit'
                          ? _editor(entry: entry)
                          : _delete(entry),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (!rows.any((row) => (row.mealCategory ?? 'Unassigned') == category))
          Text('No food logged.', style: theme.textTheme.bodySmall),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = DuoLayout.columns(
          context,
          constraints.maxWidth - 40,
          firstMin: 300,
          secondMin: 320,
          firstFraction: .48,
        );
        if (columns == null) {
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
              children: [...summary, ...entries],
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
      final listing = ListView(
        primary: false,
        key: PageStorageKey('nutrition-discover-${data.accountId}'),
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          TextField(
            controller: _search,
            key: const ValueKey('discover-food-search'),
            decoration: const InputDecoration(
              labelText: 'Search meals and recent foods',
              prefixIcon: Icon(Icons.search),
            ),
            maxLength: 100,
            onChanged: (value) {
              setState(() => _query = value);
              data.searchCatalog(value);
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'Recipe nutrition is approximate. Recent foods keep their saved serving and nutrition.',
          ),
          if (data.libraryError != null) ...[
            Text(data.libraryError!),
            TextButton(
              onPressed: data.loadLibrary,
              child: const Text('Retry saved foods'),
            ),
          ],
          const SizedBox(height: 18),
          if (data.searchingCatalog) const LinearProgressIndicator(),
          if (_query.trim().isNotEmpty && data.catalogMessage != null) ...[
            Text(data.catalogMessage!),
            const SizedBox(height: 12),
          ],
          if (_query.trim().isEmpty) ...[
            Text(
              'Recommended for you',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < widget.recommendations.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: MealRecommendationCard(
                  key: ValueKey('meal-${widget.recommendations[i].id}'),
                  meal: widget.recommendations[i],
                  iconIndex: i,
                  refinedPresentation: _refinedPresentation,
                  selected: wide
                      ? _selectedMealId == widget.recommendations[i].id
                      : null,
                  onTap: () =>
                      _details(widget.recommendations[i], expanded: wide),
                ),
              ),
            if (widget.recommendations.isEmpty)
              const Text(
                'No recommendations match your current profile. You can still search recent foods or enter food manually.',
              ),
            const SizedBox(height: 10),
            Text(
              'Recent & custom foods',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final food in data.foods(const [], '')) _searchResult(food),
          ] else ...[
            if (data.foods(widget.recommendations, _query).isEmpty)
              const Text(
                'No matches. Enter this food manually using its label.',
              ),
            for (final food in data.foods(widget.recommendations, _query))
              _searchResult(food),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () =>
                _editor(template: FoodTemplate('', manualFoodPortion())),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Enter Food Manually'),
          ),
        ],
      );
      if (!wide) return listing;
      final selected = widget.recommendations
          .where((meal) => meal.id == _selectedMealId)
          .firstOrNull;
      return Padding(
        key: const ValueKey('duo-nutrition-discover'),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: DuoColumns(
          firstMin: 300,
          secondMin: 320,
          fillHeight: true,
          first: listing,
          second: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: selected == null
                ? Align(
                    alignment: Alignment.topCenter,
                    child: DashboardGlassCard(
                      child: const Text(
                        'Select a meal to view its recipe and nutrition.',
                      ),
                    ),
                  )
                : DashboardGlassCard(
                    child: MealDetailsContent(
                      key: ValueKey(selected.id),
                      meal: selected,
                      embedded: true,
                      padding: EdgeInsets.zero,
                      onLog: () =>
                          _editor(template: FoodTemplate.meal(selected)),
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
        ),
      );
    },
  );

  Widget _searchResult(FoodTemplate food) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: DashboardGlassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(food.name, style: Theme.of(context).textTheme.titleSmall),
          Text(
            '${portionTotals(food.portion).calories} Cal · ${NutritionMath.format(food.portion.quantity)} ${food.portion.unit}',
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: data.busy ? null : () => _editor(template: food),
                child: const Text('Log Food'),
              ),
              TextButton(
                onPressed: data.busy ? null : () => _planFood(food),
                child: const Text('Add to Plan'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _plans() {
    final wide = DuoLayout.poseOf(context) == DuoPose.expandedLandscape;
    final selected =
        data.plans.where((p) => p.id == _selectedPlanId).firstOrNull ??
        data.plans.where((p) => p.id == data.activeMealPlanId).firstOrNull ??
        data.plans.firstOrNull;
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
      const Text(
        'Build a seven-day plan. Planning never counts food as consumed.',
      ),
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
      for (final plan in data.plans)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: DashboardGlassCard(
            padding: const EdgeInsets.all(12),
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
                data.activeMealPlanId == plan.id
                    ? 'Active Plan · on this device'
                    : '7-day meal plan',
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
