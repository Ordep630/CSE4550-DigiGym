import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/workout_schedule_day.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/digigym_dot_typography.dart';
import '../theme/home_activity_colors.dart';
import 'dashboard_glass_card.dart';
import 'dot_matrix_text.dart';

/// Calendar rendering for explicit activity and schedule results.
/// Absence of a record never implies a missed or completed workout.
class MonthlyActivityCalendar extends StatefulWidget {
  final List<WorkoutScheduleDay> days;
  final DateTime Function()? clock;
  final Color? highlightColor;
  final ValueChanged<DateTime>? onCompletedDate;
  final VoidCallback? onTodayChanged;
  final bool expandCard;
  final bool integratedHeader;
  final DashboardGlassVariant glassVariant;
  final TextStyle? headingStyle;
  final VoidCallback? onViewHistory;
  final bool refinedDateLabel;

  /// Home may give date rows extra room without changing its header or artwork.
  final double dateRowScale;
  final bool compactSixWeekMonths;
  final TextStyle? actionStyle;

  /// Presentation of verified, account-scoped goal outcomes only. Intake alone
  /// or today's mutable target cannot establish a historical goal achievement.
  /// Home leaves this empty until its repository provides trustworthy facts.
  final Set<DateTime> verifiedCalorieGoalDays;
  final Color? calorieGoalColor;

  const MonthlyActivityCalendar({
    super.key,
    this.days = const [],
    this.clock,
    this.highlightColor,
    this.onCompletedDate,
    this.onTodayChanged,
    this.expandCard = false,
    this.integratedHeader = false,
    this.glassVariant = DashboardGlassVariant.standard,
    this.headingStyle,
    this.onViewHistory,
    this.refinedDateLabel = false,
    this.dateRowScale = 1,
    this.compactSixWeekMonths = false,
    this.actionStyle,
    this.verifiedCalorieGoalDays = const {},
    this.calorieGoalColor,
  });

  static List<DateTime?> monthDates(DateTime date) {
    final local = date.toLocal();
    final first = DateTime(local.year, local.month);
    final length = DateTime(local.year, local.month + 1, 0).day;
    final offset = first.weekday % 7;
    final count = ((offset + length) / 7).ceil() * 7;
    return List.generate(
      count,
      (i) => i < offset || i >= offset + length
          ? null
          : DateTime(local.year, local.month, i - offset + 1),
    );
  }

  @override
  State<MonthlyActivityCalendar> createState() =>
      _MonthlyActivityCalendarState();
}

