import '../config/platform_features.dart';
import '../services/recommendation_preferences.dart';

import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart'
    show KeyValueStorage;
import 'package:flutter/foundation.dart' show listEquals;

import '../models/user_profile.dart';
import '../data/recommended_workout_routines.dart';
import '../services/local_workout_plans.dart';
import 'custom_workouts_workspace.dart';
import '../models/workout_plan.dart';
import '../models/workout_checklist.dart';
import '../models/daily_overview.dart';
import '../models/workout_record_details.dart';
import '../services/workout_checklist_controller.dart';
import '../services/digigym_api.dart';
import '../services/digigym_data_source.dart';
import '../services/serverpod_digigym_data_source.dart';
import '../services/workout_schedule_controller.dart';
import '../services/workout_scheduling.dart';
import '../services/workout_session_controller.dart';
import '../services/workout_start_preference.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_workout_theme.dart';
import '../widgets/workout_overview.dart';
import '../widgets/workout_completion_controls.dart';
import '../widgets/soft_glow_icon.dart';
import '../widgets/workout_set_progress.dart';
import '../theme/meals_theme.dart';
import '../widgets/workout_week_view.dart';
import '../widgets/workout_exercise_list.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../widgets/workout_glass_card.dart';
import '../widgets/recommended_workout_glass_card.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/duo_layout.dart';
import '../widgets/weekly_workout_schedule.dart';
import 'workout_exercises_screen.dart';
import 'workout_history_screen.dart';
import '../widgets/recommended_workout_plan_dialog.dart';
import '../widgets/recommended_workout_today_dialog.dart';

enum WorkoutView { myPlan, exercises, moreWorkouts, myWorkouts }

abstract interface class WorkoutNavigationGuard {
  Future<bool> canLeaveInlineEditor();
}

class WorkoutsScreen extends StatefulWidget {
  final UserProfile user;
  final KeyValueStorage? customWorkoutStorage;
  final LocalWorkoutPlans? customPlans;
  final DigiGymApi api;
  final DigiGymDataSource? dataSource;
  final WorkoutSessionController? session;
  final WorkoutChecklistController? checklist;
  final WorkoutStartPreference? startPreference;
  final WorkoutScheduleController? schedule;
  final DateTime Function()? clock;
  final bool focusSchedule;
  final VoidCallback? onScheduleShown;
  const WorkoutsScreen({
    super.key,
    required this.user,
    this.customWorkoutStorage,
    this.customPlans,
    this.api = digiGymApi,
    this.dataSource,
    this.session,
    this.checklist,
    this.startPreference,
    this.schedule,
    this.clock,
    this.focusSchedule = false,
    this.onScheduleShown,
  });
  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen>
    implements WorkoutNavigationGuard {
  WorkoutView _view = WorkoutView.myPlan;
  late final PageController _pages;
  WorkoutScheduleController? _owned;
  final _scheduleKey = GlobalKey();
  bool _restored = false;
  List<WorkoutView>? _visibleViews;
  bool _remappingViews = false;
  bool _foldedRecommendation = false;
  bool _userSwiping = false;
  int? _requestedPage;
  bool _wasModernDuo = false;
  LocalWorkoutPlans? _customPlans;
  bool _ownsCustomPlans = false;
  int _discovered = 0;
  final _customWorkspaceKey = GlobalKey<CustomWorkoutsWorkspaceState>();
  bool _navigationPending = false;
  // Folded workout details yield to their existing inline pane.
  Route<void>? _foldedExercisesRoute;
  final _exerciseExpansions = <Object, Set<int>>{};
  Set<int> _expansionFor(WorkoutPlan plan, DateTime? date) =>
      _exerciseExpansions.putIfAbsent((
        widget.user.accountId,
        date,
        workoutChecklistPlanId(plan),
      ), () => <int>{});
  @override
  Future<bool> canLeaveInlineEditor() async =>
      await _customWorkspaceKey.currentState?.leaveInlineEditor() ?? true;
  void _bindCustom() {
    final account = _hasWorkoutAccount ? widget.user.accountId : null;
    if (identical(_customPlans, widget.customPlans) && _customPlans != null) {
      _schedule.bindCustomPlans(_customPlans);
      return;
    }
    if (_customPlans?.accountId == account &&
        _ownsCustomPlans &&
        widget.customPlans == null) {
      return;
    }
    if (_ownsCustomPlans) _customPlans?.dispose();
    _ownsCustomPlans = widget.customPlans == null;
    _customPlans =
        widget.customPlans ??
        (account == null
            ? null
            : LocalWorkoutPlans(
                accountId: account,
                storage: widget.customWorkoutStorage,
              ));
    _schedule.bindCustomPlans(_customPlans);
    if (_customPlans != null) unawaited(_customPlans!.initialize());
  }

  DateTime? _selectedDate;
  DateTime? _selectionToday;
  // Enabled by the shared current-workout injection. Legacy/demo clients
  // retain their current recommendation path.
  bool get _syncAssignment => widget.checklist != null;
  DateTime get _today => DateUtils.dateOnly(
    (widget.clock ?? widget.checklist?.clock ?? DateTime.now)().toLocal(),
  );
  WorkoutScheduleController get _schedule => widget.schedule ?? _owned!;
  DigiGymDataSource get _data =>
      widget.dataSource ?? ServerpodDigiGymDataSource(api: widget.api);
  Object get _storageKey =>
      ('workout-view', widget.user.accountId ?? widget.user.email);

  void _bind() {
    if (widget.schedule != null) {
      _owned?.dispose();
      _owned = null;
      return;
    }
    if (_owned == null || _owned!.accountId != widget.user.accountId) {
      _owned?.dispose();
      _owned = WorkoutScheduleController(
        accountId: widget.user.accountId,
        dataSource: _data,
      );
      unawaited(_owned!.initialize());
    }
  }

  @override
  void initState() {
    super.initState();
    _bind();
    _bindCustom();
    // Owned controllers already initialize in _bind. Refresh a shared controller
    // after mounting, so an unavailable account cannot notify Home during build.
    final schedule = widget.schedule;
    if (schedule == null) return;
    final accountKey = _storageKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _storageKey != accountKey ||
          !identical(widget.schedule, schedule) ||
          schedule.accountId != widget.user.accountId) {
        return;
      }
      unawaited(schedule.reload());
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    if (_ownsCustomPlans) _customPlans?.dispose();
    _owned?.dispose();
    super.dispose();
  }

  WorkoutView _savedView() {
    final stored = PageStorage.maybeOf(context)
        ?.readState(context, identifier: _storageKey);
    final view = widget.focusSchedule
        ? WorkoutView.myPlan
        : stored is WorkoutView
        ? stored
        : WorkoutView.myPlan;
    return (_syncAssignment && view == WorkoutView.exercises) ||
            !_views.contains(view)
        ? WorkoutView.myPlan
        : view;
  }

