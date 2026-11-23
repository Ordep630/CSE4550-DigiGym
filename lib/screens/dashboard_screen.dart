import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../models/user_profile.dart';
import '../models/daily_overview.dart';
import '../models/nutrition.dart';
import '../services/nutrition_controller.dart';
import '../models/workout_plan.dart';
import '../models/workout_record_details.dart';
import '../services/dashboard_personalization.dart';
import '../services/workout_schedule_controller.dart';
import '../services/workout_session_controller.dart';
import '../services/workout_checklist_controller.dart';
import '../services/workout_start_preference.dart';
import '../services/workout_scheduling.dart';
import '../models/workout_schedule_day.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_dot_typography.dart';
import '../theme/digigym_workout_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/dashboard_progress_card.dart';
import '../widgets/daily_overview_card.dart';
import '../utils/measurement_units.dart';
import '../utils/calorie_format.dart';
import '../utils/bmi_category.dart';
import '../widgets/dashboard_information_dialogs.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/digigym_brand_logo.dart';
import '../widgets/monthly_activity_calendar.dart';
import '../widgets/stat_card.dart';
import '../widgets/soft_glow_icon.dart';
import '../widgets/dashboard_greeting.dart';
import '../widgets/daily_streak_indicator.dart';
import '../widgets/dot_matrix_text.dart';
import '../widgets/dashboard_notification_button.dart';
import '../widgets/dashboard_card_action.dart';
import '../widgets/weekly_workout_schedule.dart';
import '../widgets/workout_start_button.dart';
import '../widgets/workout_session_controls.dart';
import '../widgets/duo_layout.dart';

/// Opt-in visual review only. The flag cannot enable samples in profile/release.
abstract final class DashboardHeaderPreview {
  static const enabled =
      kDebugMode && bool.fromEnvironment('DIGIGYM_HEADER_PREVIEW');
}

class DashboardPage extends StatelessWidget {
  final UserProfile user;
  final NutritionController? nutrition;
  final ValueListenable<OverviewHistoryStatus>? overviewHistory;
  final String motivationalMessage;
  final DateTime Function()? clock;
  final int? streakDays;
  final bool streakUnavailable;
  final VoidCallback? onViewStreak;
  final VoidCallback? onNotifications;
  final ValueChanged<int>? onSelectTab;
  final VoidCallback? onEditProfile;
  final WorkoutScheduleController? workoutSchedule;
  final VoidCallback? onSeeWeek;
  final ValueChanged<WorkoutScheduleDay>? onScheduleDay;
  final WorkoutSessionController? session;
  final WorkoutChecklistController? checklist;
  final WorkoutStartPreference? startPreference;
  final ValueChanged<DateTime>? onActivitySelected;
  final VoidCallback? onActivityDayChanged;
  final VoidCallback? onViewActivity;

  const DashboardPage({
    super.key,
    required this.user,
    this.nutrition,
    this.overviewHistory,
    this.motivationalMessage = DashboardPersonalization.defaultMessage,
    this.clock,
    this.streakDays,
    this.streakUnavailable = false,
    this.onViewStreak,
    this.onNotifications,
    this.onSelectTab,
    this.onEditProfile,
    this.workoutSchedule,
    this.onSeeWeek,
    this.onScheduleDay,
    this.session,
    this.checklist,
    this.startPreference,
    this.onActivitySelected,
    this.onActivityDayChanged,
    this.onViewActivity,
  }) : assert(streakDays == null || streakDays >= 0);

  ({double progress, String? caption, Duration? elapsed}) _workoutProgress() {
    final workout = session;
    if (workout != null) {
      if (workout.phase != null &&
          workout.phase != WorkoutSessionPhase.saved &&
          workout.timed) {
        final elapsed = workout.elapsed;
        return (
          progress: _percentage(elapsed, workout.planned),
          caption: 'Time target',
          elapsed: elapsed,
        );
      }
      final today = workoutLocalDate((clock ?? DateTime.now)());
      for (final entry in workout.history.value) {
        if (workoutLocalDate(entry.completedAt) != today) continue;
        final details = WorkoutRecordDetails.decode(entry.details);
        final elapsed = details.activeTime;
        final planned = details.plannedSeconds;
        if (elapsed != null && planned != null) {
          return (
            progress: _percentage(elapsed, Duration(seconds: planned)),
            caption: 'Saved',
            elapsed: null,
          );
        }
      }
    }
    return (progress: 0, caption: null, elapsed: null);
  }

