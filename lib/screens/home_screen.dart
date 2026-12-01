import '../services/activity_key_value_storage.dart';
import '../config/platform_features.dart';
import '../services/recommendation_preferences.dart';
import '../services/local_workout_plans.dart';
import '../services/local_workout_today.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage, FlutterSecureKeyValueStorage;

import '../models/user_profile.dart';
import '../models/daily_overview.dart';
import '../models/workout_record_details.dart';
import '../models/workout_checklist.dart';
import '../models/workout_plan.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_screen_theme.dart';
import '../theme/meals_theme.dart';
import '../widgets/floating_bottom_navigation_bar.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../services/digigym_api.dart';
import '../services/digigym_data_source.dart';
import '../services/nutrition_controller.dart';
import '../services/nutrition_goal_preferences.dart';
import '../services/nutrition_workspace_data_source.dart';
import '../services/serverpod_digigym_data_source.dart';
import '../services/dashboard_personalization.dart';
import '../services/meal_recommendation_service.dart';
import '../services/grocery_list_controller.dart';
import '../services/workout_schedule_controller.dart';
import '../services/workout_session_controller.dart';
import '../services/workout_start_preference.dart';
import '../services/workout_checklist_controller.dart';
import '../services/workout_scheduling.dart';
import '../models/workout_schedule_day.dart';
import '../widgets/workout_schedule_details.dart';
import '../widgets/workout_streak_dialog.dart';
import '../widgets/duo_layout.dart';
import '../widgets/digigym_dialog.dart';
import 'dashboard_screen.dart';
import 'workouts_screen.dart';
import 'workout_history_screen.dart';
import 'meal_page.dart';
import 'grocery_screen.dart';
import 'profile_screen.dart';
import 'edit_profile_screen.dart';

class HomeScreen extends StatefulWidget {
  final UserProfile user;
  final Future<void> Function() onLogout;
  final Function(UserProfile) onUpdateProfile;
  final DigiGymApi api;
  final DigiGymDataSource? dataSource;
  final NutritionWorkspaceDataSource? nutritionDataSource;
  final String? avatarInitials;
  final Future<void> Function()? onResetDemo;
  final bool demoResetting;
  final String motivationalMessage;
  final DateTime Function()? clock;
  final WorkoutScheduleController? workoutSchedule;
  final KeyValueStorage? workoutSessionStorage;
  final ActivityKeyValueStorage? workoutScheduleStorage;
  final KeyValueStorage? workoutPreferenceStorage;
  final KeyValueStorage? workoutChecklistStorage;
  final KeyValueStorage? customWorkoutStorage;
  final KeyValueStorage? mealPlanPreferenceStorage;
  final KeyValueStorage? nutritionGoalStorage;
  final KeyValueStorage? recommendationPreferenceStorage;
  final KeyValueStorage? groceryStorage;
  final Duration Function()? workoutMonotonicNow;
  final DeviceLayoutProfile deviceProfile;
  final DuoNavigationRegions? navigationRegions;
  final bool observeNativeRegions;