  void _focusSchedule() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _scheduleKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(target, alignment: 0);
      widget.onScheduleShown?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final modern =
        Theme.of(context).platform == TargetPlatform.iOS &&
        DuoLayout.hasExpandedLandscape(context);
    final foldedRoute = _foldedExercisesRoute;
    if (modern && foldedRoute != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !DuoLayout.hasExpandedLandscape(context) ||
            !identical(_foldedExercisesRoute, foldedRoute)) {
          return;
        }
        _foldedExercisesRoute = null;
        final navigator = foldedRoute.navigator;
        if (navigator == null || !foldedRoute.isActive) return;
        // A posture change updates presentation, like Settings; it is not Back.
        navigator.removeRoute(foldedRoute);
      });
    }
    if (_restored &&
        modern &&
        !_wasModernDuo &&
        _view == WorkoutView.exercises) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(0);
      });
    }
    _wasModernDuo = modern;
    final visible = _views;
    final previous = _visibleViews;
    _visibleViews = visible;
    if (_restored && previous != null && !listEquals(previous, visible)) {
      if (!visible.contains(_view)) _view = WorkoutView.myPlan;
      _remappingViews = true;
      _requestedPage = null;
      _userSwiping = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_pages.hasClients) _pages.jumpToPage(_pageIndex(_view));
        _remappingViews = false;
        PageStorage.maybeOf(context)
            ?.writeState(context, _view, identifier: _storageKey);
        if (!_showRecommendations && _foldedRecommendation) {
          final route = _foldedExercisesRoute;
          _foldedExercisesRoute = null;
          _foldedRecommendation = false;
          if (route?.isActive == true) route!.navigator?.removeRoute(route);
        }
      });
    }
    if (_restored) return;
    _restored = true;
    _view = _savedView();
    _pages = PageController(initialPage: _pageIndex(_view), keepPage: false);
    if (widget.focusSchedule) _focusSchedule();
  }

  @override
  void didUpdateWidget(WorkoutsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api ||
        oldWidget.dataSource != widget.dataSource) {
      _owned?.dispose();
      _owned = null;
    }
    _bind();
    _bindCustom();
    final accountChanged =
        oldWidget.user.accountId != widget.user.accountId ||
        oldWidget.user.email != widget.user.email;
    final focusChanged = widget.focusSchedule && !oldWidget.focusSchedule;
    if (accountChanged || focusChanged) {
      _selectedDate = null;
      _selectionToday = null;
      _view = _savedView();
      if (_pages.hasClients) _showView(_view);
      if (widget.focusSchedule) _focusSchedule();
    }
  }

  bool get _showRecommendations =>
      RecommendationPreferencesScope.workoutsVisible(context);
  bool get _nativeDuoTabs => DigiGymFeatures.currentWorkflows(context);
  List<WorkoutView> get _views => [
    WorkoutView.myPlan,
    if (!_syncAssignment) WorkoutView.exercises,
    if (_showRecommendations) WorkoutView.moreWorkouts,
    WorkoutView.myWorkouts,
  ];
  int _pageIndex(WorkoutView view) =>
      _views.indexOf(view).clamp(0, _views.length - 1);
  Future<void> _showView(WorkoutView view) async {
    if (!_views.contains(view)) return;
    if (view != _view &&
        _view == WorkoutView.myWorkouts &&
        !await canLeaveInlineEditor()) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || _navigationPending) return;
    _requestedPage = _pageIndex(view);
    if (_pages.hasClients) {
      _pages.animateToPage(
        _requestedPage!,
        duration: Duration(milliseconds: _nativeDuoTabs ? 300 : 250),
        curve: _nativeDuoTabs ? Curves.ease : Curves.easeOut,
      );
    }
  }

  void _pageChanged(int index) {
    if (_remappingViews || index < 0 || index >= _views.length) return;
    // Scrollable.ensureVisible in a nested right-hand pane can request an
    // unrelated horizontal offset. Only a tab tap or user swipe changes tabs.
    if (_syncAssignment &&
        !_userSwiping &&
        _requestedPage == null &&
        _views[index] != _view) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(_pageIndex(_view));
      });
      return;
    }
    final view = _views[index];
    if (_view == view) return;
    if (_navigationPending) return;
    if (_view == WorkoutView.myWorkouts &&
        _customWorkspaceKey.currentState?.hasInlineEditor == true) {
      _navigationPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        _pages.jumpToPage(_pageIndex(_view));
        final allowed = await canLeaveInlineEditor();
        _navigationPending = false;
        if (mounted && allowed) {
          _requestedPage = index;
          _pages.jumpToPage(index);
        }
      });
      return;
    }
    setState(() => _view = view);
    if (view == WorkoutView.myPlan || view == WorkoutView.myWorkouts) {
      unawaited(_schedule.reload());
    }
    PageStorage.maybeOf(context)
        ?.writeState(context, view, identifier: _storageKey);
  }

  bool get _hasWorkoutAccount => _data.ownsProfile(widget.user);

  void _openHistory() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorkoutHistoryScreen(
          api: widget.api,
          dataSource: _data,
          session: widget.session,
        ),
      ),
    );
  }

  bool _canCompleteRecovery(WorkoutPlan plan) =>
      plan.isRecovery &&
      plan.customPlanId == null &&
      DigiGymFeatures.currentWorkflows(context) &&
      widget.checklist != null &&
      _hasWorkoutAccount;

  bool _canExecuteDay(DateTime date, WorkoutPlan plan) =>
      (!_syncAssignment
          ? !_schedule.usingCustomPlan
          : plan.customPlanId == null) &&
      _canTrackDay(date, plan);

  bool _canTrackDay(DateTime date, WorkoutPlan plan) {
    if (!_syncAssignment) return true;
    if (date != _today ||
        _schedule.assignmentLoading ||
        _schedule.todayWorkout?.saving == true ||
        !_schedule.configured ||
        (plan.isRecovery && !_canCompleteRecovery(plan))) {
      return false;
    }
    final current = _schedule
        .week(user: widget.user, date: date)
        .firstWhere((day) => day.date == date);
    return current.isWorkout &&
        current.plan != null &&
        workoutChecklistPlanId(current.plan!) == workoutChecklistPlanId(plan);
  }

  String _dayLabel(DateTime date) {
    const names = [
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    return date == _today
        ? "Today's Workout"
        : "${names[date.weekday % 7]}'s Workout · ${date.month}/${date.day}";
  }

  Widget _assignmentMessage(
    BuildContext context,
    AssignedWorkoutDay day, {
    Widget? header,
  }) {
    if (header != null &&
        DigiGymFeatures.compactPresentation(context) &&
        day.configured &&
        !day.isWorkout) {
      return RecommendedWorkoutGlassCard(
        key: const ValueKey('workout-assignment-message'),
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (MediaQuery.sizeOf(context).height * .36).clamp(
              220,
              280,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const _DuoRestMessage(inCard: true),
              const WorkoutSetProgress(status: 'Rest Day', showLabel: false),
            ],
          ),
        ),
      );
    }
    return RecommendedWorkoutGlassCard(
      key: const ValueKey('workout-assignment-message'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[header, const SizedBox(height: 12)],
          if (header == null)
            Text(
              _dayLabel(day.date),
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(letterSpacing: 1.1),
            ),
          const SizedBox(height: 16),
          Text(
            _schedule.assignmentLoading
                ? 'Loading schedule…'
                : !day.configured
                ? 'Schedule not configured'
                : !day.isWorkout
                ? Theme.of(context).platform == TargetPlatform.iOS &&
                          DuoLayout.hasExpandedLandscape(context)
                      ? 'No Workout Scheduled'
                      : 'Rest Day'
                : 'No workout fits your available time',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (day.configured && !day.isWorkout) ...[
            const SizedBox(height: 20),
            const WorkoutSetProgress(status: 'Rest Day'),
          ],
        ],
      ),
    );
  }

  bool? _addingRecommendation;
  bool get _canAddRecommendation =>
      DigiGymFeatures.currentWorkflows(context) &&
      _customPlans != null &&
      _hasWorkoutAccount;

  Future<void> _addRecommendation(WorkoutPlan plan) async {
    if (_addingRecommendation == true || !_canAddRecommendation) return;
    final store = _customPlans!;
    final account = widget.user.accountId;
    bool canSave() =>
        mounted &&
        widget.user.accountId == account &&
        store.accountId == account &&
        identical(_customPlans, store) &&
        _hasWorkoutAccount;
    _addingRecommendation = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => RecommendedWorkoutPlanDialog(
          store: store,
          routine: plan,
          canSave: canSave,
        ),
      );
    } finally {
      _addingRecommendation = false;
    }
  }

  bool? _choosingToday;
  Future<void> _doToday(WorkoutPlan plan) async {
    final source = _schedule.todayWorkout;
    final session = widget.session;
    if (_choosingToday == true ||
        !_canAddRecommendation ||
        source == null ||
        session == null ||
        !_syncAssignment) {
      return;
    }
    final owner = widget.user.accountId;
    final schedule = _schedule;
    _choosingToday = true;
    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => RecommendedWorkoutTodayDialog(
          source: source,
          schedule: schedule,
          session: session,
          user: widget.user,
          routine: plan,
          canAssign: () =>
              mounted &&
              widget.user.accountId == owner &&
              source.accountId == owner &&
              identical(_schedule, schedule) &&
              identical(schedule.todayWorkout, source) &&
              identical(widget.session, session) &&
              _hasWorkoutAccount,
        ),
      );
      if (mounted && saved == true) setState(() => _selectedDate = _today);
    } finally {
      _choosingToday = false;
    }
  }

  void _openExercises(
    WorkoutPlan plan, {
    bool offersWalkthrough = false,
    AssignedWorkoutDay? day,
    int? recommendationIndex,
  }) {
    if (plan.exercises.isEmpty) return;
    final recommendation =
        recommendationIndex != null &&
        _view == WorkoutView.moreWorkouts &&
        DigiGymFeatures.currentWorkflows(context);
    final duoRecommendation =
        recommendation &&
        Theme.of(context).platform == TargetPlatform.iOS &&
        DuoLayout.poseOf(context) != null;
    final foldedAssignment =
        _syncAssignment &&
        day != null &&
        _view == WorkoutView.myPlan &&
        DigiGymFeatures.compactPresentation(context);
    final foldedDetail =
        foldedAssignment ||
        (recommendation && DigiGymFeatures.compactPresentation(context));
    if (foldedDetail && _foldedExercisesRoute?.isActive == true) return;
    if (duoRecommendation) {
      setState(() => _discovered = recommendationIndex);
      if (DuoLayout.hasExpandedLandscape(context)) return;
    }
    final account = widget.user.accountId;
    final checklist = widget.checklist;
    bool canRecord() =>
        mounted &&
        widget.user.accountId == account &&
        identical(widget.checklist, checklist) &&
        (day == null || _canTrackDay(day.date, plan));
    final route = MaterialPageRoute<void>(
      builder: (_) => WorkoutExercisesScreen(
        plan: plan,
        offersWalkthrough: offersWalkthrough,
        allowRecoveryCompletion: day != null && _canCompleteRecovery(plan),
        onAddToPlan: recommendation && _canAddRecommendation
            ? () => _addRecommendation(plan)
            : null,
        onDoToday:
            recommendation &&
                _canAddRecommendation &&
                _schedule.todayWorkout != null &&
                widget.session != null &&
                _syncAssignment
            ? () => _doToday(plan)
            : null,
        session:
            _hasWorkoutAccount &&
                canRecord() &&
                (!_syncAssignment || day != null) &&
                (day == null
                    ? !_schedule.usingCustomPlan
                    : _canExecuteDay(day.date, plan))
            ? widget.session
            : null,
        checklist: canRecord() && day != null ? widget.checklist : null,
        prescriptionChips: _syncAssignment,
        canRecord: day == null && _syncAssignment
            ? () => false
            : day == null
            ? null
            : canRecord,
        assignmentChanges: day == null
            ? null
            : Listenable.merge([_schedule, ?widget.checklist]),
        assignmentLabel: day == null ? null : _dayLabel(day.date),
        expandedExercises: foldedDetail ? _expansionFor(plan, day?.date) : null,
      ),
    );
    if (foldedDetail) {
      _foldedExercisesRoute = route;
      _foldedRecommendation = duoRecommendation;
    }
    Navigator.of(context).push<void>(route).whenComplete(() {
      if (identical(_foldedExercisesRoute, route)) {
        _foldedExercisesRoute = null;
        _foldedRecommendation = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) => !_syncAssignment
      ? _build(context)
      : ListenableBuilder(
          listenable: Listenable.merge([
            _schedule,
            ?widget.session,
            ?widget.session?.history,
            ?widget.checklist,
          ]),
          builder: (context, _) => _build(context),
        );

  Widget _build(BuildContext context) {
    _bindCustom();
    if (widget.checklist != null) {
      widget.checklist!.registerCustomPlans(
        widget.checklist!.accountId,
        _schedule
            .week(user: widget.user, date: _today)
            .where((day) => day.date == _today)
            .map((day) => day.plan)
            .whereType<WorkoutPlan>(),
      );
    }
    if (widget.checklist != null) {
      final assigned = _schedule
          .week(user: widget.user, date: _today)
          .firstWhere((day) => day.date == _today);
      widget.checklist!.registerTodayOverride(
        widget.checklist!.accountId,
        assigned.isTodayOverride ? assigned.plan : null,
      );
    }
    final modernDuo =
        Theme.of(context).platform == TargetPlatform.iOS &&
        DuoLayout.hasExpandedLandscape(context);
    final primary = WorkoutPlan.forUser(widget.user);
    if (_selectionToday != _today) {
      _selectionToday = _today;
      _selectedDate = null;
    }
    final assignment = _syncAssignment
        ? _schedule
              .week(user: widget.user, date: _today)
              .firstWhere((day) => day.date == (_selectedDate ?? _today))
        : null;
    final plan = assignment?.plan ?? primary;
    final hasPrescription = !_syncAssignment || assignment?.plan != null;
    final canExecute =
        assignment == null ||
        (hasPrescription && _canTrackDay(assignment.date, plan));
    final session = widget.session;
    final active =
        session != null &&
        (session.isDetailed ||
            session.streakPending ||
            (session.phase != null &&
                session.phase != WorkoutSessionPhase.saved));
    final matchesSnapshot =
        session != null &&
        !session.isDetailed &&
        session.title == plan.title &&
        session.planned.inSeconds == plan.estimatedSeconds &&
        listEquals(session.exercises, WorkoutRecordDetails.snapshot(plan));
    final matchesActive = !active || matchesSnapshot;
    final useSession =
        !_syncAssignment ||
        (canExecute && plan.customPlanId == null && matchesActive);
    // Discovery is separate from assignment: the scheduler/checklist retain
    // their original four routines. Android keeps its existing presentation.
    final catalogDiscovery =
        _syncAssignment && DigiGymFeatures.currentWorkflows(context);
    final alternatives = catalogDiscovery
        ? recommendedWorkoutSelections(widget.user)
        : WorkoutPlan.alternativesForUser(widget.user);
    final base = Theme.of(context);
    final theme = DigiGymWorkoutTheme.apply(base);
    final nativeDuo = DigiGymFeatures.currentWorkflows(context);
    // Keep the approved initial spacing inside each scroll viewport, as the
    // Food Diary does, instead of leaving a stationary gap beneath the tabs.
    final scrollTopInset = nativeDuo && (modernDuo || _syncAssignment)
        ? 12.0
        : 0.0;
    final alignLandscape =
        nativeDuo &&
        DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
        DuoLayout.regionsOf(context)?.display == DuoDisplay.inner;
    final inlineDatePreview =
        alignLandscape && assignment != null && assignment.date != _today;
    final alignFoldedPortrait =
        nativeDuo && DigiGymFeatures.compactPresentation(context);
    final recommendedTitleStyle = theme.textTheme.titleLarge?.copyWith(
      fontFamily: DigiGymDashboardTheme.textFont,
      fontWeight: FontWeight.w600,
    );
    const gutter = 20.0;
    double foldedContentTop(double width) {
      final title = TextPainter(
        text: TextSpan(
          text: 'Recommended Workouts',
          style: recommendedTitleStyle,
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: math.max(0, width - 2 * gutter));
      // Match the text's natural start inside Recommended's existing title row.
      final leading = math.max(
        0.0,
        (kMinInteractiveDimension - title.height) / 2,
      );
      title.dispose();
      return scrollTopInset + leading;
    }

    Widget recommendedHeading() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Recommended Workouts',
              key: const ValueKey('recommended-workouts-heading'),
              style: recommendedTitleStyle,
            ),
          ),
        ),
        Text(
          'Explore routines for different goals and fitness levels.',
          key: const ValueKey('recommended-workouts-subtitle'),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontFamily: DigiGymDashboardTheme.textFont,
            fontWeight: FontWeight.w400,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
    final historyWidth = _hasWorkoutAccount
        ? (MediaQuery.textScalerOf(context).scale(46) + 24).clamp(
            64.0,
            (MediaQuery.sizeOf(context).width * .44).clamp(64.0, 200.0),
          )
        : null;
    final level = Text(
      '${widget.user.fitnessLevel} Plan',
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: theme.brightness == Brightness.light
            ? widget.user.fitnessLevel.trim().toLowerCase() == 'intermediate'
                  ? DigiGymWorkoutTheme.intermediatePlanAccent
                  : theme.colorScheme.onSurfaceVariant
            : DigiGymFitnessLevelColors.forLevel(widget.user.fitnessLevel),
      ),
    );
    final duoLandscape = DuoLayout.hasSideNavigation(context);
    Widget heading(String text) => Text(
      text,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    );
    Widget noTime() => WorkoutOverview(plan: plan, onViewExercises: () {});
    final expandedDuo = DuoLayout.hasExpandedLandscape(context);
    final timingNotice = Text(
      'Estimated time includes warm-up, cool-down, and rests. Actual time may vary.',
      key: const ValueKey('workout-timing-notice'),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!modernDuo && !_syncAssignment) ...[
          if (historyWidth == null)
            level
          else
            Row(
              children: [
                Expanded(child: level),
                SizedBox(
                  width: historyWidth,
                  child: Tooltip(
                    message: 'Workout History',
                    child: TextButton(
                      key: const ValueKey('open-workout-history'),
                      onPressed: _openHistory,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('History'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          if (_customPlans != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('compact-my-workouts'),
                onPressed: () => _showView(WorkoutView.myWorkouts),
                icon: const Icon(Icons.event_note_outlined),
                label: const Text('My Workouts'),
              ),
            ),
          SizedBox(height: expandedDuo ? 6 : 18),
          Align(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: expandedDuo
                    ? math.max(
                        460.0,
                        MediaQuery.textScalerOf(context).scale(12) * 25,
                      )
                    : double.infinity,
              ),
              child: _WorkoutSegments(
                key: const ValueKey('workout-segments'),
                selected: _view,
                onSelected: (view) => _showView(view),
              ),
            ),
          ),
        ],
        if (modernDuo || _syncAssignment)
          _DuoWorkoutTabs(
            key: ValueKey(('workout-tabs', _showRecommendations)),
            showRecommendations: _showRecommendations,
            pages: nativeDuo && _syncAssignment ? _pages : null,
            compact: !modernDuo,
            selected: _view,
            onSelected: (view) => _showView(view),
          ),
        SizedBox(
          height: scrollTopInset > 0
              ? 0
              : modernDuo || _syncAssignment
              ? 12
              : expandedDuo
              ? 24
              : 20,
        ),
      ],
    );
    const scheduleMin = 310.0;
    final overviewMin = _syncAssignment
        ? 320.0
        : math.max(380.0, WorkoutOverview.minimumCountdownCardWidth(context));
    final account = widget.user.accountId ?? widget.user.email;
    final cardHeader = modernDuo || _syncAssignment
        ? Row(
            children: [
              Expanded(
                child: Text(
                  assignment == null
                      ? "Today's Workout"
                      : _dayLabel(assignment.date),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_hasWorkoutAccount)
                TextButton.icon(
                  key: const ValueKey('open-workout-history'),
                  onPressed: _openHistory,
                  icon: const Icon(Icons.history, size: 20),
                  label: const Text('History'),
                ),
            ],
          )
        : null;
    final recoveryReceipt =
        DigiGymFeatures.currentWorkflows(context) && plan.isRecovery
        ? DailyOverviewData.recoveryReceipt(
            accountId:
                widget.session?.accountAvailable == true &&
                    widget.session?.accountId == widget.user.accountId
                ? widget.user.accountId
                : null,
            plan: plan,
            date: assignment?.date ?? _today,
            history: widget.session?.history.value ?? const [],
          )
        : null;
    final recommended = !hasPrescription
        ? _assignmentMessage(context, assignment!, header: cardHeader)
        : WorkoutOverview(
            displayTitle:
                DigiGymFeatures.currentWorkflows(context) && _syncAssignment
                ? (assignment?.workoutTitle ??
                      (plan.customPlanId == null
                          ? plan.title
                          : 'Custom Workout'))
                : null,
            header: cardHeader,
            progress: _syncAssignment
                ? WorkoutSetProgress(
                    plan: plan,
                    recoveryCompleted:
                        DigiGymFeatures.currentWorkflows(context) &&
                            plan.isRecovery
                        ? recoveryReceipt != null
                        : null,
                    checklist: assignment?.date == _today
                        ? widget.checklist
                        : null,
                  )
                : null,
            showPrimaryAction: !_syncAssignment || !modernDuo,
            primaryActionLabel: canExecute && !plan.isRecovery
                ? 'Start Workout'
                : 'View Plan',
            showTimer: !_syncAssignment,
            showSessionControls: !_syncAssignment,
            showAssignmentLabel: cardHeader == null,
            plan: plan,
            session: useSession ? widget.session : null,
            showSavedStatus: !_syncAssignment || matchesSnapshot,
            assignmentLabel: assignment == null
                ? null
                : _dayLabel(assignment.date),
            previewNotice:
                _syncAssignment && !modernDuo && !plan.isRecovery && !canExecute
                ? 'Preview only'
                : null,
            canStartPlan: assignment == null
                ? null
                : () => mounted && _canExecuteDay(assignment.date, plan),
            startPreference: widget.startPreference,
            beforeStart: widget.checklist == null
                ? null
                : () async {
                    final c = widget.checklist!;
                    final saved =
                        widget.session?.history.value.any(
                          (row) =>
                              row.authUserId.toString() == c.accountId &&
                              (row.id ?? 0) > 0 &&
                              row.workoutName == plan.title &&
                              workoutLocalDate(row.completedAt) == c.today &&
                              (DailyOverviewData.isLegacyLog(row) ||
                                  (row.outcome?.name == 'completedAsPlanned' &&
                                      row.planCompletionEligible != false)),
                        ) ??
                        false;
                    return c.beginWorkout(plan, savedLog: saved);
                  },
            onViewExercises: () =>
                _openExercises(plan, offersWalkthrough: true, day: assignment),
          );
    final overview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        recommended,
        if (_syncAssignment && active && !useSession) ...[
          const SizedBox(height: 12),
          WorkoutRetainedSession(session: session, showTimer: !_syncAssignment),
        ],
      ],
    );
    final week = WorkoutWeekView(
      key: _scheduleKey,
      user: widget.user,
      controller: _schedule,
      homeStyle: _syncAssignment,
      onManagePlan: () => _showView(WorkoutView.myWorkouts),
      clock: widget.clock,
      selectedDate: _syncAssignment ? (_selectedDate ?? _today) : null,
      showDayHint: !_syncAssignment && !duoLandscape,
      showDayPopup: !_syncAssignment,
      onDaySelected: !_syncAssignment
          ? null
          : (day) => setState(() => _selectedDate = day.date),
      onViewWorkout: !_syncAssignment
          ? null
          : (day) {
              if (day.plan != null) {
                _openExercises(day.plan!, offersWalkthrough: true, day: day);
              }
            },
    );
    final planner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        week,
        if (hasPrescription && plan.exercises.isNotEmpty) ...[
          SizedBox(height: duoLandscape ? 16 : 20),
          if (duoLandscape)
            Text(
              _syncAssignment ? 'Exercise Preview' : 'Exercise preview',
              style: WeeklyWorkoutSchedule.headingStyle(theme),
            )
          else
            heading(_syncAssignment ? 'Exercise Preview' : 'Exercise preview'),
          const SizedBox(height: 12),
          WorkoutExerciseList(
            key: _syncAssignment
                ? ValueKey(('preview', workoutChecklistPlanId(plan)))
                : null,
            plan: plan,
            limit: 3,
            prescriptionChips: _syncAssignment,
          ),
        ] else if (_syncAssignment) ...[
          const SizedBox(height: 20),
          heading('Exercise Preview'),
          const SizedBox(height: 12),
          Text(
            assignment!.configured && !assignment.isWorkout
                ? 'No exercises assigned for this rest day.'
                : 'No assigned exercises are available.',
          ),
        ],
        if (expandedDuo) timingNotice,
      ],
    );

    Widget pane(
      String name,
      Widget content, {
      String? headingText,
      TextStyle? headingStyle,
      bool centeredHeading = false,
    }) => LayoutBuilder(
      builder: (context, constraints) {
        // My Plans uses a 20-point list inset. Centered heading rows retain the
        // Meals presentation while their text baselines align with that reference.
        var top = alignLandscape ? 20.0 : 8.0;
        if (alignLandscape && headingText != null) {
          TextPainter measure(String text, TextStyle? style) => TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: constraints.maxWidth);
          final reference = measure(
            'My Workout Plans',
            theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          );
          final title = measure(headingText, headingStyle);
          final leading = centeredHeading
              ? math.max(0.0, (kMinInteractiveDimension - title.height) / 2)
              : 0.0;
          top = math.max(
            0.0,
            top +
                reference.computeDistanceToActualBaseline(
                  TextBaseline.alphabetic,
                ) -
                title.computeDistanceToActualBaseline(TextBaseline.alphabetic) -
                leading,
          );
          reference.dispose();
          title.dispose();
        }
        return SingleChildScrollView(
          key: PageStorageKey(('duo-workout-plan', account, name)),
          primary: false,
          // Each native pane clips at the tab divider, including during drags.
          clipBehavior: nativeDuo ? Clip.hardEdge : Clip.none,
          padding: EdgeInsets.only(
            top: top + scrollTopInset,
            bottom: gutter + MediaQuery.paddingOf(context).bottom,
          ),
          child: content,
        );
      },
    );

    Widget planColumns({bool independent = false}) => DuoColumns(
      firstMin: overviewMin,
      secondMin: scheduleMin,
      firstFraction: .55,
      first: independent ? pane('overview', overview) : overview,
      second: independent ? pane('schedule', planner) : planner,
    );

    Widget section(
      WorkoutView view, {
      double? compactTopPadding,
    }) => switch (view) {
      WorkoutView.myWorkouts =>
        _customPlans == null
            ? const Text('Sign in to create local workout plans.')
            : CustomWorkoutsWorkspace(
                key: _customWorkspaceKey,
                store: _customPlans!,
                user: widget.user,
                recommendedDays: _schedule.workoutDays,
                schedule: _schedule,
                scrollTopInset: scrollTopInset,
                compactTopPadding: compactTopPadding,
              ),
      WorkoutView.myPlan => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_syncAssignment) ...[
            overview,
            const SizedBox(height: 16),
            week,
            if (theme.platform == TargetPlatform.iOS &&
                !expandedDuo &&
                !DuoLayout.usesCompactTitles(context) &&
                assignment?.configured == true &&
                assignment?.isWorkout == false) ...[
              const SizedBox(height: 24),
              const _DuoRestMessage(),
            ],
          ] else
            planColumns(),
          if (!_syncAssignment && !expandedDuo) ...[
            const SizedBox(height: 12),
            timingNotice,
          ],
        ],
      ),
      WorkoutView.exercises =>
        !hasPrescription
            ? _syncAssignment
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading('Exercises'),
                        const SizedBox(height: 12),
                        Text(
                          assignment!.configured && !assignment.isWorkout
                              ? 'No exercises assigned for this rest day.'
                              : 'No assigned exercises are available.',
                        ),
                      ],
                    )
                  : _assignmentMessage(context, assignment!)
            : plan.exercises.isEmpty
            ? noTime()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_syncAssignment) ...[
                    heading(plan.title),
                    const SizedBox(height: 8),
                    Text(
                      '${plan.exercises.length} exercises · Estimated ${plan.durationMinutes} min',
                    ),
                    const SizedBox(height: 16),
                  ] else if (!canExecute && !alignLandscape) ...[
                    Text(
                      plan.isRecovery
                          ? 'Recovery Day · Preview only'
                          : '${_dayLabel(assignment.date)} · Preview only',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                  ],
                  WorkoutExerciseList(
                    key: _syncAssignment
                        ? ValueKey((
                            'full',
                            assignment!.date,
                            workoutChecklistPlanId(plan),
                          ))
                        : null,
                    plan: plan,
                    checklist: canExecute ? widget.checklist : null,
                    prescriptionChips: _syncAssignment,
                    concise: _syncAssignment,
                    headerLeading: inlineDatePreview
                        ? Text(
                            'Preview',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: theme.textTheme.labelLarge?.fontSize,
                              fontWeight: FontWeight.w400,
                            ),
                          )
                        : null,
                    headerBottomSpacing: inlineDatePreview ? 4 : 8,
                    canRecord: assignment == null
                        ? null
                        : () => _canTrackDay(assignment.date, plan),
                    history: widget.session?.history,
                    expandedExercises:
                        _syncAssignment &&
                            DigiGymFeatures.currentWorkflows(context)
                        ? _expansionFor(plan, assignment!.date)
                        : null,
                  ),
                  if (_syncAssignment &&
                      canExecute &&
                      useSession &&
                      widget.session != null &&
                      (!plan.isRecovery || _canCompleteRecovery(plan))) ...[
                    const SizedBox(height: 16),
                    WorkoutCompletionControls(
                      plan: plan,
                      allowRecoveryCompletion: _canCompleteRecovery(plan),
                      session: widget.session!,
                      checklist: widget.checklist,
                      date: assignment!.date,
                      canRecord: () =>
                          mounted && _canExecuteDay(assignment.date, plan),
                    ),
                  ],
                  if (_syncAssignment &&
                      canExecute &&
                      plan.customPlanId != null &&
                      widget.checklist != null) ...[
                    const SizedBox(height: 16),
                    LocalWorkoutCompletionControls(
                      plan: plan,
                      checklist: widget.checklist!,
                      date: assignment!.date,
                      canComplete: () =>
                          mounted && _canTrackDay(assignment.date, plan),
                    ),
                  ],
                ],
              ),
      WorkoutView.moreWorkouts => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (nativeDuo)
            recommendedHeading()
          else ...[
            heading(
              _syncAssignment
                  ? (DigiGymFeatures.currentWorkflows(context)
                        ? 'Recommended'
                        : 'Discover')
                  : 'More workouts for you',
            ),
            const SizedBox(height: 16),
          ],
          if (alternatives.isEmpty) noTime(),
          for (var i = 0; i < alternatives.length; i++)
            WorkoutGlassCard(
              key: ValueKey('workout-library-plan-$i'),
              margin: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    alternatives[i].title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: [
                      for (final (number, unit) in [
                        ('${alternatives[i].durationMinutes}', 'min'),
                        (
                          '${alternatives[i].exercises.length}',
                          alternatives[i].exercises.length == 1
                              ? 'exercise'
                              : 'exercises',
                        ),
                      ])
                        MealMacroChip(
                          label: number,
                          value: unit,
                          labelColor: DigiGymDashboardTheme.primaryTextOf(
                            context,
                          ),
                          labelWeight: FontWeight.w600,
                          valueWeight: FontWeight.w400,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(alternatives[i].description),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    key: ValueKey('workout-library-exercises-$i'),
                    onPressed: () =>
                        _openExercises(alternatives[i], recommendationIndex: i),
                    child: const Text('View Workout'),
                  ),
                ],
              ),
            ),
        ],
      ),
    };
    Widget singleColumnPage(BuildContext context, WorkoutView view) =>
        LayoutBuilder(
          builder: (context, constraints) => ListView(
            key: PageStorageKey(('workout-scroll', account, view)),
            padding: EdgeInsets.fromLTRB(
              gutter,
              alignFoldedPortrait && view == WorkoutView.myPlan
                  ? foldedContentTop(constraints.maxWidth)
                  : scrollTopInset,
              gutter,
              gutter + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              if (!expandedDuo && !_syncAssignment) header,
              view == WorkoutView.myPlan
                  ? section(view)
                  : DuoLayout.safePanel(context, section(view)),
            ],
          ),
        );

    Widget modernPlan() => LayoutBuilder(
      builder: (context, constraints) {
        final left = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [overview, const SizedBox(height: 16), week],
        );
        final pureRest =
            assignment?.configured == true && !assignment!.isWorkout;
        final right = !hasPrescription
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [const Text('Rest Day')],
              )
            : section(WorkoutView.exercises);
        if (constraints.maxWidth <
            overviewMin + 300 + 2 * gutter + DuoLayout.columnGap) {
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              gutter,
              (alignLandscape ? 20 : 8) + scrollTopInset,
              gutter,
              gutter + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, const SizedBox(height: 20), right],
            ),
          );
        }
        return Padding(
          key: const ValueKey('duo-workout-my-plan'),
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: DuoColumns(
            firstMin: overviewMin,
            secondMin: 300,
            firstFraction: .49,
            fillHeight: true,
            first: pane('assignment', left),
            second: pureRest
                ? Padding(
                    padding: EdgeInsets.only(
                      top: (alignLandscape ? 20 : 8) + scrollTopInset,
                      bottom: gutter + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: const _DuoRestMessage(),
                  )
                : pane('exercises', right),
          ),
        );
      },
    );
    Widget modernDiscover() {
      if (alternatives.isEmpty) {
        return singleColumnPage(context, WorkoutView.moreWorkouts);
      }
      final index = _discovered.clamp(0, alternatives.length - 1);
      final selected = alternatives[index];
      return Padding(
        key: const ValueKey('duo-workout-discover'),
        padding: const EdgeInsets.symmetric(horizontal: gutter),
        child: DuoColumns(
          firstMin: 280,
          secondMin: 320,
          firstFraction: .43,
          fillHeight: true,
          first: pane(
            'discover-list',
            headingText: nativeDuo ? 'Recommended Workouts' : null,
            headingStyle: recommendedTitleStyle,
            centeredHeading: nativeDuo,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (nativeDuo)
                  recommendedHeading()
                else ...[
                  heading('Recommended'),
                  const SizedBox(height: 16),
                ],
                for (var i = 0; i < alternatives.length; i++)
                  WorkoutGlassCard(
                    key: ValueKey('discover-workout-$i'),
                    selectionOutline: index == i,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      selected: index == i,
                      selectedColor: DigiGymDashboardTheme.primaryTextOf(
                        context,
                      ),
                      title: Text(
                        alternatives[i].title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: index == i
                              ? DigiGymActionColors.of(context)
                              : DigiGymDashboardTheme.primaryTextOf(context),
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 7,
                            runSpacing: 6,
                            children: [
                              MealMacroChip(
                                label: '${alternatives[i].durationMinutes}',
                                value: 'min',
                                labelColor: DigiGymDashboardTheme.primaryTextOf(
                                  context,
                                ),
                                labelWeight: FontWeight.w600,
                                valueWeight: FontWeight.w400,
                              ),
                              MealMacroChip(
                                label: '${alternatives[i].exercises.length}',
                                value: alternatives[i].exercises.length == 1
                                    ? 'exercise'
                                    : 'exercises',
                                labelColor: DigiGymDashboardTheme.primaryTextOf(
                                  context,
                                ),
                                labelWeight: FontWeight.w600,
                                valueWeight: FontWeight.w400,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(alternatives[i].description),
                        ],
                      ),
                      onTap: () => setState(() => _discovered = i),
                    ),
                  ),
              ],
            ),
          ),
          second: pane(
            'discover-detail',
            headingText: nativeDuo ? selected.title : null,
            headingStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            Column(
              key: ValueKey('discover-workout-detail-$index'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(selected.title),
                const SizedBox(height: 8),
                Text(selected.description),
                const SizedBox(height: 16),
                WorkoutExerciseList(
                  plan: selected,
                  prescriptionChips: true,
                  headerLeading: alignLandscape
                      ? Wrap(
                          key: const ValueKey('recommended-workout-metrics'),
                          spacing: 7,
                          runSpacing: 6,
                          children: [
                            for (final (number, unit) in [
                              ('${selected.durationMinutes}', 'min'),
                              (
                                '${selected.exercises.length}',
                                selected.exercises.length == 1
                                    ? 'exercise'
                                    : 'exercises',
                              ),
                            ])
                              MealMacroChip(
                                label: number,
                                value: unit,
                                labelColor: DigiGymDashboardTheme.primaryTextOf(
                                  context,
                                ),
                                labelWeight: FontWeight.w600,
                                valueWeight: FontWeight.w400,
                              ),
                          ],
                        )
                      : null,
                  expandedExercises: _expansionFor(selected, null),
                ),
                if (_canAddRecommendation) ...[
                  const SizedBox(height: 16),
                  RecommendedWorkoutActions(
                    onAddToPlan: () => _addRecommendation(selected),
                    onDoToday:
                        _schedule.todayWorkout != null &&
                            widget.session != null &&
                            _syncAssignment
                        ? () => _doToday(selected)
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    Widget page(WorkoutView view) {
      return TickerMode(
        key: ValueKey(view),
        enabled: view == _view,
        child: ExcludeSemantics(
          excluding: view != _view,
          child: ExcludeFocus(
            excluding: view != _view,
            child: view == WorkoutView.myWorkouts
                ? LayoutBuilder(
                    builder: (context, constraints) => section(
                      view,
                      compactTopPadding: alignFoldedPortrait
                          ? foldedContentTop(constraints.maxWidth)
                          : null,
                    ),
                  )
                : modernDuo
                ? view == WorkoutView.myPlan
                      ? modernPlan()
                      : view == WorkoutView.moreWorkouts
                      ? modernDiscover()
                      : const SizedBox.shrink()
                : expandedDuo && view == WorkoutView.myPlan
                ? LayoutBuilder(
                    builder: (context, constraints) {
                      // Keep the existing stacked fallback when the countdown
                      // and schedule cannot fit in two usable columns.
                      final fits = DuoLayout.fitsColumns(
                        context,
                        constraints.maxWidth - 2 * gutter,
                        firstMin: overviewMin,
                        secondMin: scheduleMin,
                      );
                      return fits
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: gutter,
                              ),
                              child: planColumns(independent: true),
                            )
                          : singleColumnPage(context, view);
                    },
                  )
                : singleColumnPage(context, view),
          ),
        ),
      );
    }

    final pages = NotificationListener<ScrollNotification>(
      onNotification: (event) {
        if (event.depth == 0 && event.metrics.axis == Axis.horizontal) {
          if (event is ScrollStartNotification) {
            _userSwiping = event.dragDetails != null;
          }
          if (event is ScrollEndNotification) {
            _userSwiping = false;
            _requestedPage = null;
          }
        }
        return false;
      },
      child: PageView.builder(
        key: const ValueKey('workout-pages'),
        controller: _pages,
        onPageChanged: _pageChanged,
        itemCount: _views.length,
        findChildIndexCallback: (key) {
          if (key is! ValueKey<WorkoutView>) return null;
          final index = _views.indexOf(key.value);
          return index < 0 ? null : index;
        },
        itemBuilder: (context, index) => page(_views[index]),
      ),
    );
    return Theme(
      data: theme.copyWith(tabBarTheme: MealsTheme.apply(base).tabBarTheme),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: workoutAppBar(
          context,
          title: 'Workout',
          large: true,
          lowerOnExpandedDuo: true,
          centerTitle: duoLandscape || DuoLayout.usesCompactTitles(context)
              ? false
              : null,
          theme: theme,
          actions: const [],
        ),
        body: SafeArea(
          top: false,
          bottom: expandedDuo && !modernDuo,
          minimum: EdgeInsets.only(
            bottom: expandedDuo && !modernDuo
                ? MediaQuery.systemGestureInsetsOf(context).bottom
                : 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Shared controls stay stationary above the pages.
              if (expandedDuo || _syncAssignment)
                DuoLayout.safePanel(context, header),
              Expanded(
                // Contain ancestor-painted ink as well as scroll content below
                // the stationary tabs, without changing the viewport geometry.
                child: nativeDuo
                    ? ClipRect(
                        child: Material(
                          type: MaterialType.transparency,
                          child: pages,
                        ),
                      )
                    : pages,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkoutSegments extends StatelessWidget {
  final WorkoutView selected;
  final ValueChanged<WorkoutView> onSelected;
  const _WorkoutSegments({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lightSurfaces = DigiGymSurfaces.of(context);
    final light = theme.brightness == Brightness.light;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: light
            ? DigiGymWorkoutTheme.segmentSurface
            : theme.colorScheme.surface.withValues(alpha: .65),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: light
              ? lightSurfaces.navigationBorder
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in const {
                WorkoutView.myPlan: 'My Plan',
                WorkoutView.exercises: 'Exercises',
                WorkoutView.moreWorkouts: 'More Workouts',
              }.entries)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected == entry.key,
                    label: '${entry.value} workout view',
                    onTap: () => onSelected(entry.key),
                    excludeSemantics: true,
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      decoration: BoxDecoration(
                        color: selected == entry.key
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          key: ValueKey('workout-view-${entry.key.name}'),
                          borderRadius: BorderRadius.circular(25),
                          onTap: () => onSelected(entry.key),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 10,
                              ),
                              child: Center(
                                child: Text(
                                  entry.value,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 12,
                                    fontWeight: selected == entry.key
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: selected == entry.key
                                        ? theme.colorScheme.onPrimary
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DuoWorkoutTabs extends StatefulWidget {
  final WorkoutView selected;
  final PageController? pages;
  final ValueChanged<WorkoutView> onSelected;
  final bool compact;
  final bool showRecommendations;
  const _DuoWorkoutTabs({
    super.key,
    required this.selected,
    this.pages,
    required this.onSelected,
    this.compact = false,
    this.showRecommendations = true,
  });
  @override
  State<_DuoWorkoutTabs> createState() => _DuoWorkoutTabsState();
}

class _DuoWorkoutTabsState extends State<_DuoWorkoutTabs>
    with SingleTickerProviderStateMixin {
  List<WorkoutView> get views => [
    WorkoutView.myPlan,
    if (widget.showRecommendations) WorkoutView.moreWorkouts,
    WorkoutView.myWorkouts,
  ];
  late final _tabs = TabController(
    length: views.length,
    vsync: this,
    initialIndex: views.indexOf(widget.selected).clamp(0, views.length - 1),
  );
  @override
  void initState() {
    super.initState();
    widget.pages?.addListener(_followPage);
  }

  void _followPage() {
    final pages = widget.pages;
    if (pages == null || !pages.hasClients || _tabs.indexIsChanging) return;
    final page = (pages.page ?? 0).clamp(0.0, views.length - 1.0);
    final index = page.round();
    if (_tabs.index != index) _tabs.index = index;
    _tabs.offset = (page - index).clamp(-1.0, 1.0);
  }

  @override
  void didUpdateWidget(_DuoWorkoutTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.pages, widget.pages)) {
      oldWidget.pages?.removeListener(_followPage);
      widget.pages?.addListener(_followPage);
    }
    if (widget.pages != null) {
      _followPage();
      return;
    }
    if (oldWidget.selected != widget.selected ||
        oldWidget.compact != widget.compact) {
      _tabs.index = views.indexOf(widget.selected).clamp(0, views.length - 1);
    }
  }

  @override
  void dispose() {
    widget.pages?.removeListener(_followPage);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TabBar(
      isScrollable: MediaQuery.textScalerOf(context).scale(14) > 21,
      tabAlignment: MediaQuery.textScalerOf(context).scale(14) > 21
          ? TabAlignment.start
          : TabAlignment.fill,
      controller: _tabs,
      labelPadding: Theme.of(context).platform == TargetPlatform.iOS
          ? const EdgeInsets.symmetric(horizontal: 6)
          : null,
      onTap: (i) {
        _tabs.index = views.indexOf(widget.selected).clamp(0, views.length - 1);
        widget.onSelected(views[i]);
      },
      tabs: [
        for (final label in [
          'Workout',
          if (widget.showRecommendations)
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
    );
  }
}

class _DuoRestMessage extends StatelessWidget {
  final bool inCard;
  const _DuoRestMessage({this.inCard = false});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final neutral = theme.brightness == Brightness.light
        ? const Color(0xFF5C6873)
        : const Color(0xFF9CA8B3);
    return Center(
      key: const ValueKey('duo-rest-message-area'),
      child: Padding(
        padding: inCard
            ? const EdgeInsets.symmetric(vertical: 16)
            : const EdgeInsets.all(24),
        child: Column(
          key: const ValueKey('duo-rest-message'),
          mainAxisSize: MainAxisSize.min,
          children: [
            SoftGlowIcon(
              icon: Icons.bedtime_outlined,
              color: neutral,
              size: inCard ? 52 : 44,
              iconSize: inCard ? 44 : 36,
              glowIntensity: .2,
            ),
            const SizedBox(height: 16),
            Text(
              'Rest Day',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: neutral,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Even your muscles need a day off.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
