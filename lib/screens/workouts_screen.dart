import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;

import '../models/user_profile.dart';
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
import '../widgets/workout_week_view.dart';
import '../widgets/workout_exercise_list.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../widgets/workout_assignment_heading.dart';
import '../widgets/workout_glass_card.dart';
import '../widgets/recommended_workout_glass_card.dart';
import '../widgets/workout_app_bar.dart';
import '../widgets/duo_layout.dart';
import '../widgets/weekly_workout_schedule.dart';
import 'workout_exercises_screen.dart';
import 'workout_history_screen.dart';

enum WorkoutView { myPlan, exercises, moreWorkouts }

class WorkoutsScreen extends StatefulWidget {
  final UserProfile user;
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

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  WorkoutView _view = WorkoutView.myPlan;
  late final PageController _pages;
  WorkoutScheduleController? _owned;
  final _scheduleKey = GlobalKey();
  bool _restored = false;
  DateTime? _selectedDate;
  DateTime? _selectionToday;
  // Enabled by the same Android-only injection as Workout 2.1. Other clients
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
  }

  @override
  void dispose() {
    _pages.dispose();
    _owned?.dispose();
    super.dispose();
  }

  WorkoutView _savedView() {
    final stored = PageStorage.maybeOf(context)
        ?.readState(context, identifier: _storageKey);
    return widget.focusSchedule
        ? WorkoutView.myPlan
        : stored is WorkoutView
        ? stored
        : WorkoutView.myPlan;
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
    if (_restored) return;
    _restored = true;
    _view = _savedView();
    _pages = PageController(initialPage: _view.index, keepPage: false);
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
    final accountChanged =
        oldWidget.user.accountId != widget.user.accountId ||
        oldWidget.user.email != widget.user.email;
    final focusChanged = widget.focusSchedule && !oldWidget.focusSchedule;
    if (accountChanged || focusChanged) {
      _selectedDate = null;
      _selectionToday = null;
      _view = _savedView();
      if (_pages.hasClients) _pages.jumpToPage(_view.index);
      if (widget.focusSchedule) _focusSchedule();
    }
  }

  void _pageChanged(int index) {
    final view = WorkoutView.values[index];
    if (_view == view) return;
    setState(() => _view = view);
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

  bool _canExecuteDay(DateTime date, WorkoutPlan plan) {
    if (!_syncAssignment) return true;
    if (date != _today ||
        _schedule.loading ||
        !_schedule.configured ||
        plan.isRecovery) {
      return false;
    }
    final current = WorkoutScheduling.week(
      user: widget.user,
      workoutDays: _schedule.workoutDays,
      date: date,
    ).firstWhere((day) => day.date == date);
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
    AssignedWorkoutDay day,
  ) => RecommendedWorkoutGlassCard(
    key: const ValueKey('workout-assignment-message'),
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _dayLabel(day.date),
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(letterSpacing: 1.1),
        ),
        const SizedBox(height: 16),
        Text(
          _schedule.loading
              ? 'Loading schedule…'
              : !day.configured
              ? 'Schedule not configured'
              : !day.isWorkout
              ? 'Rest Day'
              : 'No workout fits your available time',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          _schedule.loading
              ? 'Your saved assignment will appear here.'
              : !day.configured
              ? 'Set up or reload your schedule to see the assigned workout.'
              : !day.isWorkout
              ? 'A scheduled rest day. Take time to recover; no workout is assigned.'
              : 'Increase your available workout duration in Edit Profile.',
        ),
      ],
    ),
  );

  void _openExercises(
    WorkoutPlan plan, {
    bool offersWalkthrough = false,
    AssignedWorkoutDay? day,
  }) {
    if (plan.exercises.isEmpty) return;
    final account = widget.user.accountId;
    final checklist = widget.checklist;
    bool canRecord() =>
        mounted &&
        widget.user.accountId == account &&
        identical(widget.checklist, checklist) &&
        (day == null || _canExecuteDay(day.date, plan));
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorkoutExercisesScreen(
          plan: plan,
          offersWalkthrough: offersWalkthrough,
          session: _hasWorkoutAccount && canRecord() ? widget.session : null,
          checklist: canRecord() ? widget.checklist : null,
          prescriptionChips: _syncAssignment,
          canRecord: day == null ? null : canRecord,
          assignmentChanges: day == null
              ? null
              : Listenable.merge([_schedule, ?widget.checklist]),
          assignmentLabel: day == null ? null : _dayLabel(day.date),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => !_syncAssignment
      ? _build(context)
      : ListenableBuilder(
          listenable: Listenable.merge([
            _schedule,
            ?widget.session,
            ?widget.checklist,
          ]),
          builder: (context, _) => _build(context),
        );

  Widget _build(BuildContext context) {
    final primary = WorkoutPlan.forUser(widget.user);
    if (_selectionToday != _today) {
      _selectionToday = _today;
      _selectedDate = null;
    }
    final assignment = _syncAssignment
        ? WorkoutScheduling.week(
            user: widget.user,
            workoutDays: _schedule.workoutDays,
            date: _today,
          ).firstWhere((day) => day.date == (_selectedDate ?? _today))
        : null;
    final plan = assignment?.plan ?? primary;
    final hasPrescription = !_syncAssignment || assignment?.plan != null;
    final canExecute =
        assignment == null ||
        (hasPrescription && _canExecuteDay(assignment.date, plan));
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
    final useSession = !_syncAssignment || (canExecute && matchesActive);
    final alternatives = WorkoutPlan.alternativesForUser(widget.user);
    final base = Theme.of(context);
    final theme = DigiGymWorkoutTheme.apply(base);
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
              onSelected: (view) => _pages.jumpToPage(view.index),
            ),
          ),
        ),
        SizedBox(height: expandedDuo ? 24 : 20),
      ],
    );
    const gutter = 20.0;
    const scheduleMin = 310.0;
    final overviewMin = math.max(
      380.0,
      WorkoutOverview.minimumCountdownCardWidth(context),
    );
    final account = widget.user.accountId ?? widget.user.email;
    final recommended = !hasPrescription
        ? _assignmentMessage(context, assignment!)
        : WorkoutOverview(
            plan: plan,
            session: useSession ? widget.session : null,
            showSavedStatus: !_syncAssignment || matchesSnapshot,
            assignmentLabel: assignment == null
                ? null
                : _dayLabel(assignment.date),
            previewNotice: assignment == null
                ? null
                : plan.isRecovery
                ? plan.description
                : !canExecute
                ? 'Preview only · workouts can be logged for today.'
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
          WorkoutRetainedSession(session: session),
        ],
      ],
    );
    final planner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkoutWeekView(
          key: _scheduleKey,
          user: widget.user,
          controller: _schedule,
          clock: widget.clock,
          showDayHint: !duoLandscape,
          showDayPopup: !_syncAssignment,
          onDaySelected: !_syncAssignment
              ? null
              : (day) => setState(() => _selectedDate = day.date),
          onViewWorkout: !_syncAssignment
              ? null
              : (day) {
                  if (day.plan != null) {
                    _openExercises(
                      day.plan!,
                      offersWalkthrough: true,
                      day: day,
                    );
                  }
                },
        ),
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

    Widget pane(String name, Widget content) => SingleChildScrollView(
      key: PageStorageKey(('duo-workout-plan', account, name)),
      primary: false,
      // PageView clips both panes to the shared vertical viewport.
      clipBehavior: Clip.none,
      padding: const EdgeInsets.only(bottom: gutter),
      child: content,
    );

    Widget planColumns({bool independent = false}) => DuoColumns(
      firstMin: overviewMin,
      secondMin: scheduleMin,
      firstFraction: .55,
      first: independent ? pane('overview', overview) : overview,
      second: independent ? pane('schedule', planner) : planner,
    );

    Widget section(WorkoutView view) => switch (view) {
      WorkoutView.myPlan => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          planColumns(),
          if (!expandedDuo) ...[const SizedBox(height: 12), timingNotice],
        ],
      ),
      WorkoutView.exercises =>
        !hasPrescription
            ? _assignmentMessage(context, assignment!)
            : plan.exercises.isEmpty
            ? noTime()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading(plan.title),
                  if (assignment != null) ...[
                    const SizedBox(height: 8),
                    WorkoutAssignmentHeading(
                      label: _dayLabel(assignment.date),
                      previewOnly: !canExecute,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    '${plan.exercises.length} exercises · Estimated ${plan.durationMinutes} min',
                  ),
                  const SizedBox(height: 16),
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
                    canRecord: assignment == null
                        ? null
                        : () => _canExecuteDay(assignment.date, plan),
                    history: widget.session?.history,
                  ),
                ],
              ),
      WorkoutView.moreWorkouts => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('More workouts for you'),
          const SizedBox(height: 8),
          const Text(
            'Explore workouts suited to your goals. Your main plan stays unchanged.',
          ),
          const SizedBox(height: 16),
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
                          labelColor: theme.colorScheme.onSurface,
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
                    onPressed: () => _openExercises(alternatives[i]),
                    child: const Text('View Workout'),
                  ),
                ],
              ),
            ),
        ],
      ),
    };
    Widget singleColumnPage(BuildContext context, WorkoutView view) => ListView(
      key: PageStorageKey(('workout-scroll', account, view)),
      padding: EdgeInsets.fromLTRB(
        gutter,
        0,
        gutter,
        gutter + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (!expandedDuo && !_syncAssignment) header,
        view == WorkoutView.myPlan
            ? section(view)
            : DuoLayout.safePanel(context, section(view)),
      ],
    );

    final pages = PageView.builder(
      key: const ValueKey('workout-pages'),
      controller: _pages,
      onPageChanged: _pageChanged,
      itemCount: WorkoutView.values.length,
      itemBuilder: (context, index) {
        final view = WorkoutView.values[index];
        return ExcludeSemantics(
          excluding: view != _view,
          child: ExcludeFocus(
            excluding: view != _view,
            child: expandedDuo && view == WorkoutView.myPlan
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
        );
      },
    );
    return Theme(
      data: theme,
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
        ),
        body: SafeArea(
          top: false,
          bottom: expandedDuo,
          minimum: EdgeInsets.only(
            bottom: expandedDuo
                ? MediaQuery.systemGestureInsetsOf(context).bottom
                : 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Android's shared controls stay stationary above the pages.
              if (expandedDuo || _syncAssignment)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: DuoLayout.safePanel(context, header),
                ),
              Expanded(child: pages),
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