  const HomeScreen({
    super.key,
    required this.user,
    required this.onLogout,
    required this.onUpdateProfile,
    this.api = digiGymApi,
    this.dataSource,
    this.nutritionDataSource,
    this.avatarInitials,
    this.onResetDemo,
    this.demoResetting = false,
    this.motivationalMessage = DashboardPersonalization.defaultMessage,
    this.clock,
    this.workoutSchedule,
    this.workoutSessionStorage,
    this.workoutScheduleStorage,
    this.workoutPreferenceStorage,
    this.workoutChecklistStorage,
    this.customWorkoutStorage,
    this.mealPlanPreferenceStorage,
    this.nutritionGoalStorage,
    this.recommendationPreferenceStorage,
    this.groceryStorage,
    this.workoutMonotonicNow,
    this.deviceProfile = DeviceLayoutProfile.standard,
    this.navigationRegions,
    this.observeNativeRegions = true,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _pageKey = GlobalKey();
  int selectedIndex = 0;
  late final _workoutsKey = GlobalKey();
  bool _selectingTab = false;
  bool _profileCompactDetail = false;
  NutritionController? _nutrition;
  NutritionGoalPreferences? _nutritionGoals;
  KeyValueStorage? _nutritionGoalStorage;

  void _releaseNutritionGoals() {
    _nutritionGoals?.removeListener(_nutritionGoalsChanged);
    _nutritionGoals?.dispose();
    _nutritionGoals = null;
  }

  void _nutritionGoalsChanged() {
    if (mounted &&
        _nutritionGoals?.accountId == widget.user.accountId &&
        widget.api.authenticatedAccountId == widget.user.accountId) {
      setState(() {});
    }
  }

  void _bindNutritionGoals() {
    final id = widget.user.accountId;
    final account =
        !widget.user.isDemo &&
            NutritionGoalPreferences.isAccountId(id) &&
            widget.api.authenticatedAccountId == id
        ? id
        : null;
    if (_nutritionGoals?.accountId == account &&
        identical(_nutritionGoalStorage, widget.nutritionGoalStorage)) {
      return;
    }
    _releaseNutritionGoals();
    _nutritionGoalStorage = widget.nutritionGoalStorage;
    if (account == null) return;
    final preference = NutritionGoalPreferences(
      accountId: account,
      storage: widget.nutritionGoalStorage,
    );
    _nutritionGoals = preference;
    preference.addListener(_nutritionGoalsChanged);
    unawaited(preference.initialize());
  }

  RecommendationPreferences? _recommendationPreferences;
  KeyValueStorage? _recommendationStorage;
  void _bindRecommendationPreferences() {
    final account =
        DigiGymFeatures.currentWorkflows(
              context,
              deviceProfile: widget.deviceProfile,
            ) &&
            !widget.user.isDemo &&
            _data.ownsProfile(widget.user) &&
            RecommendationPreferences.isAccountId(widget.user.accountId)
        ? widget.user.accountId
        : null;
    if (_recommendationPreferences?.accountId == account &&
        identical(
          _recommendationStorage,
          widget.recommendationPreferenceStorage,
        )) {
      return;
    }
    _recommendationPreferences?.dispose();
    _recommendationPreferences = null;
    _recommendationStorage = widget.recommendationPreferenceStorage;
    if (account == null) return;
    _recommendationPreferences = RecommendationPreferences(
      accountId: account,
      storage: widget.recommendationPreferenceStorage,
    );
    unawaited(_recommendationPreferences!.initialize());
  }

  StreamSubscription<DuoNavigationRegions?>? _duoRegionsSubscription;
  DuoNavigationRegions? _duoRegions;
  GroceryListController? _groceries;
  late WorkoutScheduleController _schedule;
  WorkoutSessionController? _workoutSession;
  LocalWorkoutPlans? _customPlans;

  LocalWorkoutToday? _todayWorkout;
  KeyValueStorage? _todayWorkoutStorage;
  void _bindTodayWorkout() {
    final account =
        DigiGymFeatures.currentWorkflows(
              context,
              deviceProfile: widget.deviceProfile,
            ) &&
            !widget.user.isDemo &&
            _data.ownsProfile(widget.user)
        ? widget.user.accountId
        : null;
    if (_todayWorkout?.accountId != account ||
        !identical(_todayWorkoutStorage, widget.customWorkoutStorage)) {
      _schedule.bindTodayWorkout(null);
      _todayWorkout?.dispose();
      _todayWorkout = null;
      _todayWorkoutStorage = widget.customWorkoutStorage;
    }
    if (account != null && _todayWorkout == null) {
      _todayWorkout = LocalWorkoutToday(
        accountId: account,
        storage: widget.customWorkoutStorage,
        clock: widget.clock,
      );
      unawaited(_todayWorkout!.initialize());
    }
    _schedule.bindTodayWorkout(_todayWorkout);
  }

  void _bindActiveWorkoutPlans() {
    final account = _data.ownsProfile(widget.user) && !widget.user.isDemo
        ? widget.user.accountId
        : null;
    if (_customPlans?.accountId != account) {
      _customPlans?.dispose();
      _customPlans = null;
    }
    if (account != null && _customPlans == null) {
      _customPlans = LocalWorkoutPlans(
        accountId: account,
        storage: widget.customWorkoutStorage,
      );
      unawaited(_customPlans!.initialize());
    }
    _schedule.bindCustomPlans(_customPlans);
    _syncCustomChecklist();
  }

  void _syncCustomChecklist() {
    final checklist = _checklist;
    if (checklist == null || checklist.accountId != _schedule.accountId) return;
    checklist.registerCustomPlans(
      checklist.accountId,
      _schedule
          .week(user: widget.user, date: checklist.today)
          .where((day) => day.date == checklist.today)
          .map((day) => day.plan)
          .whereType<WorkoutPlan>(),
    );
    final assigned = _schedule
        .week(user: widget.user, date: checklist.today)
        .firstWhere((day) => day.date == checklist.today);
    checklist.registerTodayOverride(
      checklist.accountId,
      assigned.isTodayOverride ? assigned.plan : null,
    );
  }

  WorkoutChecklistController? _checklist;
  String? _checklistScope;
  WorkoutStartPreference? _workoutStartPreference;
  bool _ownsSchedule = false;
  bool _focusSchedule = false;
  bool _demoResetConfirming = false;
  int? _streakDays;
  bool _streakUnavailable = false;
  Future<int>? _streakInFlight;
  DateTime? _streakRequestDay;
  Future<void>? _historyInFlight;
  final _overviewHistory = ValueNotifier(OverviewHistoryStatus.loading);

  bool get _overviewEnabled =>
      !widget.user.isDemo &&
      (Theme.of(context).platform == TargetPlatform.android ||
          Theme.of(context).platform == TargetPlatform.iOS);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindChecklist();
  }

  void _bindChecklist({bool force = false}) {
    final account = widget.user.accountId;
    final enabled =
        _overviewEnabled && account != null && _data.ownerId == account;
    final plans = enabled
        ? [
            WorkoutPlan.forUser(widget.user),
            ...WorkoutPlan.alternativesForUser(widget.user),
          ]
        : <WorkoutPlan>[];
    final scope = enabled
        ? '$account:${plans.map(workoutChecklistPlanId).join(':')}'
        : null;
    if (!force && scope == _checklistScope) return;
    _checklist?.dispose();
    _checklist = null;
    _checklistScope = scope;
    if (enabled) {
      _checklist = WorkoutChecklistController(
        accountId: account,
        plans: plans,
        storage: widget.workoutChecklistStorage,
        clock: widget.clock,
      );
      unawaited(_checklist!.refreshDate());
    }
  }

  void _refreshOverviewHistory() {
    final session = _workoutSession;
    if (_overviewEnabled && session != null) {
      unawaited(_fetchWorkoutHistory(session).catchError((Object _) {}));
    }
  }

  void _refreshOverview() {
    if (!_overviewEnabled) return;
    _refreshOverviewHistory();
    final nutrition = _nutrition;
    if (nutrition != null) {
      unawaited(() async {
        await nutrition.waitForIdle();
        if (mounted && identical(nutrition, _nutrition)) {
          await nutrition.refreshToday();
        }
      }());
    }
  }

  ({WorkoutSessionController? session, ValueNotifier<Future<int>?> streak})?
  _streakPopup;

  DigiGymDataSource get _data =>
      widget.dataSource ?? ServerpodDigiGymDataSource(api: widget.api);

  String? get _streakAccount =>
      _data.ownsProfile(widget.user) ? widget.user.accountId : null;

  Future<void> _loadStreak({bool afterCompletion = false}) async {
    final account = _streakAccount;
    final data = _data;
    if (account == null || data.ownerId != account) {
      _invalidateStreakPopup();
      return;
    }
    final now = (widget.clock ?? DateTime.now)();
    final day = workoutLocalDate(now);
    final popup = _streakPopup;
    final pending = _streakInFlight;
    if (!afterCompletion && pending != null && _streakRequestDay == day) {
      if (popup != null && identical(popup.session, _workoutSession)) {
        popup.streak.value = pending;
      }
      return;
    }

    final request = Future<int>.sync(() => data.getWorkoutStreak(now));
    _streakInFlight = request;
    _streakRequestDay = day;
    if (popup != null && identical(popup.session, _workoutSession)) {
      popup.streak.value = request;
    }
    int? days;
    bool unavailable = false;
    try {
      days = await request;
    } catch (_) {
      unavailable = true;
    }
    if (!mounted || !identical(request, _streakInFlight)) return;
    _streakInFlight = null;
    if (data.ownerId != account || _streakAccount != account) {
      _invalidateStreakPopup();
      return;
    }
    setState(() {
      _streakDays = days;
      _streakUnavailable = unavailable;
    });
  }

  void _invalidateStreakPopup() {
    final popup = _streakPopup;
    if (popup == null) return;
    // Home can be updating under a modal that belongs to the previous account.
    scheduleMicrotask(() {
      if (identical(_streakPopup?.streak, popup.streak)) {
        popup.streak.value = null;
      }
    });
  }

  Future<void> _openWorkoutStreak() async {
    if (_streakPopup != null) return;
    final session = _workoutSession;
    bool isCurrentAccount() =>
        mounted &&
        session != null &&
        identical(_workoutSession, session) &&
        _data.ownerId == session.accountId;

    final streak = ValueNotifier<Future<int>?>(null);
    _streakPopup = (session: session, streak: streak);
    final navigator = Navigator.of(context, rootNavigator: true);
    AssignedWorkoutDay? todayAssignment() {
      if (_schedule.assignmentLoading ||
          !_schedule.configured ||
          (_schedule.error != null &&
              !_schedule.usingCustomPlan &&
              !_schedule.hasTodayOverride) ||
          _schedule.accountId != session?.accountId) {
        return null;
      }
      final today = workoutLocalDate((widget.clock ?? DateTime.now)());
      return _schedule
          .week(user: widget.user, date: today)
          .firstWhere((day) => day.date == today);
    }

    final route = DialogRoute<bool>(
      context: navigator.context,
      builder: (_) => WorkoutStreakDialog(
        streak: streak,
        history: session?.history,
        isCurrentAccount: isCurrentAccount,
        clock: widget.clock ?? DateTime.now,
        retryStreak: () => unawaited(_loadStreak()),
        loadHistory: () => _fetchWorkoutHistory(session!),
        accountId: session?.accountId,
        scheduleChanges: _schedule,
        refinedAndroid: _overviewEnabled,
        todayAssignment: todayAssignment,
        neutralToday: () {
          final day = todayAssignment();
          return day != null &&
              (!day.isWorkout || day.plan?.isRecovery == true);
        },
      ),
    );
    if (isCurrentAccount()) unawaited(_loadStreak());
    try {
      final viewHistory = await navigator.push(route);
      await route.completed;
      if (viewHistory == true && isCurrentAccount()) _openActivity(null);
    } finally {
      _streakPopup = null;
      streak.dispose();
    }
  }

  void _observeDuoRegions() {
    if (!widget.observeNativeRegions ||
        widget.deviceProfile != DeviceLayoutProfile.iPhoneDuo ||
        widget.navigationRegions != null ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    _duoRegionsSubscription = DuoNavigationRegions.observe().listen(
      (regions) {
        if (mounted) setState(() => _duoRegions = regions);
      },
      onError: (Object _) {
        if (mounted) setState(() => _duoRegions = null);
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _bindSchedule();
    _bindWorkoutSession();
    _bindWorkoutStartPreference();
    _bindNutrition();
    WidgetsBinding.instance.addObserver(this);
    _observeDuoRegions();
    unawaited(_loadStreak());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    _workoutSession?.foregroundChanged(foreground: foreground);
    if (foreground) unawaited(_schedule.reload());
    if (foreground) unawaited(_loadStreak());
    if (foreground) _refreshOverviewHistory();
    if (foreground) unawaited(_checklist?.refreshDate(retry: true));
    // Do not replace a form's reviewed base while its modal route is open.
    if (foreground && ModalRoute.of(context)?.isCurrent != false) {
      unawaited(_workoutSession?.refreshRemote());
      unawaited(_groceries?.refresh());
    }
    if (foreground) unawaited(_todayWorkout?.refreshDate());
    if (foreground && _nutrition != null) unawaited(_nutrition!.refreshToday());
  }

  void _bindNutrition() {
    _nutrition?.dispose();
    _nutrition = null;
    final source = widget.nutritionDataSource;
    final account = widget.user.accountId;
    if (widget.user.isDemo ||
        source == null ||
        account == null ||
        source.ownerId != account) {
      return;
    }
    _nutrition = NutritionController(
      source: source,
      accountId: account,
      mealPlanPreferenceStorage: widget.mealPlanPreferenceStorage,
      clock: widget.clock,
    );
    unawaited(_nutrition!.initialize());
  }

  void _bindWorkoutSession() {
    _streakInFlight = null;
    _historyInFlight = null;
    _invalidateStreakPopup();
    _workoutSession?.dispose();
    _workoutSession = null;
    _overviewHistory.value = OverviewHistoryStatus.loading;
    final account = _streakAccount;
    if (account == null || _data.ownerId != account) {
      _overviewHistory.value = OverviewHistoryStatus.unavailable;
      return;
    }
    final session = WorkoutSessionController(
      accountId: account,
      dataSource: _data,
      storage: widget.workoutSessionStorage,
      monotonicNow: widget.workoutMonotonicNow,
      onStreakUpdated: () => unawaited(_loadStreak(afterCompletion: true)),
    );
    _workoutSession = session;
    unawaited(session.initialize());
    unawaited(_fetchWorkoutHistory(session).catchError((Object _) {}));
  }

  Future<void> _fetchWorkoutHistory(WorkoutSessionController session) {
    final pending = _historyInFlight;
    if (pending != null) return pending;
    late final Future<void> request;
    request =
        (() async {
          try {
            final rows = await session.fetchHistory();
            // Preserve the shared history's existing save/deletion race protection.
            if (mounted &&
                identical(_workoutSession, session) &&
                _data.ownerId == session.accountId &&
                !listEquals(rows, session.history.value)) {
              await session.fetchHistory();
            }
            if (mounted && identical(_workoutSession, session)) {
              _overviewHistory.value = session.accountAvailable
                  ? OverviewHistoryStatus.ready
                  : OverviewHistoryStatus.unavailable;
            }
          } catch (_) {
            if (mounted && identical(_workoutSession, session)) {
              _overviewHistory.value = OverviewHistoryStatus.unavailable;
            }
            rethrow;
          }
        })().whenComplete(() {
          if (identical(_historyInFlight, request)) _historyInFlight = null;
        });
    return _historyInFlight = request;
  }

  void _bindWorkoutStartPreference() {
    final account = _workoutSession?.accountId;
    _workoutStartPreference = account == null
        ? null
        : WorkoutStartPreference(
            accountId: account,
            storage: widget.workoutPreferenceStorage,
          );
  }

  Future<void> _logout() async {
    await _nutrition?.waitForIdle();
    await _workoutSession?.prepareLogout();
    if (mounted) {
      // The local account keeps this subtree while signed out; return to Home
      // before hiding it without resetting the controllers or their data.
      if (_data.isSessionLocal) selectTab(0);
      await widget.onLogout();
    }
  }

  Future<void> _confirmDemoReset() async {
    final reset = widget.onResetDemo;
    final source = widget.dataSource;
    if (reset == null || _demoResetConfirming || widget.demoResetting) return;
    _demoResetConfirming = true;
    try {
      final phase = _workoutSession?.phase;
      final unsaved = phase != null && phase != WorkoutSessionPhase.saved;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => DigiGymDialog.workoutConfirmation(
          title: 'Reset Demo?',
          content: Text(
            '${unsaved ? 'Your current workout will be discarded.\n\n' : ''}'
            'Restore the original profile, 12 workouts, schedule, groceries, '
            'and preferences. Appearance returns to Dark Mode.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('confirm-reset-demo'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Reset Demo'),
            ),
          ],
        ),
      );
      if (confirmed == true &&
          mounted &&
          identical(source, widget.dataSource)) {
        await reset();
      }
    } finally {
      _demoResetConfirming = false;
    }
  }

  void _openActivity(DateTime? day) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorkoutHistoryScreen(
          api: widget.api,
          dataSource: _data,
          session: _workoutSession,
          day: day,
        ),
      ),
    );
  }

  void _bindSchedule() {
    assert(
      widget.workoutSchedule == null ||
          widget.workoutSchedule!.accountId == widget.user.accountId,
    );
    _ownsSchedule = widget.workoutSchedule == null;
    _schedule =
        widget.workoutSchedule ??
        WorkoutScheduleController(
          accountId: widget.user.accountId,
          dataSource: _data,
          storage: widget.workoutScheduleStorage,
        );
    unawaited(_schedule.initialize());
    _schedule.addListener(_scheduleChanged);
    _bindActiveWorkoutPlans();
  }

  void _scheduleChanged() {
    _syncCustomChecklist();
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bindChecklist(
      force:
          oldWidget.workoutChecklistStorage != widget.workoutChecklistStorage,
    );
    if (widget.user.accountId != oldWidget.user.accountId ||
        widget.user.isDemo != oldWidget.user.isDemo ||
        widget.nutritionDataSource != oldWidget.nutritionDataSource ||
        widget.deviceProfile != oldWidget.deviceProfile) {
      _bindNutrition();
    }
    if (widget.observeNativeRegions != oldWidget.observeNativeRegions ||
        widget.deviceProfile != oldWidget.deviceProfile ||
        (widget.navigationRegions == null) !=
            (oldWidget.navigationRegions == null)) {
      unawaited(_duoRegionsSubscription?.cancel());
      _duoRegionsSubscription = null;
      _duoRegions = null;
      _observeDuoRegions();
    }
    final workoutSessionChanged =
        oldWidget.user.accountId != widget.user.accountId ||
        oldWidget.user.isDemo != widget.user.isDemo ||
        oldWidget.api != widget.api ||
        oldWidget.dataSource != widget.dataSource ||
        oldWidget.workoutSessionStorage != widget.workoutSessionStorage;
    if (workoutSessionChanged) {
      _bindWorkoutSession();
      _streakDays = null;
      _streakUnavailable = false;
      unawaited(_loadStreak());
    }
    if (workoutSessionChanged ||
        oldWidget.workoutPreferenceStorage != widget.workoutPreferenceStorage) {
      _bindWorkoutStartPreference();
    }
    if (oldWidget.user.accountId != widget.user.accountId ||
        oldWidget.api != widget.api ||
        oldWidget.dataSource != widget.dataSource ||
        oldWidget.workoutSchedule != widget.workoutSchedule ||
        oldWidget.workoutScheduleStorage != widget.workoutScheduleStorage ||
        (widget.user.accountId == null &&
            oldWidget.user.email != widget.user.email)) {
      _schedule.removeListener(_scheduleChanged);
      if (_ownsSchedule) _schedule.dispose();
      _bindSchedule();
      _focusSchedule = false;
    }
  }

  void _openSchedule() {
    unawaited(_schedule.reload());
    _refreshOverviewHistory();
    setState(() {
      selectedIndex = 1;
      _focusSchedule = true;
    });
  }

  void _openDay(WorkoutScheduleDay day) {
    final assigned = _schedule
        .week(user: widget.user, date: day.date)
        .firstWhere((entry) => entry.date == day.date);
    showWorkoutDay(context, assigned, onSetUp: _openSchedule);
  }

  @override
  void dispose() {
    _checklist?.dispose();
    _nutrition?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _releaseNutritionGoals();
    _recommendationPreferences?.dispose();
    unawaited(_duoRegionsSubscription?.cancel());
    _invalidateStreakPopup();
    _groceries?.dispose();
    _workoutSession?.dispose();
    _overviewHistory.dispose();
    _customPlans?.dispose();
    _schedule.removeListener(_scheduleChanged);
    _schedule.bindTodayWorkout(null);
    _todayWorkout?.dispose();
    if (_ownsSchedule) _schedule.dispose();
    super.dispose();
  }

  Future<void> selectTab(int index) async {
    if (_selectingTab) return;
    if (selectedIndex == 1 &&
        index != selectedIndex &&
        _workoutsKey.currentState is WorkoutNavigationGuard) {
      final guard = _workoutsKey.currentState as WorkoutNavigationGuard;
      _selectingTab = true;
      final allowed = await guard.canLeaveInlineEditor();
      _selectingTab = false;
      if (!mounted || !allowed) return;
    }
    unawaited(_checklist?.refreshDate());
    unawaited(_todayWorkout?.refreshDate());
    setState(() => selectedIndex = index);
    if (index == 0 || index == 1) {
      unawaited(_schedule.reload());
      unawaited(_checklist?.refreshDate(retry: true));
      unawaited(_workoutSession?.refreshRemote());
      _refreshOverviewHistory();
      unawaited(_loadStreak());
    }
    if (index == 2) unawaited(_nutrition?.refreshToday());
    if (index == 3) unawaited(_groceries?.refresh());
    if (index == 0) {
      unawaited(_loadStreak());
      _refreshOverview();
    }
  }

  Future<void> editProfile() async {
    final updatedUser = await Navigator.push<UserProfile>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(user: widget.user, api: widget.api),
      ),
    );
    if (mounted && updatedUser != null) widget.onUpdateProfile(updatedUser);
  }

  @override
  Widget build(BuildContext context) {
    _bindTodayWorkout();
    _bindActiveWorkoutPlans();
    // Also binds during hot reload, without requiring initState to run again.
    _bindNutritionGoals();
    _bindRecommendationPreferences();
    final calorieTarget = _nutritionGoals?.ready == true
        ? _nutritionGoals!.values.effectiveCalories(
            widget.user.estimatedCalories,
          )
        : widget.user.estimatedCalories;
    // Android can report a zero-sized view before its first surface is ready.
    if (MediaQuery.sizeOf(context).isEmpty) return const SizedBox.shrink();
    final account =
        widget.user.accountId ??
        'session:${widget.user.email.trim().toLowerCase()}';
    if (_groceries?.accountKey != account) {
      _groceries?.dispose();
      _groceries = GroceryListController(
        accountKey: account,
        storage:
            widget.groceryStorage ??
            (widget.user.accountId == null || widget.user.isDemo
                ? null
                : FlutterSecureKeyValueStorage(null)),
      );
      unawaited(_groceries!.initialize());
    }
    final meals = const MealRecommendationService().recommend(widget.user);
    // Grocery suggestions change only after an explicit Generate/Update action.
    final pages = [
      DashboardPage(
        checklist: _checklist,
        user: widget.user,
        calorieTarget: calorieTarget,
        nutrition: _nutrition,
        overviewHistory: _overviewHistory,
        motivationalMessage: widget.motivationalMessage,
        streakDays: _streakDays,
        streakUnavailable: _streakUnavailable,
        onViewStreak: _openWorkoutStreak,
        clock: widget.clock,
        onSelectTab: selectTab,
        onEditProfile: editProfile,
        workoutSchedule: _schedule,
        onSeeWeek: _openSchedule,
        onScheduleDay: _openDay,
        session: _workoutSession,
        startPreference: _workoutStartPreference,
        onActivitySelected: _openActivity,
        onViewActivity: () => _openActivity(null),
        onActivityDayChanged: () {
          if (mounted) setState(() {});
          _refreshOverview();
          if (_streakPopup != null) unawaited(_loadStreak());
        },
      ),
      WorkoutsScreen(
        key: _workoutsKey,
        customWorkoutStorage: widget.customWorkoutStorage,
        customPlans: _customPlans,
        checklist: _checklist,
        user: widget.user,
        api: widget.api,
        dataSource: _data,
        session: _workoutSession,
        startPreference: _workoutStartPreference,
        schedule: _schedule,
        clock: widget.clock,
        focusSchedule: _focusSchedule,
        onScheduleShown: () => _focusSchedule = false,
      ),
      MealPage(
        user: widget.user,
        calorieTarget: calorieTarget,
        nutritionGoals: _nutritionGoals?.ready == true
            ? _nutritionGoals!.values
            : null,
        recommendations: meals,
        nutrition: _nutrition,
        groceries: _groceries,
      ),
      GroceryScreen(
        controller: _groceries,
        user: widget.user,
        nutrition: _nutrition,
      ),
      ProfilePage(
        onCompactDetailChanged: (compact) {
          if (mounted && _profileCompactDetail != compact) {
            setState(() => _profileCompactDetail = compact);
          }
        },
        user: widget.user,
        avatarInitials: widget.avatarInitials,
        onLogout: _logout,
        onResetDemo: widget.onResetDemo == null ? null : _confirmDemoReset,
        demoResetting: widget.demoResetting,
        onUpdateProfile: widget.onUpdateProfile,
        api: widget.api,
        workoutStartPreference: _workoutStartPreference,
        nutritionGoalPreferences: _nutritionGoals,
      ),
    ];

    final base = Theme.of(context);
    final followsAppearance =
        selectedIndex == 0 || DigiGymScreenTheme.isLight(context);
    final theme = followsAppearance
        ? DigiGymDashboardTheme.resolve(base)
        : DigiGymDashboardTheme.dark(base);
    final contentTheme = DigiGymDashboardTheme.content(
      selectedIndex >= 2 ? DigiGymScreenTheme.lightControls(theme) : theme,
    );

    final viewport = MediaQuery.of(context);
    final nativeRegions = DuoLayout.regionsOf(context) ?? _duoRegions;
    final regions = widget.deviceProfile == DeviceLayoutProfile.iPhoneDuo
        ? widget.navigationRegions ?? nativeRegions
        : null;
    final androidWindow = base.platform == TargetPlatform.android
        ? DuoWindowGeometry.resolve(viewport, native: regions)
        : null;
    final pillFrame = base.platform == TargetPlatform.android
        ? androidWindow?.rail
        : regions?.pillFrame(viewport);
    final sideNavigation = pillFrame != null;
    final pose = androidWindow?.pose ?? regions?.pose;
    final expandedLandscape =
        pose == DuoPose.expandedLandscape &&
        (androidWindow == null || androidWindow.content.width >= 680) &&
        DuoLayout.isExpandedLandscapeSize(viewport.size);
    final landscapeLayout =
        (sideNavigation || androidWindow != null) &&
        (pose == DuoPose.expandedLandscape ||
            pose == DuoPose.closedLandscapeUpperLeft);
    // A tall keyboard can leave no room for the pill. Keep the verified
    // Profile workspace mounted so the focused field and its draft survive.
    final keepProfileWorkspace =
        selectedIndex == 4 &&
        !sideNavigation &&
        viewport.viewInsets.bottom > 0 &&
        expandedLandscape &&
        regions?.pillFrame(
              viewport.copyWith(
                viewInsets: viewport.viewInsets.copyWith(bottom: 0),
              ),
            ) !=
            null;
    final reserveSide = sideNavigation || keepProfileWorkspace;
    // Wait for the matching native frame during a live pose change instead
    // of flashing the bottom bar or painting a pill at the old coordinates.
    final awaitingGeometry =
        nativeRegions != null && regions?.matches(viewport) == false;
    final showBottomNavigation =
        androidWindow == null && !reserveSide && !awaitingGeometry;
    final profileDetail = selectedIndex == 4 && _profileCompactDetail;
    final page = RecommendationPreferencesScope(
      preferences: _recommendationPreferences,
      child: KeyedSubtree(
        key: _pageKey,
        child: Theme(data: contentTheme, child: pages[selectedIndex]),
      ),
    );
    final androidMedia = androidWindow == null
        ? null
        : DuoWindowGeometry.mediaForRegion(viewport, androidWindow.content);
    Widget navigation = FloatingBottomNavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: selectTab,
      vertical: sideNavigation,
    );
    if (_nutrition != null && selectedIndex == 2) {
      navigation = MealsTheme(child: navigation);
    }

    return Theme(
      data: theme,
      child: DigiGymAtmosphericBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: showBottomNavigation,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Keep page content in its native safe width while the pill
              // occupies the clear part of the system's side strip.
              if (androidWindow != null)
                Positioned.fromRect(
                  rect: androidWindow.content,
                  child: MediaQuery(
                    data: androidMedia!,
                    child: DuoLayout(
                      pose: pose,
                      sideNavigation: landscapeLayout,
                      expandedLandscape: expandedLandscape,
                      child: page,
                    ),
                  ),
                )
              else
                SafeArea(
                  left: reserveSide,
                  right: reserveSide,
                  top: false,
                  bottom: false,
                  child: DuoLayout(
                    pose: regions?.matches(viewport) == true ? pose : null,
                    navigationRegions: regions,
                    sideNavigation: landscapeLayout,
                    expandedLandscape:
                        expandedLandscape &&
                        (sideNavigation || keepProfileWorkspace),
                    child: DuoHeaderInset(child: page),
                  ),
                ),
              if (pillFrame != null && !profileDetail)
                Positioned.fromRect(rect: pillFrame, child: navigation),
            ],
          ),
          bottomNavigationBar: showBottomNavigation && !profileDetail
              ? navigation
              : null,
        ),
      ),
    );
  }
}