class _MonthlyActivityCalendarState extends State<MonthlyActivityCalendar>
    with WidgetsBindingObserver {
  static const _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
  Timer? _midnight;
  late DateTime _today;
  DateTime? _visibleMonth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh(notify: false);
  }

  void _refresh({bool notify = true}) {
    final now = (widget.clock ?? DateTime.now)().toLocal();
    final date = DateUtils.dateOnly(now);
    final viewed = _visibleMonth;
    if (viewed != null && !viewed.isBefore(DateTime(date.year, date.month))) {
      _visibleMonth = null;
    }
    if (notify && _today != date) {
      setState(() => _today = date);
      widget.onTodayChanged?.call();
    } else {
      _today = date;
    }
    _midnight?.cancel();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      _refresh,
    );
  }

  @override
  void didUpdateWidget(MonthlyActivityCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refresh(notify: false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    } else {
      _midnight?.cancel();
    }
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = DigiGymSurfaces.of(context);
    final currentMonth = DateTime(_today.year, _today.month);
    final display = _visibleMonth ?? currentMonth;
    final showingToday = display == currentMonth;
    final canGoBack = widget.days.any(
      (day) => day.isCompleted && day.date.isBefore(display),
    );
    final canNavigate =
        widget.onCompletedDate != null && (canGoBack || !showingToday);
    final heading = Text(
      'Monthly Activity',
      style:
          widget.headingStyle ??
          theme.textTheme.titleMedium?.copyWith(
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
    );
    final header = canNavigate || widget.onViewHistory != null
        ? Row(
            children: [
              Expanded(child: heading),
              if (canNavigate) ...[
                IconButton(
                  tooltip: 'Previous activity month',
                  onPressed: canGoBack
                      ? () => setState(
                          () => _visibleMonth = DateTime(
                            display.year,
                            display.month - 1,
                          ),
                        )
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Next activity month',
                  onPressed: showingToday
                      ? null
                      : () {
                          final next = DateTime(
                            display.year,
                            display.month + 1,
                          );
                          setState(
                            () => _visibleMonth = next == currentMonth
                                ? null
                                : next,
                          );
                        },
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
              if (widget.onViewHistory != null)
                TextButton(
                  key: const ValueKey('monthly-workout-history'),
                  onPressed: widget.onViewHistory,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor:
                        widget.highlightColor ?? theme.colorScheme.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: widget.actionStyle,
                  ),
                  child: const Text('History'),
                ),
            ],
          )
        : heading;
    final grid = LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final stacked = constraints.maxWidth < 280 || scaler.scale(11) > 15.4;
        final date = Semantics(
          label: showingToday
              ? 'Today, ${_monthNames[_today.month - 1]} ${_today.day}, ${_today.year}'
              : '${_monthNames[display.month - 1]} ${display.year}',
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(0, widget.refinedDateLabel ? -3 : 0),
                child: Text(
                  _months[display.month - 1],
                  key: const ValueKey('activity-month'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: widget.refinedDateLabel ? 13 : 11,
                    fontWeight: widget.refinedDateLabel
                        ? FontWeight.w600
                        : null,
                    letterSpacing: 1.1,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Transform.scale(
                  scale: surfaces.numberScale,
                  child: DotMatrixText.standard(
                    key: const ValueKey('activity-date'),
                    text: showingToday ? '${_today.day}' : '${display.year}',
                    height: DigiGymDotTypography.calendarHeight,
                    color: widget.highlightColor ?? theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        );
        final spreadRows =
            widget.expandCard && constraints.hasBoundedHeight && !stacked;
        final calendar = _calendar(context, display, spreadRows: spreadRows);
        if (stacked) {
          return Column(children: [date, const SizedBox(height: 16), calendar]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(width: constraints.maxWidth * .27, child: date),
            const SizedBox(width: 10),
            Container(
              width: .7,
              height: 66,
              color: theme.colorScheme.onSurface.withValues(alpha: .09),
            ),
            const SizedBox(width: 10),
            Expanded(child: calendar),
          ],
        );
      },
    );
    final enclosedHeader = widget.expandCard || widget.integratedHeader;
    final card = DashboardGlassCard(
      variant: widget.glassVariant,
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: enclosedHeader ? 10 : 6,
      ),
      child: enclosedHeader
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: header,
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: theme.colorScheme.outlineVariant),
                const SizedBox(height: 8),
                Flexible(child: grid),
              ],
            )
          : grid,
    );
    if (enclosedHeader) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [header, const SizedBox(height: 8), card],
    );
  }

  Widget _calendar(
    BuildContext context,
    DateTime display, {
    required bool spreadRows,
  }) {
    final theme = Theme.of(context);
    final dates = MonthlyActivityCalendar.monthDates(display);
    final supplied = {for (final day in widget.days) day.date: day};
    final verifiedGoals = {
      for (final day in widget.verifiedCalorieGoalDays)
        if (!DateUtils.dateOnly(day.toLocal()).isAfter(_today))
          DateUtils.dateOnly(day.toLocal()),
    };
    final cellHeight =
        math.max(
          widget.expandCard ? 21.0 : 20.0,
          MediaQuery.textScalerOf(context).scale(11) * 1.25 + 6,
        ) *
        // A sixth week uses the compact density so the landscape dashboard
        // can retain its bottom alignment without introducing scrolling.
        (widget.compactSixWeekMonths && dates.length == 42
            ? math.min(widget.dateRowScale, 1.04)
            : widget.dateRowScale);
    return Column(
      mainAxisSize: spreadRows ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: spreadRows
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _weekdays[i],
                      key: ValueKey('month-weekday-$i'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 10,
                        height: 1.2,
                        color: theme.brightness == Brightness.light
                            ? theme.colorScheme.onSurface
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var row = 0; row < dates.length ~/ 7; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: SizedBox(
                    height: cellHeight,
                    child: dates[row * 7 + col] == null
                        ? const SizedBox()
                        : _CalendarDate(
                            date: dates[row * 7 + col]!,
                            today: _today,
                            activity: supplied[dates[row * 7 + col]],
                            calorieGoalAchieved: verifiedGoals.contains(
                              dates[row * 7 + col],
                            ),
                            calorieGoalColor:
                                widget.calorieGoalColor ??
                                HomeActivityColors.calories(theme.brightness),
                            monthName: _monthNames[display.month - 1],
                            onCompletedDate: widget.onCompletedDate,
                            highlightColor:
                                widget.highlightColor ??
                                theme.colorScheme.primary,
                          ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _CalendarDate extends StatelessWidget {
  final DateTime date;
  final DateTime today;
  final WorkoutScheduleDay? activity;
  final bool calorieGoalAchieved;
  final Color calorieGoalColor;
  final String monthName;
  final Color highlightColor;
  final ValueChanged<DateTime>? onCompletedDate;
  const _CalendarDate({
    required this.date,
    required this.today,
    required this.activity,
    required this.calorieGoalAchieved,
    required this.calorieGoalColor,
    required this.monthName,
    required this.highlightColor,
    required this.onCompletedDate,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final surfaces = DigiGymSurfaces.of(context);
    final current = date == today;
    final future = date.isAfter(today);
    final record = activity;
    final state =
        record == null ||
            (record.workoutType == null &&
                !record.isRestDay &&
                !record.isCompleted)
        ? 'No activity data'
        : record.isCompleted
        ? 'Completed workout'
        : record.isRestDay
        ? 'Scheduled rest day'
        : record.isMissed
        ? 'Missed scheduled workout'
        : future
        ? 'Future scheduled workout'
        : 'Scheduled workout';
    final indicator = switch (state) {
      'Completed workout' => Icons.circle,
      'Scheduled rest day' => Icons.bedtime_outlined,
      'Missed scheduled workout' => Icons.remove_rounded,
      'Scheduled workout' ||
      'Future scheduled workout' => Icons.circle_outlined,
      _ => null,
    };
    final tone = state == 'Completed workout'
        ? colors.primary
        : state == 'Missed scheduled workout'
        ? colors.error.withValues(alpha: .75)
        : colors.onSurfaceVariant;
    final callback = activity?.isCompleted == true ? onCompletedDate : null;
    final description = [
      if (state != 'No activity data' || !calorieGoalAchieved) state,
      if (calorieGoalAchieved) 'Calorie goal achieved',
    ].join(', ');
    return Semantics(
      key: ValueKey('month-day-${date.toIso8601String().split('T').first}'),
      label:
          '$monthName ${date.day}, ${date.year}${current ? ', Today' : ''}, $description',
      selected: current,
      button: callback == null ? null : true,
      onTap: callback == null ? null : () => callback(date),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: callback == null
            ? HitTestBehavior.deferToChild
            : HitTestBehavior.opaque,
        onTap: callback == null ? null : () => callback(date),
        child: Container(
          key: ValueKey(
            'month-outline-${date.toIso8601String().split('T').first}',
          ),
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: current
                ? Border.all(
                    color: highlightColor.withValues(alpha: .45),
                    width: .8,
                  )
                : null,
            color: current ? highlightColor.withValues(alpha: .06) : null,
            boxShadow: current && surfaces.selectionGlowOpacity > 0
                ? [
                    BoxShadow(
                      color: highlightColor.withValues(
                        alpha: surfaces.selectionGlowOpacity,
                      ),
                      blurRadius: 8,
                      spreadRadius: .5,
                    ),
                  ]
                : null,
          ),
          // A missing activity indicator must not reserve space below the date.
          // Center the number in the full cell and overlay explicit activity at
          // its bottom edge, independently of the outline and text constraints.
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${date.day}',
                    key: ValueKey(
                      'month-number-${date.toIso8601String().split('T').first}',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      height: 1.15,
                      fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                      color: current
                          ? colors.onSurface
                          : colors.onSurfaceVariant.withValues(
                              alpha: future ? .6 : 1,
                            ),
                    ),
                  ),
                ),
              ),
              if (indicator != null || calorieGoalAchieved)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: .5,
                  height: 4,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (indicator != null)
                        Icon(
                          indicator,
                          key: ValueKey('activity-state-${date.day}'),
                          size: 4,
                          color: tone,
                        ),
                      if (indicator != null && calorieGoalAchieved)
                        const SizedBox(width: 2),
                      if (calorieGoalAchieved)
                        Icon(
                          Icons.circle,
                          key: ValueKey(
                            'nutrition-goal-${date.toIso8601String().split('T').first}',
                          ),
                          size: 4,
                          color: calorieGoalColor,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