  static double _percentage(Duration elapsed, Duration planned) =>
      (100 * elapsed.inMilliseconds / planned.inMilliseconds).clamp(0.0, 100.0);

  Widget _nutritionMetric(Widget Function(DailyNutrition?) build) {
    final controller = nutrition;
    if (controller == null) return build(null);
    return ListenableBuilder(
      listenable: controller,
      builder: (_, _) => build(controller.todayTotals),
    );
  }

  Widget _liveMetric(WidgetBuilder build) {
    final workout = session;
    return workout == null
        ? Builder(builder: build)
        : ListenableBuilder(
            listenable: Listenable.merge([workout, workout.history]),
            builder: (context, _) => build(context),
          );
  }

  Widget _dailyOverview() => ListenableBuilder(
    listenable: Listenable.merge([
      ?session?.history,
      ?checklist,
      ?overviewHistory,
      ?nutrition,
      ?workoutSchedule,
    ]),
    builder: (context, _) {
      final ownsHistory =
          session != null &&
          session!.accountId == user.accountId &&
          session!.accountAvailable;
      final ownsNutrition =
          nutrition != null &&
          nutrition!.accountId == user.accountId &&
          nutrition!.current;
      final now = (clock ?? DateTime.now)();
      final schedule = workoutSchedule;
      final today = workoutLocalDate(now);
      final assignment =
          schedule != null &&
              schedule.accountId == user.accountId &&
              user.accountId != null &&
              !schedule.loading &&
              schedule.configured &&
              schedule.error == null
          ? WorkoutScheduling.week(
              user: user,
              workoutDays: schedule.workoutDays,
              date: today,
            ).firstWhere((day) => day.date == today)
          : null;
      return DailyOverviewCard(
        data: DailyOverviewData.read(
          accountId: user.accountId,
          now: now,
          history: ownsHistory ? session!.history.value : const [],
          historyStatus: ownsHistory
              ? overviewHistory?.value ?? OverviewHistoryStatus.unavailable
              : OverviewHistoryStatus.unavailable,
          calories: ownsNutrition ? nutrition!.todayTotals?.calories : null,
          target: user.estimatedCalories,
          caloriesLoading: ownsNutrition && nutrition!.loading,
          checklist: checklist?.progress,
          assignment: assignment,
        ),
        onWorkout: onSelectTab == null ? null : () => onSelectTab!(1),
        onCalories: onSelectTab == null ? null : () => onSelectTab!(2),
        onConsistency: onViewActivity,
      );
    },
  );

  Widget _monthlyActivity(
    Color accent, {
    required bool expandCard,
    bool integratedHeader = false,
    TextStyle? headingStyle,
    DashboardGlassVariant glassVariant = DashboardGlassVariant.standard,
    bool refineAndroid = false,
  }) {
    final workout = session;
    MonthlyActivityCalendar calendar({
      List<WorkoutScheduleDay> days = const [],
    }) => MonthlyActivityCalendar(
      clock: clock,
      highlightColor: accent,
      days: days,
      expandCard: expandCard,
      integratedHeader: integratedHeader,
      headingStyle: headingStyle,
      glassVariant: glassVariant,
      refinedDateLabel: refineAndroid,
      onViewHistory: refineAndroid && workout != null ? onViewActivity : null,
      // Food Diary has no historical target snapshots or established goal-hit
      // rule. Genesis/Yoni must supply verified outcomes before dates go here;
      // never compare old intake to the current mutable profile target.
      verifiedCalorieGoalDays: const {},
      onCompletedDate: workout == null ? null : onActivitySelected,
      onTodayChanged: workout == null ? null : onActivityDayChanged,
    );
    return workout == null
        ? calendar()
        : ValueListenableBuilder(
            valueListenable: workout.history,
            builder: (context, history, _) => calendar(
              days: [
                for (final date
                    in history
                        .map((row) => workoutLocalDate(row.completedAt))
                        .toSet())
                  WorkoutScheduleDay(date: date, isCompleted: true),
              ],
            ),
          );
  }

