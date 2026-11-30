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
import '../widgets/home_live_metric.dart';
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
  final int? calorieTarget;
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
    this.calorieTarget,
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

  int get _calorieTarget => calorieTarget ?? user.estimatedCalories;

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

  Widget _dailyOverview({
    bool stacked = false,
    TextStyle? headingStyle,
    bool alignLegendToBottom = false,
    double ringSpace = 0,
    double ringStrokeIncrease = 0,
  }) => ListenableBuilder(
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
              !schedule.assignmentLoading &&
              schedule.configured &&
              (schedule.usingCustomPlan ||
                  schedule.hasTodayOverride ||
                  schedule.error == null)
          ? schedule
                .week(user: user, date: today)
                .firstWhere((day) => day.date == today)
          : null;
      return DailyOverviewCard(
        stacked: stacked,
        headingStyle: headingStyle,
        alignLegendToBottom: alignLegendToBottom,
        ringSpace: ringSpace,
        ringStrokeIncrease: ringStrokeIncrease,
        data: DailyOverviewData.read(
          accountId: user.accountId,
          now: now,
          history: ownsHistory ? session!.history.value : const [],
          historyStatus: ownsHistory
              ? overviewHistory?.value ?? OverviewHistoryStatus.unavailable
              : OverviewHistoryStatus.unavailable,
          calories: ownsNutrition ? nutrition!.todayTotals?.calories : null,
          target: _calorieTarget,
          caloriesLoading: ownsNutrition && nutrition!.loading,
          checklist: assignment?.plan == null
              ? checklist?.progress
              : checklist?.progressFor(assignment!.plan!),
          assignment: assignment,
          preferLocalSetProgress:
              Theme.of(context).platform == TargetPlatform.iOS,
          allowRecoveryCompletion:
              !kIsWeb &&
              Theme.of(context).platform == TargetPlatform.iOS &&
              DuoLayout.poseOf(context) != null &&
              DuoLayout.regionsOf(context) != null,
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
    double dateRowScale = 1,
    bool compactSixWeekMonths = false,
    TextStyle? actionStyle,
  }) {
    final workout = session;
    Widget calendar({List<WorkoutScheduleDay> days = const []}) => Builder(
      builder: (context) {
        final native =
            !kIsWeb &&
            Theme.of(context).platform == TargetPlatform.iOS &&
            DuoLayout.poseOf(context) != null &&
            DuoLayout.regionsOf(context) != null;
        return MonthlyActivityCalendar(
          nutrition: native ? nutrition : null,
          calorieTarget: native ? _calorieTarget : null,
          clock: clock,
          highlightColor: accent,
          days: days,
          expandCard: expandCard,
          integratedHeader: integratedHeader,
          headingStyle: headingStyle,
          glassVariant: glassVariant,
          refinedDateLabel: refineAndroid,
          dateRowScale: dateRowScale,
          compactSixWeekMonths: compactSixWeekMonths,
          actionStyle: actionStyle,
          onViewHistory: refineAndroid && workout != null
              ? onViewActivity
              : null,
          onCompletedDate: workout == null ? null : onActivitySelected,
          onTodayChanged: workout == null ? null : onActivityDayChanged,
        );
      },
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
    final nativeDuo =
        theme.platform == TargetPlatform.iOS &&
        DuoLayout.poseOf(context) != null;
    // Reuse the current content inside the approved Duo section arrangement.
    final useDailyOverview =
        !user.isDemo &&
        (theme.platform == TargetPlatform.android ||
            theme.platform == TargetPlatform.iOS);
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
                  final fitLandscape =
                      useDailyOverview &&
                      DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
                      MediaQuery.textScalerOf(context).scale(14) <= 15.4 &&
                      constraints.maxHeight >=
                          (theme.platform == TargetPlatform.iOS ? 550 : 580);
                  final activityGap = fitLandscape ? 12.0 : DuoLayout.columnGap;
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
                        fontSize: nativeDuo ? 14 : 15,
                        height: 1.25,
                        fontWeight: nativeDuo
                            ? FontWeight.w500
                            : FontWeight.w600,
                        color: nativeDuo
                            ? theme.colorScheme.onSurfaceVariant
                            : null,
                        letterSpacing: 0,
                      );
                  final homeSecondaryAction = nativeDuo
                      ? theme.textTheme.bodySmall?.copyWith(fontSize: 12)
                      : null;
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
                          firstMin: 280,
                          secondMin: 320,
                          firstFraction:
                              theme.platform == TargetPlatform.iOS &&
                                  DuoLayout.poseOf(context) ==
                                      DuoPose.expandedLandscape
                              ? .4
                              : .5,
                        )
                      : null;
                  final sectionWidth = sideBySide
                      ? (contentWidth - activityGap) / 2
                      : contentWidth;
                  final stacked = sectionWidth < 320 || largeText;
                  final portraitColumns = contentWidth >= 320 && !largeText;
                  final statisticFit =
                      featured ||
                          (duoPortrait && !useDailyOverview && portraitColumns)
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
                      featured || (duoPortrait && !useDailyOverview)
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
                            ? 'Daily calorie target: ${CalorieFormat.format(_calorieTarget)}. Open Meals'
                            : 'Consumed: ${daily.calories} Cal. Daily target: $_calorieTarget Cal. '
                                  '${daily.calories <= _calorieTarget ? '${_calorieTarget - daily.calories} remaining' : '${daily.calories - _calorieTarget} over goal'}. Open Food Diary',
                        onTap: onSelectTab == null
                            ? null
                            : () => onSelectTab!(2),
                        child: statisticSurface(
                          StatCard(
                            title: daily != null
                                ? 'of ${CalorieFormat.format(_calorieTarget)} goal'
                                : duoPortrait
                                ? 'Calorie Goal'
                                : 'Daily calorie target',
                            statisticTypography: true,
                            iconGlowOnly: true,
                            value: CalorieFormat.format(
                              daily?.calories ?? _calorieTarget,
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
                    if (nativeDuo)
                      HomeLiveMetric(
                        // Preserve the approved 87-point folded metric cards.
                        // Their surrounding glass supplies four vertical points.
                        minimumHeight:
                            DuoLayout.poseOf(context) == DuoPose.closedPortrait
                            ? 83
                            : 0,
                        surface: statisticSurface,
                        protein: false,
                        user: user,
                        schedule: workoutSchedule,
                        nutrition: nutrition,
                        checklist: checklist,
                        clock: clock,
                        fit: statisticFit,
                        onTap: onSelectTab == null
                            ? null
                            : () => onSelectTab!(1),
                      )
                    else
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
                    if (nativeDuo)
                      HomeLiveMetric(
                        // Preserve the approved 87-point folded metric cards.
                        // Their surrounding glass supplies four vertical points.
                        minimumHeight:
                            DuoLayout.poseOf(context) == DuoPose.closedPortrait
                            ? 83
                            : 0,
                        surface: statisticSurface,
                        protein: true,
                        user: user,
                        schedule: workoutSchedule,
                        nutrition: nutrition,
                        checklist: checklist,
                        clock: clock,
                        fit: statisticFit,
                        onTap: onSelectTab == null
                            ? null
                            : () => onSelectTab!(2),
                      )
                    else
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
                  final bodyMetrics = IntrinsicHeight(
                    child: Row(
                      key: const ValueKey('daily-overview-body-metrics'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        for (final card in statisticCards.skip(1))
                          Expanded(
                            child: DashboardGlassCard(
                              variant: DashboardGlassVariant.pearl,
                              padding: EdgeInsets.symmetric(
                                horizontal:
                                    nativeDuo &&
                                        DuoLayout.poseOf(context) ==
                                            DuoPose.expandedLandscape
                                    ? 22
                                    : 12,
                                vertical:
                                    DuoLayout.poseOf(context) ==
                                        DuoPose.closedPortrait
                                    ? 2
                                    : 8,
                              ),
                              child: card,
                            ),
                          ),
                      ],
                    ),
                  );
                  final overviewMetrics = fitLandscape
                      ? _dailyOverview(
                          stacked: true,
                          headingStyle: nativeDuo ? compactHomeHeading : null,
                          alignLegendToBottom: nativeDuo,
                          ringSpace: nativeDuo ? 10 : 0,
                          ringStrokeIncrease: nativeDuo ? 1.5 : 0,
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _dailyOverview(
                              stacked: sideBySide,
                              headingStyle: nativeDuo
                                  ? compactHomeHeading
                                  : null,
                            ),
                            if (!sideBySide) ...[
                              const SizedBox(height: 10),
                              bodyMetrics,
                            ],
                          ],
                        );
                  // Keep each section in the same subtree when the axis
                  // changes so the calendar retains its selected month.
                  final activity = Column(
                    mainAxisSize: featured || fitLandscape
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
                            : (date) => workoutSchedule!
                                  .week(user: user, date: date)
                                  .map((day) => day.presentation)
                                  .toList(),
                        onDaySelected: onScheduleDay,
                        scheduledColor: surfaces.accent,
                        seeAllColor: surfaces.accent,
                        actionStyle: homeSecondaryAction,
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
                          actionStyle: homeSecondaryAction,
                          compactSixWeekMonths: nativeDuo && fitLandscape,
                          dateRowScale:
                              fitLandscape &&
                                  theme.platform == TargetPlatform.iOS
                              ? 1.14
                              : 1,
                          glassVariant: useDailyOverview
                              ? DashboardGlassVariant.pearl
                              : DashboardGlassVariant.standard,
                          headingStyle: useDailyOverview
                              ? compactHomeHeading
                              : featuredHeading,
                        ),
                      ),
                      if (useDailyOverview && sideBySide) ...[
                        SizedBox(height: activityGap),
                        bodyMetrics,
                      ],
                    ],
                  );
                  final dashboard = SizedBox(
                    width: contentWidth,
                    height: fitLandscape ? constraints.maxHeight : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, headerConstraints) {
                            final branding = Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: fitLandscape ? 10 : 18,
                              ),
                              child: _DashboardBranding(
                                scale: nativeDuo && fitLandscape ? 1.04 : 1,
                                reduceGlow: nativeDuo,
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
                                    child: Transform.scale(
                                      scale: nativeDuo && fitLandscape
                                          ? 1.04
                                          : 1,
                                      alignment: Alignment.topRight,
                                      child: DailyStreakIndicator(
                                        days: days,
                                        unavailable: streakUnavailable,
                                        onTap: onViewStreak,
                                      ),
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
                              fontSize: nativeDuo && fitLandscape
                                  ? 15 * 1.04
                                  : 15,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        DuoLayout.safePanel(
                          context,
                          _DashboardName(
                            name: user.name,
                            scale: nativeDuo && fitLandscape ? 1.04 : 1,
                          ),
                        ),
                        const SizedBox(height: 5),
                        DuoLayout.safePanel(
                          context,
                          Text(
                            motivationalMessage,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: nativeDuo && fitLandscape
                                  ? 12 * 1.04
                                  : 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        // The measured card group uses spare height below the
                        // fixed greeting, including this gap for six-row months.
                        SizedBox(height: nativeDuo && fitLandscape ? 0 : 16),
                        Flexible(
                          flex: fitLandscape ? 1 : 0,
                          fit: fitLandscape ? FlexFit.tight : FlexFit.loose,
                          child: _DashboardSections(
                            featured: featured && !useDailyOverview,
                            followActivity: fitLandscape,
                            alignToBottom: nativeDuo && fitLandscape,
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
                        ),
                        if (featured && !useDailyOverview) ...[
                          SizedBox(height: activityGap),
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
  final bool followActivity;
  final bool alignToBottom;
  final Axis direction;
  final double gap;
  final double firstWidth;
  final double secondWidth;
  final Widget first;
  final Widget activity;

  const _DashboardSections({
    required this.featured,
    this.followActivity = false,
    this.alignToBottom = false,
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
    if (widget.featured || widget.followActivity) {
      return _EqualHeightColumns(
        followActivity: widget.followActivity,
        alignToBottom: widget.alignToBottom,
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
  final bool followActivity;
  final bool alignToBottom;

  const _EqualHeightColumns({
    super.key,
    required this.direction,
    this.followActivity = false,
    this.alignToBottom = false,
    required super.children,
  });

  @override
  _RenderEqualHeightColumns createRenderObject(BuildContext context) =>
      _RenderEqualHeightColumns(direction, followActivity, alignToBottom);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEqualHeightColumns renderObject,
  ) {
    renderObject.direction = direction;
    renderObject.followActivity = followActivity;
    renderObject.alignToBottom = alignToBottom;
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
  _RenderEqualHeightColumns(
    this._direction,
    this._followActivity,
    this._alignToBottom,
  );

  bool _alignToBottom;
  set alignToBottom(bool value) {
    if (_alignToBottom == value) return;
    _alignToBottom = value;
    markNeedsLayout();
  }

  bool _followActivity;
  set followActivity(bool value) {
    if (_followActivity == value) return;
    _followActivity = value;
    markNeedsLayout();
  }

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
    trailing.layout(natural, parentUsesSize: true);
    if (!_followActivity) {
      leading.layout(natural, parentUsesSize: true);
    }
    final height = _followActivity
        ? trailing.size.height
        : math.max(leading.size.height, trailing.size.height);
    if (_followActivity) {
      leading.layout(
        natural.copyWith(minHeight: height, maxHeight: height),
        parentUsesSize: true,
      );
    } else {
      final bounded = natural.copyWith(maxHeight: height);
      if (leading.size.height < height) {
        leading.layout(bounded, parentUsesSize: true);
      }
      if (trailing.size.height < height) {
        trailing.layout(bounded, parentUsesSize: true);
      }
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
    final ltr = _direction == TextDirection.ltr;
    // Use the viewport's remaining height, keeping the approved header fixed.
    // The scroll padding ends six points above the native rail's bottom edge.
    final top = _alignToBottom ? math.max(0.0, size.height - height) : 0.0;
    (leading.parentData! as _EqualHeightColumnData).offset = Offset(
      ltr ? 0 : size.width - leading.size.width,
      top,
    );
    (trailing.parentData! as _EqualHeightColumnData).offset = Offset(
      ltr ? size.width - trailing.size.width : 0,
      top,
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

  final double scale;
  const _DashboardName({required this.name, this.scale = 1});

  @override
  Widget build(BuildContext context) => Text(
    name,
    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
      fontSize: 32 * scale,
      height: 1.12,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.9,
    ),
  );
}

class _DashboardBranding extends StatelessWidget {
  final TextStyle? style;

  final double scale;
  final bool reduceGlow;
  const _DashboardBranding({
    required this.style,
    this.scale = 1,
    this.reduceGlow = false,
  });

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
        height: height * scale,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: DigiGymBrandLogo(
            key: const ValueKey('dashboard-brand-logo'),
            lightContrast: !reduceGlow,
            layout: DigiGymLogoLayout.horizontal,
            width: DigiGymBrandLogo.dashboardWidth * scale,
            height: DigiGymBrandLogo.dashboardHeight * scale,
          ),
        ),
      );
    },
  );
}
