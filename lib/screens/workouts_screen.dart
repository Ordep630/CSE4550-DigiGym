import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../models/workout_plan.dart';
import '../services/digigym_api.dart';
import '../services/digigym_data_source.dart';
import '../services/serverpod_digigym_data_source.dart';
import '../services/workout_schedule_controller.dart';
import '../services/workout_session_controller.dart';
import '../services/workout_start_preference.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_workout_theme.dart';
import '../widgets/workout_overview.dart';
import '../widgets/workout_week_view.dart';
import '../widgets/workout_exercise_list.dart';
import '../widgets/workout_glass_card.dart';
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

  void _openExercises(WorkoutPlan plan, {bool offersWalkthrough = false}) {
    if (plan.exercises.isEmpty) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorkoutExercisesScreen(
          plan: plan,
          offersWalkthrough: offersWalkthrough,
          session: _hasWorkoutAccount ? widget.session : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = WorkoutPlan.forUser(widget.user);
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
    final overview = WorkoutOverview(
      plan: plan,
      session: widget.session,
      startPreference: widget.startPreference,
      onViewExercises: () => _openExercises(plan, offersWalkthrough: true),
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
        ),
        if (plan.exercises.isNotEmpty) ...[
          SizedBox(height: duoLandscape ? 16 : 20),
          if (duoLandscape)
            Text(
              'Exercise preview',
              style: WeeklyWorkoutSchedule.headingStyle(theme),
            )
          else
            heading('Exercise preview'),
          const SizedBox(height: 12),
          WorkoutExerciseList(plan: plan, limit: 3),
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
        plan.exercises.isEmpty
            ? noTime()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading(plan.title),
                  const SizedBox(height: 8),
                  Text(
                    '${plan.exercises.length} exercises · Estimated ${plan.durationMinutes} min',
                  ),
                  const SizedBox(height: 16),
                  WorkoutExerciseList(plan: plan),
                ],
              ),
      WorkoutView.moreWorkouts => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('More workouts for you'),
          const SizedBox(height: 8),
          const Text(
            'Browse alternatives for your saved goal, level and available time. Viewing one does not replace your primary plan.',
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
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Estimated ${alternatives[i].durationMinutes} min · ${alternatives[i].exercises.length} exercises',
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
      children: [if (!expandedDuo) header, section(view)],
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
              // Keep the expanded controls outside the clipped scroll viewport.
              if (expandedDuo)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: header,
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