  double _readoutWidth(BuildContext context, String? active) {
    final scaler = MediaQuery.textScalerOf(context);
    final digitsWidth =
        StatCard.iconSize +
        StatCard.iconGap +
        DotMatrixPainter.widthFor(
          active ?? '${user.workoutTime}',
          scaler.scale(
            DigiGymDotTypography.heightForFontSize(StatCard.compactFontSize),
          ),
          fillRatio: DigiGymDotTypography.fillRatio,
        );
    if (active != null) return digitsWidth;
    final unit = TextPainter(
      text: const TextSpan(
        text: 'min',
        style: TextStyle(
          fontFamily: DigiGymDashboardTheme.textFont,
          fontSize: StatCard.compactUnitFontSize,
          fontWeight: FontWeight.w500,
        ),
      ),
      textScaler: scaler,
      textDirection: Directionality.of(context),
    )..layout();
    final width =
        digitsWidth + scaler.scale(DigiGymDotTypography.unitGap) + unit.width;
    unit.dispose();
    return width;
  }

  TextStyle _portraitProgressHeading(
    BuildContext context,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: "Today's Progress", style: style),
      textDirection: Directionality.of(context),
    )..layout();
    // Fit the base font to the actual card measure, then retain the user's
    // text scaling. Accessibility text may wrap naturally rather than shrink.
    final size = math.min(
      style.fontSize!,
      style.fontSize! * width / painter.width,
    );
    painter.dispose();
    return style.copyWith(fontSize: (size * 10).floorToDouble() / 10);
  }

  Widget _featuredFooter(Widget readout, Widget? action, String? active) =>
      LayoutBuilder(
        builder: (context, constraints) {
          const endSlot = WorkoutStartButton.diameter + 8;
          final showAction =
              action != null &&
              constraints.maxWidth >= _readoutWidth(context, active) + endSlot;
          return ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: WorkoutStartButton.diameter,
            ),
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: showAction ? endSlot : 0,
                  ),
                  child: readout,
                ),
                if (showAction)
                  PositionedDirectional(
                    end: 0,
                    child: Theme(
                      data: DigiGymWorkoutTheme.apply(Theme.of(context)),
                      child: action,
                    ),
                  ),
              ],
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    // Dashboard-only typography; the sibling navigation bar retains its theme.
    final theme = DigiGymDashboardTheme.content(Theme.of(context));
    final surfaces = DigiGymSurfaces.of(context);
    // Reuse the current content inside the approved Duo section arrangement.
    final useDailyOverview =
        theme.platform == TargetPlatform.android && !user.isDemo;
    // A missing streak is neutral, never a fabricated workout count.
    final preview = DashboardHeaderPreview.enabled;
    final days = streakDays;
    // HomeScreen supplies the measured pill + system inset through extendBody.
    // Keep it in scroll content, not an outer SafeArea that clips glass/shadows
    // along a rectangular boundary above the pill (especially visible on iOS).
    final navigationInset = MediaQuery.paddingOf(context).bottom;
    return Theme(
      data: theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: theme.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SizedBox.expand(
            child: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, viewport) {
                  final scrollPadding = EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    14 + navigationInset,
                  );
                  final constraints = viewport.deflate(scrollPadding).loosen();
                  const activityGap = DuoLayout.columnGap;
                  const minSectionWidth = 360.0;
                  const featuredMinWidth = 760.0;
                  const featuredMinHeight = 560.0;
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(14) > 18.2;
                  final duoPortrait = switch (DuoLayout.poseOf(context)) {
                    DuoPose.closedPortrait || DuoPose.expandedPortrait => true,
                    _ => false,
                  };
                  final portraitGap = duoPortrait ? 12.0 : 18.0;
                  // Both sections need a phone-width measure after safe
                  // areas and the scroll view's gutters are accounted for.
                  final sideBySide = DuoLayout.fitsColumns(
                    context,
                    constraints.maxWidth,
                    firstMin: minSectionWidth,
                    secondMin: minSectionWidth,
                  );
                  final featured =
                      !useDailyOverview &&
                      sideBySide &&
                      constraints.maxWidth >= featuredMinWidth &&
                      constraints.maxHeight >= featuredMinHeight;
                  final previousHeading = featured || duoPortrait
                      ? WeeklyWorkoutSchedule.headingStyle(theme)
                            ?.copyWith(fontSize: 18.6)
                      : null;
                  final featuredHeading = previousHeading?.copyWith(
                    fontSize: 17.3,
                  );
                  final compactHomeHeading = theme.textTheme.titleMedium
                      ?.copyWith(
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                      );
                  final contentWidth = constraints.constrainWidth(
                    DuoWindowGeometry.verticalSeparator(
                              MediaQuery.of(context),
                            ) !=
                            null
                        ? constraints.maxWidth
                        : sideBySide
                        ? 800
                        : 640,
                  );
                  final paneColumns = useDailyOverview
                      ? DuoLayout.columns(
                          context,
                          contentWidth,
                          firstMin: 320,
                          secondMin: 320,
                        )
                      : null;
                  final sectionWidth = sideBySide
                      ? (contentWidth - activityGap) / 2
                      : contentWidth;
                  final stacked = sectionWidth < 320 || largeText;
                  final portraitColumns = contentWidth >= 320 && !largeText;
                  final statisticFit =
                      featured || (duoPortrait && portraitColumns)
                      ? StackFit.passthrough
                      : StackFit.loose;
                  final portraitColumnWidth = portraitColumns
                      ? (contentWidth - 12) / 2
                      : contentWidth;
                  final featuredWidth = (contentWidth - activityGap) * .43;
                  Widget workoutStat(String? active, {bool embedded = false}) =>
                      StatCard(
                        key: embedded
                            ? ValueKey(
                                duoPortrait
                                    ? 'dashboard-portrait-workout-time'
                                    : 'dashboard-featured-workout-time',
                              )
                            : null,
                        title: active == null ? 'Workout' : 'Active time',
                        iconGlowOnly: true,
                        iconColor: surfaces.accent,
                        value: active ?? '${user.workoutTime} min',
                        icon: Icons.fitness_center,
                        dotted: true,
                        fitNumber: true,
                        embedded: embedded,
                        compactNumber: true,
                        centerContent: embedded,
                      );
                  String workoutLabel(String? active) => active == null
                      ? 'Workout duration: ${user.workoutTime} minutes'
                      : 'Active workout time: $active';
                  final goal = _liveMetric((context) {
                    final metric = _workoutProgress();
                    final elapsed = metric.elapsed;
                    final active = (featured || duoPortrait) && elapsed != null
                        ? formatWorkoutTime(elapsed)
                        : null;
                    final progressLabel = metric.caption == null
                        ? "Today's Progress: 0% complete"
                        : "Today's Progress: ${metric.progress.round()}% of planned time${metric.caption == 'Saved' ? '. Workout saved' : ''}";
                    final VoidCallback? openWorkout = onSelectTab == null
                        ? null
                        : () => onSelectTab!(1);
                    Widget progressAction(Widget child) => DashboardCardAction(
                      key: const ValueKey('dashboard-progress-action'),
                      label: '$progressLabel. Open Workout',
                      onTap: openWorkout,
                      child: child,
                    );
                    final controller = session;
                    final showStop =
                        featured &&
                        (controller?.phase == WorkoutSessionPhase.running ||
                            controller?.phase == WorkoutSessionPhase.paused);
                    final plan =
                        featured && controller != null && controller.canStart
                        ? WorkoutPlan.forUser(user)
                        : null;
                    final action = showStop
                        ? WorkoutDiscardButton(session: controller!)
                        : controller != null &&
                              plan != null &&
                              plan.exercises.isNotEmpty &&
                              !plan.isRecovery
                        ? WorkoutStartButton(
                            plan: plan,
                            session: controller,
                            preference: startPreference,
                          )
                        : null;
                    final progress = DashboardProgressCard(
                      progress: metric.progress,
                      caption: metric.caption,
                      showHeading: featured || duoPortrait || !sideBySide,
                      headingStyle: duoPortrait
                          ? _portraitProgressHeading(
                              context,
                              featuredHeading!,
                              portraitColumnWidth - 32,
                            )
                          : featuredHeading,
                      headingStrutStyle: previousHeading == null
                          ? null
                          : StrutStyle.fromTextStyle(
                              previousHeading,
                              forceStrutHeight: true,
                            ),
                      progressAction: featured || duoPortrait
                          ? progressAction
                          : null,
                      footer: duoPortrait
                          ? DashboardCardAction(
                              key: const ValueKey('dashboard-workout-action'),
                              label: '${workoutLabel(active)}. Open Workout',
                              onTap: openWorkout,
                              child: workoutStat(active, embedded: true),
                            )
                          : featured
                          ? _featuredFooter(
                              DashboardCardAction(
                                label: '${workoutLabel(active)}. Open Workout',
                                onTap: openWorkout,
                                child: workoutStat(active, embedded: true),
                              ),
                              action,
                              active,
                            )
                          : null,
                      ringDiameter: featured
                          ? 196
                          : duoPortrait
                          ? math.min(
                              168.0,
                              (portraitColumns
                                      ? (contentWidth - 12) / 2
                                      : contentWidth) -
                                  32,
                            )
                          : (148 *
                                    MediaQuery.textScalerOf(context).scale(12) /
                                    12)
                                .clamp(
                                  1.0,
                                  (stacked
                                          ? sectionWidth
                                          : (sectionWidth - 12) / 2) -
                                      24,
                                ),
                      // Match the reference proportion at a 390px-wide
                      // display. This is a minimum, never a clipping height.
                      minimumHeight: sideBySide || duoPortrait
                          ? 0
                          : MediaQuery.sizeOf(context).width
                                    .clamp(320.0, 430.0) *
                                (190 / 390),
                    );
                    return featured || duoPortrait
                        ? progress
                        : progressAction(progress);
                  });
                  final workout = _liveMetric((context) {
                    final elapsed = _workoutProgress().elapsed;
                    final active = elapsed == null
                        ? null
                        : formatWorkoutTime(elapsed);
                    return DashboardCardAction(
                      key: const ValueKey('dashboard-workout-action'),
                      label: '${workoutLabel(active)}. Open Workout',
                      onTap: onSelectTab == null ? null : () => onSelectTab!(1),
                      child: workoutStat(active),
                    );
                  });
                  Widget statisticSurface(StatCard card) =>
                      featured || duoPortrait
                      ? DashboardGlassCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: duoPortrait && portraitColumns
                              ? Center(child: card)
                              : card,
                        )
                      : card;
                  final statisticCards = [
                    _nutritionMetric(
                      (daily) => DashboardCardAction(
                        key: const ValueKey('dashboard-calories-action'),
                        fit: statisticFit,
                        label: daily == null
                            ? 'Daily calorie target: ${CalorieFormat.format(user.estimatedCalories)}. Open Meals'
                            : 'Consumed: ${daily.calories} Cal. Daily target: ${user.estimatedCalories} Cal. '
                                  '${daily.calories <= user.estimatedCalories ? '${user.estimatedCalories - daily.calories} remaining' : '${daily.calories - user.estimatedCalories} over goal'}. Open Food Diary',
                        onTap: onSelectTab == null
                            ? null
                            : () => onSelectTab!(2),
                        child: statisticSurface(
                          StatCard(
                            title: daily != null
                                ? 'of ${CalorieFormat.format(user.estimatedCalories)} goal'
                                : duoPortrait
                                ? 'Calorie Goal'
                                : 'Daily calorie target',
                            statisticTypography: true,
                            iconGlowOnly: true,
                            value: CalorieFormat.format(
                              daily?.calories ?? user.estimatedCalories,
                            ),
                            icon: Icons.local_fire_department,
                            iconColor: theme.brightness == Brightness.light
                                ? SoftGlowIcon.lightCalorieFlame
                                : surfaces.warmAccent,
                            solidIcon: theme.brightness == Brightness.light,
                            lightIconShadow:
                                DigiGymDashboardTheme.calorieFlameLightShadow,
                            embedded: true,
                            fitNumber: true,
                          ),
                        ),
                      ),
                    ),
                    DashboardCardAction(
                      key: const ValueKey('dashboard-weight-action'),
                      fit: statisticFit,
                      label:
                          'Weight: ${MeasurementUnits.formatWeight(user.weight)}. View weight information',
                      onTap: () => showDashboardWeightDialog(
                        context,
                        weight: user.weight,
                        onEditWeight: onEditProfile,
                      ),
                      child: statisticSurface(
                        StatCard(
                          title: 'Weight',
                          statisticTypography: true,
                          iconGlowOnly: true,
                          value: MeasurementUnits.formatWeight(user.weight),
                          fitNumber: true,
                          embedded: true,
                          compactNumber: true,
                          icon: Icons.scale_outlined,
                          iconColor: surfaces.accent,
                        ),
                      ),
                    ),
                    DashboardCardAction(
                      key: const ValueKey('dashboard-bmi-action'),
                      fit: statisticFit,
                      label:
                          'BMI: ${BmiCategory.fromValue(user.bmi) == null ? 'unavailable' : user.bmi.toStringAsFixed(1)}. View BMI information',
                      onTap: () =>
                          showDashboardBmiDialog(context, bmi: user.bmi),
                      child: statisticSurface(
                        StatCard(
                          title: 'BMI',
                          statisticTypography: true,
                          iconGlowOnly: true,
                          value: BmiCategory.fromValue(user.bmi) == null
                              ? 'Unavailable'
                              : user.bmi.toStringAsFixed(1),
                          icon: Icons.monitor_weight_outlined,
                          iconColor: surfaces.accent,
                          embedded: true,
                          compactNumber: true,
                          fitNumber: true,
                        ),
                      ),
                    ),
                  ];
                  final statistics = DashboardGlassCard(
                    key: const ValueKey('dashboard-statistics-panel'),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final (index, card) in statisticCards.indexed) ...[
                          if (index > 0) const SizedBox(height: 14),
                          card,
                        ],
                      ],
                    ),
                  );
                  final portraitStatistics = portraitColumns
                      ? _EqualMetricCards(
                          key: const ValueKey('dashboard-portrait-statistics'),
                          children: statisticCards,
                        )
                      : Column(
                          key: const ValueKey('dashboard-portrait-statistics'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 10,
                          children: statisticCards,
                        );
                  final portraitMetrics = portraitColumns
                      ? _EqualHeightColumns(
                          key: const ValueKey('dashboard-portrait-metrics'),
                          direction: Directionality.of(context),
                          children: [
                            SizedBox(width: portraitColumnWidth, child: goal),
                            SizedBox(
                              width: portraitColumnWidth,
                              child: portraitStatistics,
                            ),
                          ],
                        )
                      : Column(
                          key: const ValueKey('dashboard-portrait-metrics'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: [goal, portraitStatistics],
                        );
                  final metricCards = Row(
                    crossAxisAlignment: sideBySide
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: sideBySide
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [goal, const SizedBox(height: 10), workout],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: statistics),
                    ],
                  );
                  final metrics = sideBySide
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Match the action target in the Your Week header.
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: kMinInteractiveDimension,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                heightFactor: 1,
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    "Today's Progress",
                                    style: WeeklyWorkoutSchedule.headingStyle(
                                      theme,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(
                              height: WeeklyWorkoutSchedule.headingGap,
                            ),
                            metricCards,
                          ],
                        )
                      : stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            goal,
                            const SizedBox(height: 10),
                            workout,
                            const SizedBox(height: 12),
                            statistics,
                          ],
                        )
                      : IntrinsicHeight(child: metricCards);
                  final overviewMetrics = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _dailyOverview(),
                      const SizedBox(height: 10),
                      IntrinsicHeight(
                        child: Row(
                          key: const ValueKey('daily-overview-body-metrics'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: [
                            for (final card in statisticCards.skip(1))
                              Expanded(
                                child: DashboardGlassCard(
                                  variant: DashboardGlassVariant.pearl,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: card,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                  // Keep each section in the same subtree when the axis
                  // changes so the calendar retains its selected month.
                  final activity = Column(
                    mainAxisSize: featured
                        ? MainAxisSize.min
                        : MainAxisSize.max,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      WeeklyWorkoutSchedule(
                        cardBuilder: useDailyOverview
                            ? (child, padding) => DashboardGlassCard(
                                variant: DashboardGlassVariant.pearl,
                                padding: padding,
                                child: child,
                              )
                            : null,
                        clock: clock,
                        daysForWeek: workoutSchedule == null
                            ? null
                            : (date) => WorkoutScheduling.week(
                                user: user,
                                workoutDays: workoutSchedule!.workoutDays,
                                date: date,
                              ).map((day) => day.presentation).toList(),
                        onDaySelected: onScheduleDay,
                        scheduledColor: surfaces.accent,
                        seeAllColor: surfaces.accent,
                        currentDayColor: surfaces.accent,
                        titleStyle: useDailyOverview
                            ? compactHomeHeading
                            : featuredHeading,
                        integratedHeader:
                            useDailyOverview || featured || duoPortrait,
                        onSeeAll:
                            onSeeWeek ??
                            (onSelectTab == null
                                ? null
                                : () => onSelectTab!(1)),
                      ),
                      SizedBox(height: sideBySide ? activityGap : portraitGap),
                      // Preserve the calendar across both measurements and folding.
                      Flexible(
                        flex: featured ? 1 : 0,
                        child: _monthlyActivity(
                          surfaces.accent,
                          expandCard: featured,
                          integratedHeader: useDailyOverview || duoPortrait,
                          refineAndroid: useDailyOverview,
                          glassVariant: useDailyOverview
                              ? DashboardGlassVariant.pearl
                              : DashboardGlassVariant.standard,
                          headingStyle: useDailyOverview
                              ? compactHomeHeading
                              : featuredHeading,
                        ),
                      ),
                    ],
                  );
                  final dashboard = SizedBox(
                    width: contentWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, headerConstraints) {
                            final branding = Padding(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              child: _DashboardBranding(
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontSize: 26,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.7,
                                ),
                              ),
                            );
                            final hasBell = onNotifications != null || preview;
                            final actions = ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: headerConstraints.maxWidth,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: DailyStreakIndicator(
                                      days: days,
                                      unavailable: streakUnavailable,
                                      onTap: onViewStreak,
                                    ),
                                  ),
                                  if (hasBell) const SizedBox(width: 6),
                                  if (hasBell)
                                    DashboardNotificationButton(
                                      isPreview:
                                          onNotifications == null && preview,
                                      onPressed:
                                          onNotifications ??
                                          () => showDialog<void>(
                                            context: context,
                                            builder: (context) => DigiGymDialog(
                                              title: 'Development preview',
                                              content: const Text(
                                                'Workout streaks are not available until '
                                                'workout completion is tracked. '
                                                'Notifications are not connected.',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(context),
                                                  child: const Text('Close'),
                                                ),
                                              ],
                                            ),
                                          ),
                                    ),
                                ],
                              ),
                            );
                            // Measure actual lettering at the active text
                            // scale. Artwork keeps its approved dimensions.
                            const brandWidth = DigiGymBrandLogo.dashboardWidth;
                            final actionsWidth =
                                DailyStreakIndicator.preferredWidth(
                                  context,
                                  days,
                                  unavailable: streakUnavailable,
                                ) +
                                (hasBell ? 6 : 0) +
                                (hasBell ? 48 : 0);
                            if (brandWidth + 12 + actionsWidth >
                                headerConstraints.maxWidth) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  branding,
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 18),
                                    child: Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: actions,
                                    ),
                                  ),
                                ],
                              );
                            }
                            // Keep the original 18px branding gaps and bell
                            // center; actions occupy the existing free area.
                            return Stack(
                              children: [
                                branding,
                                PositionedDirectional(
                                  end: 0,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(child: actions),
                                ),
                              ],
                            );
                          },
                        ),
                        DuoLayout.safePanel(
                          context,
                          DashboardGreeting(
                            clock: clock,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 15,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        DuoLayout.safePanel(
                          context,
                          _DashboardName(name: user.name),
                        ),
                        const SizedBox(height: 5),
                        DuoLayout.safePanel(
                          context,
                          Text(
                            motivationalMessage,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _DashboardSections(
                          featured: featured && !useDailyOverview,
                          direction: sideBySide
                              ? Axis.horizontal
                              : Axis.vertical,
                          gap:
                              paneColumns?.gap ??
                              (sideBySide ? activityGap : portraitGap),
                          firstWidth:
                              paneColumns?.first ??
                              (featured ? featuredWidth : sectionWidth),
                          secondWidth:
                              paneColumns?.second ??
                              (featured
                                  ? contentWidth - featuredWidth - activityGap
                                  : sectionWidth),
                          first: useDailyOverview
                              ? overviewMetrics
                              : duoPortrait
                              ? portraitMetrics
                              : featured
                              ? goal
                              : metrics,
                          activity: activity,
                        ),
                        if (featured && !useDailyOverview) ...[
                          const SizedBox(height: activityGap),
                          IntrinsicHeight(
                            child: Row(
                              key: const ValueKey(
                                'dashboard-featured-statistics',
                              ),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: activityGap,
                              children: [
                                for (final card in statisticCards)
                                  Expanded(child: card),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                  return SingleChildScrollView(
                    padding: scrollPadding,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: dashboard,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardSections extends StatefulWidget {
  final bool featured;
  final Axis direction;
  final double gap;
  final double firstWidth;
  final double secondWidth;
  final Widget first;
  final Widget activity;

  const _DashboardSections({
    required this.featured,
    required this.direction,
    required this.gap,
    required this.firstWidth,
    required this.secondWidth,
    required this.first,
    required this.activity,
  });

  @override
  State<_DashboardSections> createState() => _DashboardSectionsState();
}

class _DashboardSectionsState extends State<_DashboardSections> {
  // Reparent the existing calendar when folding switches the column layout.
  final _activityKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final activity = KeyedSubtree(key: _activityKey, child: widget.activity);
    final columns = [
      SizedBox(width: widget.firstWidth, child: widget.first),
      SizedBox(width: widget.secondWidth, child: activity),
    ];
    if (widget.featured) {
      return _EqualHeightColumns(
        direction: Directionality.of(context),
        children: columns,
      );
    }
    return Flex(
      direction: widget.direction,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: widget.gap,
      children: columns,
    );
  }
}

class _EqualHeightColumns extends MultiChildRenderObjectWidget {
  final TextDirection direction;

  const _EqualHeightColumns({
    super.key,
    required this.direction,
    required super.children,
  });

  @override
  _RenderEqualHeightColumns createRenderObject(BuildContext context) =>
      _RenderEqualHeightColumns(direction);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEqualHeightColumns renderObject,
  ) {
    renderObject.direction = direction;
  }
}

class _EqualHeightColumnData extends ContainerBoxParentData<RenderBox> {}

/// Natural metric heights determine the minimum; a shared column constraint
/// then gives all three cards the same height without stretching the numerals.
class _EqualMetricCards extends MultiChildRenderObjectWidget {
  const _EqualMetricCards({super.key, required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEqualMetricCards();
}

class _RenderEqualMetricCards extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualHeightColumnData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualHeightColumnData> {
  static const gap = 10.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualHeightColumnData) {
      child.parentData = _EqualHeightColumnData();
    }
  }

  @override
  void performLayout() {
    final natural = BoxConstraints.tightFor(width: constraints.maxWidth);
    var tallest = 0.0;
    RenderBox? card = firstChild;
    while (card != null) {
      card.layout(natural, parentUsesSize: true);
      tallest = math.max(tallest, card.size.height);
      card = childAfter(card);
    }
    final gaps = gap * (childCount - 1);
    final height = constraints.hasBoundedHeight
        ? constraints.maxHeight
        : tallest * childCount + gaps;
    size = constraints.constrain(Size(constraints.maxWidth, height));
    final cardHeight = (size.height - gaps) / childCount;
    card = firstChild;
    var top = 0.0;
    while (card != null) {
      card.layout(
        BoxConstraints.tight(Size(size.width, cardHeight)),
        parentUsesSize: true,
      );
      (card.parentData! as _EqualHeightColumnData).offset = Offset(0, top);
      top += cardHeight + gap;
      card = childAfter(card);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _RenderEqualHeightColumns extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualHeightColumnData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualHeightColumnData> {
  _RenderEqualHeightColumns(this._direction);

  TextDirection _direction;
  set direction(TextDirection value) {
    if (_direction == value) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualHeightColumnData) {
      child.parentData = _EqualHeightColumnData();
    }
  }

  @override
  void performLayout() {
    final leading = firstChild!;
    final trailing = lastChild!;
    final natural = BoxConstraints(maxWidth: constraints.maxWidth);
    leading.layout(natural, parentUsesSize: true);
    trailing.layout(natural, parentUsesSize: true);
    final height = math.max(leading.size.height, trailing.size.height);
    final bounded = natural.copyWith(maxHeight: height);
    // Give the shorter column room to fill while keeping size dependencies
    // live when the calendar changes between five and six weeks.
    if (leading.size.height < height) {
      leading.layout(bounded, parentUsesSize: true);
    }
    if (trailing.size.height < height) {
      trailing.layout(bounded, parentUsesSize: true);
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
    final ltr = _direction == TextDirection.ltr;
    (leading.parentData! as _EqualHeightColumnData).offset = Offset(
      ltr ? 0 : size.width - leading.size.width,
      0,
    );
    (trailing.parentData! as _EqualHeightColumnData).offset = Offset(
      ltr ? size.width - trailing.size.width : 0,
      0,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _DashboardName extends StatelessWidget {
  final String name;

  const _DashboardName({required this.name});

  @override
  Widget build(BuildContext context) => Text(
    name,
    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
      fontSize: 32,
      height: 1.12,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.9,
    ),
  );
}

class _DashboardBranding extends StatelessWidget {
  final TextStyle? style;

  const _DashboardBranding({required this.style});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Preserve the prior wordmark line box and the responsive header height.
      // The original icon and gap occupied 58 logical pixels beside that box.
      final title =
          TextPainter(
            text: TextSpan(text: 'DigiGym', style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            locale: Localizations.maybeLocaleOf(context),
          )..layout(
            maxWidth: (constraints.maxWidth - 58).clamp(0, double.infinity),
          );
      final height = title.height.clamp(48 * 331 / 796, double.infinity);
      title.dispose();
      return SizedBox(
        height: height,
        child: const Align(
          alignment: AlignmentDirectional.centerStart,
          child: DigiGymBrandLogo(
            key: ValueKey('dashboard-brand-logo'),
            layout: DigiGymLogoLayout.horizontal,
            width: DigiGymBrandLogo.dashboardWidth,
            height: DigiGymBrandLogo.dashboardHeight,
          ),
        ),
      );
    },
  );
}
