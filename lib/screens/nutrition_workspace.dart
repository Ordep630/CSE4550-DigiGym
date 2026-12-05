import '../config/platform_features.dart';
import '../services/recommendation_preferences.dart';

import 'dart:async';
import 'dart:math' as math;

import '../services/backend_meal_recommendations.dart';

import '../services/grocery_list_controller.dart';
import '../widgets/grocery_plan_actions.dart';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, listEquals;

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
import '../widgets/digigym_dialog.dart';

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
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabs;
  List<int>? _visibleSections;
  List<int> get _sections => _visibleSections ?? const [0, 1, 2];
  String _query = '';
  final _search = TextEditingController();
  String? _selectedMealId;
  int? _selectedPlanId;
  bool _plansEmbedded = false;
  bool _postureSyncScheduled = false;
  bool? _planRefreshQueued;
  bool? _planRefreshDeferred;
  int _planInteractions = 0;
  final _foldedDetails = <_MealsDetail, Route<void>>{};
  Route<void>? _foodHistory;
  FoodEntryEditor? _diaryEditor;
  Map<int, Future<void>>? _emptyPlanChecks;
  bool get _foldedDuo => DigiGymFeatures.compactPresentation(context);
  NutritionController get data => widget.controller;
  List<Meal>? _backendMeals;
  Object? _backendMealsKey;
  bool? _recommendationSyncQueued;
  bool _backendRecommendationsLoading = false;
  bool _backendRecommendationsFailed = false;
  bool get _manualMealSelection => DigiGymFeatures.currentWorkflows(context);
  bool get _recommendationsPending =>
      _manualMealSelection &&
      (!_backendRecommendationsEnabled ||
          _backendMealsKey != _currentBackendKey ||
          _backendRecommendationsLoading ||
          data.libraryLoading);

  bool _pruneMealSelection() {
    if (!_manualMealSelection ||
        _recommendationsPending ||
        _backendRecommendationsFailed ||
        _selectedMealId == null ||
        _visibleRecommendations.any((meal) => meal.id == _selectedMealId)) {
      return false;
    }
    _selectedMealId = null;
    return true;
  }

  bool get _backendRecommendationsEnabled =>
      DigiGymFeatures.currentWorkflows(context);
  Object get _currentBackendKey => (
    data,
    widget.user.accountId,
    widget.user.fitnessGoal,
    widget.user.dietaryPreference,
    _backendRecommendationsEnabled,
  );
  List<Meal> get _visibleRecommendations =>
      _backendRecommendationsEnabled && _backendMealsKey == _currentBackendKey
      ? [...widget.recommendations, ...?_backendMeals]
      : widget.recommendations;
  void _queueBackendRecommendations() {
    if (_recommendationSyncQueued == true) return;
    _recommendationSyncQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recommendationSyncQueued = false;
      if (mounted) _loadBackendRecommendations();
    });
  }

  Future<void> _loadBackendRecommendations() async {
    final controller = data;
    final user = widget.user;
    final key = (
      controller,
      user.accountId,
      user.fitnessGoal,
      user.dietaryPreference,
      _backendRecommendationsEnabled,
    );
    if (_backendMealsKey == key) {
      if (_pruneMealSelection()) setState(() {});
      return;
    }
    _backendMealsKey = key;
    final eligible =
        _backendRecommendationsEnabled &&
        !user.isDemo &&
        controller.current &&
        user.accountId == controller.accountId &&
        controller.source.ownerId == controller.accountId;
    setState(() {
      _backendMeals = null;
      _backendRecommendationsLoading = eligible;
      _backendRecommendationsFailed = false;
      if (!eligible) _pruneMealSelection();
    });
    if (!eligible) return;
    try {
      final options = await controller.source.getMyMealOptions();
      if (!mounted ||
          _backendMealsKey != key ||
          data != controller ||
          !controller.current ||
          controller.source.ownerId != controller.accountId ||
          widget.user.accountId != key.$2 ||
          widget.user.fitnessGoal != key.$3 ||
          widget.user.dietaryPreference != key.$4) {
        return;
      }
      final extra = additionalBackendMeals(options, widget.user);
      controller.registerSourceRecipes(extra);
      setState(() {
        _backendMeals = extra;
        _backendRecommendationsLoading = false;
        _backendRecommendationsFailed = false;
        _pruneMealSelection();
      });
    } catch (_) {
      // Keep the selection while availability is unknown; local meals remain.
      if (mounted && _backendMealsKey == key && identical(data, controller)) {
        setState(() {
          _backendRecommendationsLoading = false;
          _backendRecommendationsFailed = true;
        });
      }
    }
  }

  bool get _refinedPresentation =>
      !widget.user.isDemo &&
      (Theme.of(context).platform == TargetPlatform.android ||
          Theme.of(context).platform == TargetPlatform.iOS);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    data.addListener(_planRefreshChanged);
    data.configureMeals(widget.recommendations);
    _tabs = TabController(length: 3, vsync: this, initialIndex: data.section);
    _tabs.addListener(_storeSection);
    if (data.section == 2) _queuePlanRefresh();
  }

  void _storeSection() {
    final previous = data.section;
    data.section = _sections[_tabs.index];
    if (data.section == 2 && previous != 2) _queuePlanRefresh();
  }

  void _planRefreshChanged() {
    if (_planRefreshDeferred == true && !data.busy && !data.libraryLoading) {
      _queuePlanRefresh();
    }
  }

  void _planInteractionChanged(bool active) {
    if (!mounted) return;
    _planInteractions = math.max(0, _planInteractions + (active ? 1 : -1));
    if (!active) {
      _syncFoldedDetails();
      _queuePlanRefresh();
    }
  }

  bool _canApplyPlanRefresh() =>
      mounted &&
      _planInteractions == 0 &&
      _diaryEditor == null &&
      ModalRoute.of(context)?.isCurrent != false;

  void _queuePlanRefresh() {
    if (_planRefreshQueued == true) return;
    _planRefreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _planRefreshQueued = false;
      if (!mounted ||
          widget.user.isDemo ||
          !DigiGymFeatures.currentWorkflows(context) ||
          !data.current) {
        return;
      }
      // Modal routes and editor interactions retain their reviewed local data.
      if (data.busy || data.libraryLoading || !_canApplyPlanRefresh()) {
        _planRefreshDeferred = true;
        return;
      }
      if (!data.refreshingMealPlans) _planRefreshDeferred = false;
      unawaited(
        data
            .refreshMealPlans(
              canApply: () {
                if (_canApplyPlanRefresh()) return true;
                _planRefreshDeferred = true;
                return false;
              },
            )
            .then((_) {
              if (mounted &&
                  _planRefreshDeferred == true &&
                  !data.busy &&
                  !data.libraryLoading &&
                  _canApplyPlanRefresh()) {
                _queuePlanRefresh();
              }
            }),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _queuePlanRefresh();
  }

  @override
  void reassemble() {
    super.reassemble();
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addObserver(this);
    data.removeListener(_planRefreshChanged);
    data.addListener(_planRefreshChanged);
    if (data.section == 2) _queuePlanRefresh();
  }

  void _syncVisibleTabs({int? selectedSection}) {
    final visible = [
      0,
      if (RecommendationPreferencesScope.mealsVisible(context)) 1,
      2,
    ];
    final selected = selectedSection ?? _sections[_tabs.index];
    final destination = visible.contains(selected) ? selected : 0;
    if (!listEquals(visible, _sections)) {
      _tabs.dispose();
      _visibleSections = visible;
      data.section = destination;
      _tabs = TabController(
        length: visible.length,
        initialIndex: visible.indexOf(destination),
        vsync: this,
      );
      _tabs.addListener(_storeSection);
      if (!visible.contains(1)) {
        final route = _foldedDetails.remove(_MealsDetail.recipe);
        if (route != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (route.isActive) route.navigator?.removeRoute(route);
          });
        }
      }
    } else if (selectedSection != null) {
      _tabs.index = visible.indexOf(destination);
    }
  }

  @override
  void didUpdateWidget(NutritionWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != data ||
        oldWidget.user.accountId != widget.user.accountId ||
        oldWidget.user.fitnessGoal != widget.user.fitnessGoal ||
        oldWidget.user.dietaryPreference != widget.user.dietaryPreference) {
      _backendMeals = null;
      _backendMealsKey = null;
      _backendRecommendationsLoading = false;
      _backendRecommendationsFailed = false;
    }
    if (oldWidget.controller != data ||
        oldWidget.user.accountId != widget.user.accountId) {
      _diaryEditor = null;
    }
    if (oldWidget.user.accountId != widget.user.accountId) {
      _selectedMealId = null;
    }
    if (oldWidget.controller != data) {
      oldWidget.controller.removeListener(_planRefreshChanged);
      data.addListener(_planRefreshChanged);
      _planRefreshDeferred = false;
      if (data.section == 2) _queuePlanRefresh();
      _syncVisibleTabs(selectedSection: data.section);
      _closeFoodHistory();
      _emptyPlanChecks?.clear();
    }
    if (oldWidget.recommendations != widget.recommendations) {
      data.configureMeals(widget.recommendations);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncVisibleTabs();
    _syncFoldedDetails();
    if (_planRefreshDeferred == true) _queuePlanRefresh();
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
      builder: (_) => MealsTheme.inheritAccent(
        context,
        FoodHistoryScreen(controller: controller, day: day),
      ),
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
    final duoDiary =
        entry != null && planId == null && _backendRecommendationsEnabled;
    if (duoDiary && _inlineDetail(_MealsDetail.diary)) {
      if (_diaryEditor != null) return;
      final controller = data;
      setState(
        () => _diaryEditor = FoodEntryEditor(
          key: GlobalKey(),
          controller: controller,
          entry: entry,
          category: category,
          duoDiary: true,
          embedded: true,
          onFinished: (saved) {
            if (!mounted || !identical(data, controller)) return;
            setState(() => _diaryEditor = null);
            if (saved && controller.current) _message('Food saved.');
          },
        ),
      );
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MealsTheme(
          child: FoodEntryEditor(
            controller: data,
            template: template,
            entry: entry,
            category: category,
            planId: planId,
            duoDiary: duoDiary,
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

  Future<void> _removeLog(FoodEntry entry) async {
    final controller = data;
    if (!controller.current ||
        controller.busy ||
        entry.id == null ||
        entry.authUserId.toString() != controller.accountId) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => DigiGymDialog(
        title: 'Remove log?',
        content: Text(
          'Remove this recorded serving of ${entry.name} '
          '(${entry.calories} Cal, '
          '${TimeOfDay.fromDateTime(entry.consumedAt.toLocal()).format(context)})? '
          'Only this log will be removed. Your meal plan will stay unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove Log'),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        !mounted ||
        !identical(data, controller) ||
        !controller.current ||
        controller.busy) {
      return;
    }
    try {
      final removed = await controller.removeFoodLog(entry);
      if (mounted &&
          identical(data, controller) &&
          controller.current &&
          removed == true) {
        _message('Log removed.');
      }
    } catch (_) {
      if (mounted && identical(data, controller) && controller.current) {
        _message('Could not remove the log. Please retry.');
      }
    }
  }

  PopupMenuButton<String> _loggedFoodMenu(
    FoodEntry entry, {
    required Key key,
    MealPlanItem? scheduled,
  }) => PopupMenuButton<String>(
    key: key,
    tooltip: 'Logged meal options',
    enabled:
        data.current &&
        !data.busy &&
        entry.id != null &&
        entry.authUserId.toString() == data.accountId,
    style: IconButton.styleFrom(
      minimumSize: const Size(44, 44),
      visualDensity: VisualDensity.standard,
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
    onSelected: (action) {
      if (!data.current ||
          data.busy ||
          entry.authUserId.toString() != data.accountId) {
        return;
      }
      switch (action) {
        case 'edit':
          _editor(entry: entry);
        case 'another':
          confirmLogMeal(
            context,
            data,
            scheduled == null
                ? FoodTemplate.entry(entry)
                : FoodTemplate(scheduled.name, scheduled.portion),
            scheduled: scheduled,
            category: entry.mealCategory ?? scheduled?.mealCategory ?? 'Lunch',
            another: true,
          );
        case 'remove':
          _removeLog(entry);
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'edit', child: Text('Edit Log')),
      PopupMenuItem(value: 'another', child: Text('Log Another Serving')),
      PopupMenuItem(value: 'remove', child: Text('Remove Log')),
    ],
  );

  Future<MealPlan?> _createPlan() async {
    final name = await promptMealPlanName(context);
    if (name == null || !mounted) return null;
    try {
      return await data.mutate(() => data.createMealPlan(name));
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
        _backendRecommendationsEnabled
            ? _visibleRecommendations
            : widget.recommendations,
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
          duoRecommended: true,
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
          recommendationOptions: () => _visibleRecommendations,
          onInteractionChanged: (active) {
            if (!mounted ||
                !identical(_foldedDetails[_MealsDetail.plan], route)) {
              return;
            }
            _planInteractionChanged(active);
          },
        ),
      ),
    );
    await _pushDetail(_MealsDetail.plan, route);
    if (mounted) _queuePlanRefresh();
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
            ? data.createMealPlan(name, copyPlanId: plan.id!)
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
        builder: (routeContext) {
          final media = MediaQuery.of(routeContext);
          final foldedDuo =
              DigiGymFeatures.compactPresentation(routeContext) &&
              media.orientation == Orientation.portrait;
          // Match folded Profile details: keep the viewport at the display
          // edge and reserve actual safe/gesture clearance in scroll content.
          final bottomClearance = foldedDuo
              ? math.max(
                  media.viewPadding.bottom,
                  math.max(
                    media.padding.bottom,
                    media.systemGestureInsets.bottom,
                  ),
                )
              : 0.0;
          return DuoSafeRoute(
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
                    bottom: !foldedDuo,
                    child: AnimatedBuilder(
                      animation: data,
                      builder: (context, _) => RefreshIndicator(
                        onRefresh: () => data.loadDay(data.date),
                        child: _diaryMealList(
                          context: context,
                          onPlanScreen: true,
                          padding: EdgeInsets.fromLTRB(
                            20,
                            20,
                            20,
                            20 + bottomClearance,
                          ),
                          header: [
                            if (foldedDuo)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (nutritionLocalDate(data.clock()) ==
                                      nutritionLocalDate(data.date)) ...[
                                    Text(
                                      'Today',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontFamily:
                                                DigiGymDashboardTheme.textFont,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  Text(
                                    MaterialLocalizations.of(context)
                                        .formatMediumDate(data.date),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontFamily:
                                              DigiGymDashboardTheme.textFont,
                                          fontWeight: FontWeight.w400,
                                          color: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.color,
                                        ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                MaterialLocalizations.of(context)
                                    .formatMediumDate(data.date),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _mealSections({
    bool onPlanScreen = false,
    bool hideEmptyPlanning = false,
  }) {
    final theme = Theme.of(context);
    final duoTypography = MealsTheme.usesWorkoutCardTypography(context);
    final compactDiary = !kIsWeb && duoTypography;
    final rows = data.entries;
    final scheduled = data.scheduledMeals;
    final linked = {
      for (final item in scheduled)
        if (data.loggedMeal(item)?.id != null) data.loggedMeal(item)!.id!,
    };
    Widget header(String category) => Row(
      children: [
        Expanded(
          child: Text(
            category,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFamily:
                  duoTypography && NutritionMath.categories.contains(category)
                  ? DigiGymDashboardTheme.textFont
                  : null,
              fontWeight:
                  duoTypography && NutritionMath.categories.contains(category)
                  ? FontWeight.w600
                  : FontWeight.w700,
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
    );
    Widget loggedCard(
      FoodEntry entry, {
      bool contentOnly = false,
      bool compactSpacing = false,
    }) {
      final menu = DigiGymFeatures.currentWorkflows(context)
          ? _loggedFoodMenu(
              entry,
              key: ValueKey('diary-entry-options-${entry.id}'),
            )
          : PopupMenuButton<String>(
              enabled: !data.busy,
              onSelected: (action) =>
                  action == 'edit' ? _editor(entry: entry) : _delete(entry),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            );
      return Padding(
        padding: EdgeInsets.only(bottom: contentOnly ? 0 : 12),
        child: MealInformationCard(
          key: ValueKey('diary-entry-${entry.id}'),
          contentOnly: contentOnly,
          compactSpacing: compactSpacing,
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
          loggedStatus: compactDiary ? true : null,
          centerTrailing: compactDiary,
          trailing: compactDiary ? menu : null,
          footer: compactDiary
              ? null
              : Align(alignment: Alignment.centerRight, child: menu),
        ),
      );
    }

    List<Widget> meals(String category, {bool contentOnly = false}) {
      final planned = scheduled.where((item) => item.mealCategory == category);
      final unlinked = rows.where(
        (row) =>
            !linked.contains(row.id) &&
            (row.mealCategory ?? 'Unassigned') == category,
      );
      final compactSiblings =
          compactDiary && contentOnly && planned.length + unlinked.length > 1;
      return [
        for (final item in planned)
          _scheduledCard(item, contentOnly: contentOnly),
        for (final entry in unlinked)
          loggedCard(
            entry,
            contentOnly: contentOnly,
            compactSpacing: compactSiblings,
          ),
      ];
    }

    Widget divider({double height = 1}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(height: height, color: theme.colorScheme.outlineVariant),
    );
    Widget categoryHeader(String category) {
      final firstPlanned = scheduled
          .where((item) => item.mealCategory == category)
          .firstOrNull;
      final firstLogged = rows
          .where(
            (row) =>
                !linked.contains(row.id) &&
                (row.mealCategory ?? 'Unassigned') == category,
          )
          .firstOrNull;
      final name = firstPlanned?.name ?? firstLogged?.name;
      final hasAction = compactDiary
          ? name != null
          : firstPlanned != null && data.loggedMeal(firstPlanned) == null;
      final actionExtent = hasAction ? kMinInteractiveDimension : 0.0;
      final actionWidth = hasAction && compactDiary
          ? MealInformationCard.diaryActionWidth(context)
          : actionExtent;
      final bodyTopInset = firstPlanned != null
          ? 8.0
          : firstLogged != null
          ? 16.0
          : 0.0;
      final defaults = DefaultTextStyle.of(context);
      var titleStyle = defaults.style.merge(
        theme.textTheme.titleMedium?.copyWith(
          fontFamily: DigiGymDashboardTheme.textFont,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      );
      if (MediaQuery.boldTextOf(context)) {
        titleStyle = titleStyle.copyWith(fontWeight: FontWeight.bold);
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            var titleLeading = 0.0;
            if (name != null) {
              final title =
                  TextPainter(
                    text: TextSpan(text: name, style: titleStyle),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    locale: Localizations.maybeLocaleOf(context),
                    textHeightBehavior: defaults.textHeightBehavior,
                  )..layout(
                    maxWidth: math.max(
                      0,
                      constraints.maxWidth - actionWidth - (hasAction ? 8 : 0),
                    ),
                  );
              titleLeading = math.max(0.0, (actionExtent - title.height) / 2);
              title.dispose();
            }
            final dividerShift = (bodyTopInset + titleLeading) / 2;
            const topInset = 4.0;
            // Retain the divider and meal-body positions. Divide the space
            // above the line evenly around the header's natural-height row.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: topInset),
                  child: Transform.translate(
                    offset: Offset(0, (dividerShift - topInset) / 2),
                    child: header(category),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, dividerShift),
                  transformHitTests: false,
                  child: Divider(
                    height: 1,
                    color: theme.colorScheme.outlineVariant,
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    Widget categoryCard(String category) {
      final content = meals(category, contentOnly: true);
      return WorkoutGlassCard(
        key: ValueKey('diary-category-$category'),
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            categoryHeader(category),
            for (var i = 0; i < content.length; i++) ...[
              if (i > 0) divider(height: compactDiary ? 1 : 12),
              content[i],
            ],
          ],
        ),
      );
    }

    return <Widget>[
      if (!hideEmptyPlanning &&
          data.activeMealPlanId == null &&
          !data.libraryLoading)
        TextButton(
          onPressed: () {
            if (onPlanScreen) Navigator.of(context).pop();
            _tabs.animateTo(_sections.indexOf(2));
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
      for (final category
          in [
            ...NutritionMath.categories,
            if (rows.any((row) => row.mealCategory == null)) 'Unassigned',
          ].where(
            (category) =>
                !hideEmptyPlanning ||
                rows.any(
                  (row) => (row.mealCategory ?? 'Unassigned') == category,
                ),
          )) ...[
        const SizedBox(height: 22),
        if (duoTypography &&
            scheduled.isNotEmpty &&
            NutritionMath.categories.contains(category) &&
            (scheduled.any((item) => item.mealCategory == category) ||
                rows.any((row) => row.mealCategory == category)))
          categoryCard(category)
        else ...[
          header(category),
          const SizedBox(height: 9),
          ...meals(category),

          if (!rows.any(
                (row) => (row.mealCategory ?? 'Unassigned') == category,
              ) &&
              !scheduled.any((i) => i.mealCategory == category))
            Text('No meals planned.', style: theme.textTheme.bodySmall),
        ],
      ],
    ];
  }

  bool get _diaryScheduleReady =>
      data.current &&
      !data.loading &&
      !data.libraryLoading &&
      !data.busy &&
      data.error == null &&
      data.libraryError == null &&
      data.mealPlanPreference.ready &&
      !data.mealPlanPreference.busy &&
      data.mealPlanPreference.error == null;

  Widget _diaryMealList({
    required BuildContext context,
    required EdgeInsets padding,
    required List<Widget> header,
    bool onPlanScreen = false,
    bool? primary,
    Key? key,
  }) {
    Widget list(List<Widget> children) => ListView(
      key: key,
      primary: primary,
      padding: padding,
      children: children,
    );
    Widget ordinary() =>
        list([...header, ..._mealSections(onPlanScreen: onPlanScreen)]);
    if (!MealsTheme.usesWorkoutCardTypography(context) ||
        !_diaryScheduleReady ||
        data.scheduledMeals.isNotEmpty) {
      return ordinary();
    }
    Widget empty() => CustomScrollView(
      key: key,
      primary: primary,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            padding.left,
            padding.top,
            padding.right,
            0,
          ),
          sliver: SliverList.list(
            children: [
              ...header,
              // Quick Logs and other consumed food remain visible even when
              // the selected date has no planned meals.
              ..._mealSections(
                onPlanScreen: onPlanScreen,
                hideEmptyPlanning: true,
              ),
            ],
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              0,
              padding.right,
              padding.bottom,
            ),
            child: const _NoMealsPlanned(),
          ),
        ),
      ],
    );
    final planId = data.activeMealPlanId;
    if (planId == null || planId == 0 || data.itemsFor(planId).isNotEmpty) {
      return empty();
    }
    // An empty cache cannot distinguish an empty custom plan from a pending
    // initial read. Confirm it once with the existing controller read before
    // presenting an empty schedule; no controller or persistence is changed.
    return StatefulBuilder(
      builder: (context, update) {
        final check = (_emptyPlanChecks ??= {}).putIfAbsent(
          planId,
          () => data.loadItems(planId),
        );
        return FutureBuilder<void>(
          future: check,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return ordinary();
            }
            if (snapshot.hasError) {
              return list([
                ...header,
                const Text('Could not load the meal schedule. Please retry.'),
                TextButton(
                  onPressed: () => update(() {
                    _emptyPlanChecks?.remove(planId);
                  }),
                  child: const Text('Retry schedule'),
                ),
                ..._mealSections(
                  onPlanScreen: onPlanScreen,
                  hideEmptyPlanning: true,
                ),
              ]);
            }
            return _diaryScheduleReady && data.scheduledMeals.isEmpty
                ? empty()
                : ordinary();
          },
        );
      },
    );
  }

  Widget _diary() {
    const panePadding = EdgeInsets.symmetric(vertical: 16);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final diaryAccent = MealsTheme.diaryAccent(theme.brightness);
    final planFill = dark ? const Color(0xFF38494F) : const Color(0xFFD2DCE0);
    final planBorder = dark ? const Color(0xFF53686C) : const Color(0xFFA3B2BA);
    final planInk = dark ? const Color(0xFFD0DEE0) : const Color(0xFF395662);
    final quickLog = DigiGymFeatures.currentWorkflows(context);
    final folded = DigiGymFeatures.compactPresentation(context);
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
                      if (DigiGymFeatures.currentWorkflows(context)) {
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
        primaryTextColor: MealsTheme.sageAccentOf(context) == null
            ? null
            : MealsTheme.softPrimaryText,
        consumed: data.totals?.calories,
      ),
      const SizedBox(height: 14),
      if (DigiGymFeatures.currentWorkflows(context))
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
        final editor = data.current && identical(_diaryEditor?.controller, data)
            ? _diaryEditor
            : null;
        if (folded || columns == null) {
          // Reparent the same keyed form if an unfolded edit becomes narrow.
          // Its fields and unsaved values stay intact through posture changes.
          if (editor != null) return editor;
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
                padding: panePadding,
                children: summary,
              ),
            ),
            second:
                editor ??
                _diaryMealList(
                  context: context,
                  primary: false,
                  key: PageStorageKey('diary-entries-${data.accountId}-$date'),
                  padding: EdgeInsets.only(
                    bottom: 28 + MediaQuery.paddingOf(context).bottom,
                  ),
                  header: [
                    if (_workoutPlanLayout)
                      Padding(
                        padding: EdgeInsets.only(top: panePadding.top),
                        child: ConstrainedBox(
                          // Match the existing date selector's interaction row,
                          // sharing its pane inset without moving its controls.
                          constraints: const BoxConstraints(
                            minHeight: kMinInteractiveDimension,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Daily Meal Plan',
                              key: const ValueKey('daily-meal-plan-heading'),
                              textAlign: TextAlign.start,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontFamily: DigiGymDashboardTheme.textFont,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
          ),
        );
      },
    );
  }

  Widget _scheduledCard(MealPlanItem item, {bool contentOnly = false}) {
    final logged = data.loggedMeal(item);
    final totals = portionTotals(item.portion);
    final compactLog = MealsTheme.usesWorkoutCardTypography(context);
    final refinedDiary = compactLog && !kIsWeb;
    void logMeal() {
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
    }

    final VoidCallback? onLogMeal = data.busy ? null : logMeal;
    final logAction = compactLog
        ? IconButton(
            key: ValueKey('log-scheduled-${item.id}'),
            tooltip: 'Log Meal',
            onPressed: onLogMeal,
            style: IconButton.styleFrom(
              foregroundColor: MealsTheme.actionColor(context),
              backgroundColor: Colors.transparent,
              side: BorderSide.none,
              minimumSize: const Size(44, 44),
              visualDensity: VisualDensity.standard,
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            icon: const Icon(Icons.edit_note_rounded),
          )
        : TextButton.icon(
            key: ValueKey('log-scheduled-${item.id}'),
            icon: const Icon(Icons.add),
            onPressed: onLogMeal,
            label: const Text('Log Meal'),
          );
    final loggedMenu = logged == null
        ? null
        : DigiGymFeatures.currentWorkflows(context)
        ? _loggedFoodMenu(
            logged,
            key: ValueKey('logged-scheduled-options-${item.id}'),
            scheduled: item,
          )
        : PopupMenuButton<String>(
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
              PopupMenuItem(value: 'edit', child: Text('Edit logged food')),
              PopupMenuItem(
                value: 'another',
                child: Text('Log another serving'),
              ),
            ],
          );
    return Padding(
      padding: EdgeInsets.only(bottom: contentOnly ? 0 : 12),
      child: MealInformationCard(
        key: ValueKey('scheduled-meal-${item.id}'),
        contentOnly: contentOnly,
        compactSpacing: compactLog,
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
        loggedStatus: refinedDiary ? logged != null : null,
        centerTrailing: refinedDiary,
        trailing: compactLog
            ? (logged == null
                  ? logAction
                  : refinedDiary
                  ? loggedMenu
                  : null)
            : null,
        footer: refinedDiary
            ? null
            : logged == null
            ? compactLog
                  ? null
                  : Align(alignment: Alignment.centerLeft, child: logAction)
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
                    loggedMenu!,
                  ],
                ),
              ),
      ),
    );
  }

  Widget _mealSelectionPlaceholder({required bool noMatches}) {
    final theme = Theme.of(context);
    final waiting = noMatches || _selectedMealId != null;
    return Center(
      key: const ValueKey('meal-selection-placeholder'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (waiting && _recommendationsPending)
              const CircularProgressIndicator()
            else
              Icon(
                Icons.restaurant_rounded,
                size: 36,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            const SizedBox(height: 12),
            Text(
              waiting && _recommendationsPending
                  ? 'Loading Meals'
                  : waiting && _backendRecommendationsFailed
                  ? 'Could Not Load Meals'
                  : noMatches
                  ? 'No Recommended Meals'
                  : 'Select a Meal',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              waiting && _recommendationsPending
                  ? 'Loading meal recommendations.'
                  : waiting && _backendRecommendationsFailed
                  ? 'Please retry loading your meal recommendations.'
                  : noMatches
                  ? 'No meals match your current goals and preferences.'
                  : 'Choose a meal to view its details.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (waiting &&
                _backendRecommendationsFailed &&
                !_recommendationsPending)
              TextButton(
                onPressed: () => setState(() => _backendMealsKey = null),
                child: const Text('Retry'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _discover() => LayoutBuilder(
    builder: (context, constraints) {
      _queueBackendRecommendations();
      final duo = MealsTheme.usesWorkoutCardTypography(context);
      final media = MediaQuery.of(context);
      final bottomClearance = duo
          ? math.max(
              media.viewPadding.bottom,
              math.max(media.padding.bottom, media.systemGestureInsets.bottom),
            )
          : media.padding.bottom;
      final theme = Theme.of(context);
      final wide =
          DuoLayout.columns(
            context,
            constraints.maxWidth - 40,
            firstMin: 300,
            secondMin: 320,
          ) !=
          null;
      final matches = _visibleRecommendations
          .where(
            (meal) =>
                duo ||
                meal.name.toLowerCase().contains(_query.trim().toLowerCase()),
          )
          .toList();
      final manualSelection = _manualMealSelection;
      final selected =
          matches.where((meal) => meal.id == _selectedMealId).firstOrNull ??
          (manualSelection ? null : matches.firstOrNull);
      if (!manualSelection) _selectedMealId = selected?.id;
      final alignDiary = duo && wide;
      final listing = ListView(
        primary: false,
        key: PageStorageKey('nutrition-discover-${data.accountId}'),
        padding: EdgeInsets.fromLTRB(
          wide ? 0 : 20,
          duo ? 16 : 20,
          wide ? 0 : 20,
          20 + bottomClearance,
        ),
        children: [
          if (duo) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Recommended Meals',
                  key: const ValueKey('recommended-meals-heading'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontFamily: DigiGymDashboardTheme.textFont,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Text(
              'Explore meals for your goals and preferences.',
              key: const ValueKey('recommended-meals-subtitle'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: DigiGymDashboardTheme.textFont,
                fontWeight: FontWeight.w400,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
          ] else ...[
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
          ],
          if (matches.isEmpty)
            if (manualSelection && _recommendationsPending)
              const LinearProgressIndicator()
            else
              Text(
                manualSelection && _backendRecommendationsFailed
                    ? 'Could not load meal recommendations.'
                    : duo
                    ? 'No recommended meals available.'
                    : 'No meals match your search.',
              ),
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
            // The native detail viewport stays full-height; its insets are
            // scroll content, so the final ingredient can clear the gesture area.
            padding: alignDiary && selected != null
                ? EdgeInsets.zero
                : EdgeInsets.only(top: alignDiary ? 16 : 8, bottom: 20),
            child: selected == null
                ? manualSelection
                      ? _mealSelectionPlaceholder(noMatches: matches.isEmpty)
                      : const Align(
                          alignment: Alignment.topLeft,
                          child: Text('No matching meals.'),
                        )
                : MealDetailsContent(
                    key: ValueKey(selected.id),
                    meal: selected,
                    embedded: true,
                    duoRecommended: duo,
                    headingMinHeight: alignDiary
                        ? kMinInteractiveDimension
                        : null,
                    padding: alignDiary
                        ? EdgeInsets.fromLTRB(0, 16, 0, 20 + bottomClearance)
                        : EdgeInsets.zero,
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

  // Native inner-display regions are supplied only for the iPhone Duo.
  // Android landscape and ordinary iOS windows cannot opt into this layout.
  bool get _workoutPlanLayout =>
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
      DuoLayout.regionsOf(context)?.display == DuoDisplay.inner;

  Widget _plans() {
    if (_backendRecommendationsEnabled) _queueBackendRecommendations();
    final workoutLayout = _workoutPlanLayout;
    final scrollTopInset = workoutLayout && !kIsWeb ? 12.0 : 0.0;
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
    final feedback = <Widget>[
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
        Padding(
          padding: EdgeInsets.only(top: workoutLayout ? 16 : 20),
          child: const Text('No saved plans yet. Create your first meal plan.'),
        ),
    ];
    final children = <Widget>[
      Text(
        'My Meal Plans',
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      const Text('Create and manage your meal routines.'),
      SizedBox(height: workoutLayout ? 16 : 18),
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
      if (!workoutLayout) ...feedback,
      const SizedBox(height: 12),
      WorkoutGlassCard(
        key: const ValueKey('recommended-meal-plan'),
        selectionOutline: wide && selected?.id == 0,
        selectionColor: MealsTheme.sageAccentOf(context),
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
                    color: MealsTheme.activePlanColor(context),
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
      if (workoutLayout) ...feedback,
      for (final plan in data.plans)
        Padding(
          padding: EdgeInsets.only(top: workoutLayout ? 12 : 14),
          child: WorkoutGlassCard(
            selectionOutline: wide && selected?.id == plan.id,
            selectionColor: MealsTheme.sageAccentOf(context),
            padding: const EdgeInsets.all(8),
            child: ListTile(
              contentPadding: workoutLayout ? null : EdgeInsets.zero,
              selectedColor: workoutLayout
                  ? MealsTheme.primaryTextColor(context)
                  : null,
              leading: Icon(
                Icons.calendar_month_outlined,
                color: workoutLayout
                    ? MealsTheme.actionColor(context)
                    : Theme.of(context).colorScheme.primary,
              ),
              key: ValueKey('meal-plan-select-${plan.id}'),
              selected: wide && selected?.id == plan.id,
              title: Text(
                plan.name,
                style: workoutLayout
                    ? TextStyle(
                        fontWeight: FontWeight.w600,
                        color: selected?.id == plan.id
                            ? MealsTheme.actionColor(context)
                            : MealsTheme.primaryTextColor(context),
                      )
                    : const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                data.activeMealPlanId == plan.id ? 'Active Plan' : '7-day plan',
                style: workoutLayout
                    ? TextStyle(
                        color: data.activeMealPlanId == plan.id
                            ? MealsTheme.activePlanColor(context)
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: data.activeMealPlanId == plan.id
                            ? FontWeight.w600
                            : null,
                      )
                    : MealsTheme.sageAccentOf(context) != null &&
                          data.activeMealPlanId == plan.id
                    ? TextStyle(color: MealsTheme.activePlanColor(context))
                    : null,
              ),
              onTap: () => _openPlan(plan),
              trailing: PopupMenuButton<String>(
                icon: workoutLayout
                    ? Icon(
                        Icons.more_horiz,
                        color:
                            MealsTheme.sageAccentOf(context) ??
                            (Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : Colors.black),
                      )
                    : null,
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
        20 + scrollTopInset,
        columns ? 0 : 20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: children,
    );
    final plans = LayoutBuilder(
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
                    scrollTopInset: scrollTopInset,
                    controller: data,
                    plan: selected,
                    groceries: widget.groceries,
                    user: widget.user,
                    recommendations: widget.recommendations,
                    recommendationOptions: () => _visibleRecommendations,
                    onInteractionChanged: _planInteractionChanged,
                  ),
          ),
        );
      },
    );
    if (!workoutLayout) return plans;
    if (kIsWeb) {
      return Column(
        children: [
          const SizedBox(height: 12),
          Expanded(child: plans),
        ],
      );
    }
    // Like Food Diary, the viewport begins at the tabs; its original top gap
    // now scrolls with each pane. Retain the existing transparent ink boundary.
    return ClipRect(
      child: Material(type: MaterialType.transparency, child: plans),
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
                  if (_sections.contains(1))
                    DigiGymFeatures.currentWorkflows(context)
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
                  _KeepNutritionPage(
                    key: const ValueKey('diary'),
                    child: _diary(),
                  ),
                  if (_sections.contains(1))
                    _KeepNutritionPage(
                      key: const ValueKey('recommendations'),
                      child: _discover(),
                    ),
                  _KeepNutritionPage(
                    key: const ValueKey('plans'),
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
    WidgetsBinding.instance.removeObserver(this);
    data.removeListener(_planRefreshChanged);
    _closeFoodHistory();
    _search.dispose();
    _tabs.dispose();
    super.dispose();
  }
}

class _NoMealsPlanned extends StatelessWidget {
  const _NoMealsPlanned();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final neutral = theme.brightness == Brightness.light
        ? const Color(0xFF5C6873)
        : const Color(0xFF9CA8B3);
    return Center(
      key: const ValueKey('no-meals-planned'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_note_outlined, size: 36, color: neutral),
            const SizedBox(height: 16),
            Text(
              'No Meals Planned',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontFamily: DigiGymDashboardTheme.textFont,
                fontWeight: FontWeight.w600,
                color: neutral,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "You don't have any meals scheduled for this day.",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: DigiGymDashboardTheme.textFont,
                fontWeight: FontWeight.w400,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeepNutritionPage extends StatefulWidget {
  final Widget child;
  const _KeepNutritionPage({super.key, required this.child});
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
