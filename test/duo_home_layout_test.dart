import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/utils/calorie_format.dart';
import 'package:digigym/utils/measurement_units.dart';
import 'package:digigym/widgets/daily_streak_indicator.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/digigym_brand_logo.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/segmented_progress_ring.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:digigym/widgets/stat_card.dart';
import 'package:digigym/widgets/weekly_workout_schedule.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' show FitApi, app, visibleTap;
import 'live_workout_ui_test.dart' show startWorkout, tapWithCountdown;
import 'support/memory_schedule_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

const closed = (
  size: Size(466, 678),
  padding: FakeViewPadding(right: 84, bottom: 34),
);
const innerLandscape = (
  size: Size(951, 669),
  padding: FakeViewPadding(right: 84, bottom: 34),
);
const innerPortrait = (
  size: Size(669, 951),
  padding: FakeViewPadding(top: 82, bottom: 34),
);
const closedLandscape = (
  size: Size(678, 466),
  padding: FakeViewPadding(left: 84, bottom: 34),
);
const closedLandscapeRight = (
  size: Size(678, 466),
  padding: FakeViewPadding(right: 84, bottom: 34),
);

const rightRegions = DuoNavigationRegions(
  size: Size(951, 669),
  safeArea: EdgeInsets.only(right: 84, bottom: 34),
  edge: DuoNavigationEdge.right,
  display: DuoDisplay.inner,
  occlusions: [Rect.fromLTWH(867, 0, 84, 124)],
);

const leftRegions = DuoNavigationRegions(
  size: Size(678, 466),
  safeArea: EdgeInsets.only(left: 84, bottom: 34),
  edge: DuoNavigationEdge.left,
  display: DuoDisplay.outer,
  occlusions: [Rect.fromLTWH(0, 0, 84, 82)],
);

const outerPortraitRegions = DuoNavigationRegions(
  size: Size(466, 678),
  safeArea: EdgeInsets.only(right: 84, bottom: 34),
  edge: DuoNavigationEdge.right,
  display: DuoDisplay.outer,
  occlusions: [
    Rect.fromLTWH(1199 / 3, 88 / 3, 37, 37),
    Rect.fromLTWH(382, 0, 84, 174),
  ],
);

const outerLandscapeRightRegions = DuoNavigationRegions(
  size: Size(678, 466),
  safeArea: EdgeInsets.only(right: 84, bottom: 34),
  edge: DuoNavigationEdge.right,
  display: DuoDisplay.outer,
  occlusions: [
    Rect.fromLTWH(1835 / 3, 1199 / 3, 37, 37),
    Rect.fromLTWH(594, 384, 84, 82),
  ],
);

const innerPortraitRegions = DuoNavigationRegions(
  size: Size(669, 951),
  safeArea: EdgeInsets.only(top: 82, bottom: 34),
  edge: null,
  display: DuoDisplay.inner,
  occlusions: [Rect.fromLTWH(525, 0, 144, 82)],
);

final today = DateTime(2026, 11, 15, 12);
final progress = find.byType(DashboardProgressCard);
final schedule = find.byType(WeeklyWorkoutSchedule);
final calendar = find.byType(MonthlyActivityCalendar);
final navigation = find.byType(FloatingBottomNavigationBar);
final featuredStatistics = find.byKey(
  const ValueKey('dashboard-featured-statistics'),
);
final featuredTime = find.byKey(
  const ValueKey('dashboard-featured-workout-time'),
);
final startFromHome = find.byTooltip('Start Workout');
final stopFromHome = find.byTooltip('Stop Workout');
final monthCard = find.descendant(
  of: calendar,
  matching: find.byType(DashboardGlassCard),
);

void setViewport(
  WidgetTester tester,
  ({Size size, FakeViewPadding padding}) viewport,
) {
  tester.view.physicalSize = viewport.size;
  tester.view.padding = viewport.padding;
  tester.view.viewPadding = viewport.padding;
}

FitApi homeApi({bool includePreviousMonth = false}) {
  final api = FitApi()..streak = 3;
  final account = api.authenticatedAccountId!;
  api.workoutSchedules[account] = [0, 2, 4];
  final dates = [
    for (var day = 1; day <= 3; day++) today.subtract(Duration(days: day)),
    if (includePreviousMonth) DateTime(2026, 10, 31, 12),
    if (includePreviousMonth) DateTime(2026, 8, 31, 12),
  ];
  api.history.addAll([
    for (final (index, date) in dates.indexed)
      CompletedWorkout(
        id: index + 1,
        authUserId: UuidValue.fromString(account),
        workoutName: 'Full Body Strength',
        durationMinutes: 24,
        details: '[]',
        completedAt: date.toUtc(),
      ),
  ]);
  return api;
}

Future<void> pumpHome(
  WidgetTester tester,
  FitApi api, {
  ThemeMode mode = ThemeMode.dark,
  Duration Function()? workoutClock,
  DeviceLayoutProfile deviceProfile = DeviceLayoutProfile.iPhoneDuo,
  TargetPlatform platform = TargetPlatform.iOS,
  DuoNavigationRegions? navigationRegions = rightRegions,
  MemoryScheduleStorage? workoutPreferenceStorage,
  MemoryScheduleStorage? workoutSessionStorage,
}) async {
  await tester.pumpWidget(
    app(
      HomeScreen(
        user: api.restoredProfile!,
        deviceProfile: deviceProfile,
        navigationRegions: navigationRegions,
        api: api,
        clock: () => today,
        onLogout: () async {},
        onUpdateProfile: (_) {},
        workoutSessionStorage: workoutSessionStorage ?? MemoryScheduleStorage(),
        workoutPreferenceStorage:
            workoutPreferenceStorage ?? MemoryScheduleStorage(),
        workoutMonotonicNow: workoutClock,
      ),
      platform: platform,
      mode: mode,
    ),
  );
  await tester.pumpAndSettle();
}

Finder tab(String label) =>
    find.descendant(of: navigation, matching: find.bySemanticsLabel(label));

void main() {
  setUpAll(loadWorkoutVisualFonts);

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.single;
    view.devicePixelRatio = 1;
    addTearDown(view.resetDevicePixelRatio);
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetPadding);
    addTearDown(view.resetViewPadding);
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    for (final (pose, viewport) in [
      ('closed', closed),
      ('inner_landscape', innerLandscape),
      ('inner_portrait', innerPortrait),
    ]) {
      testWidgets('Duo Home golden $pose ${mode.name}', (tester) async {
        setViewport(tester, viewport);
        final shadows = debugDisableShadows;
        debugDisableShadows = false;
        try {
          await pumpHome(
            tester,
            homeApi(),
            mode: mode,
            navigationRegions: switch (pose) {
              'closed' => outerPortraitRegions,
              'inner_portrait' => innerPortraitRegions,
              _ => rightRegions,
            },
          );
          final home = tester.element(find.byType(HomeScreen));
          await tester.runAsync(() async {
            await Future.wait([
              precacheImage(
                AssetImage(
                  DigiGymBrandLogo.assetName(
                    DigiGymLogoLayout.horizontal,
                    mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
                  ),
                ),
                home,
              ),
              precacheImage(
                const AssetImage('assets/images/digigym_workout_icon.png'),
                home,
              ),
            ]);
          });
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/duo_home_${pose}_${mode.name}.png'),
          );
        } finally {
          debugDisableShadows = shadows;
        }
      });
    }
  }

  testWidgets('Duo Home features progress, activity and three metric cards', (
    tester,
  ) async {
    setViewport(tester, innerLandscape);
    final api = homeApi(includePreviousMonth: true);
    await pumpHome(tester, api);
    final progressRect = tester.getRect(progress);
    final scheduleRect = tester.getRect(schedule);
    final calendarRect = tester.getRect(calendar);
    expect(find.text("Today's Progress"), findsOneWidget);
    final ring = find.byType(SegmentedProgressRing);
    expect(tester.getSize(ring), const Size.square(196));
    expect(
      tester.getTopLeft(featuredTime).dy,
      greaterThan(tester.getBottomRight(ring).dy),
    );
    expect(
      tester.widget<StatCard>(featuredTime).value,
      '${api.restoredProfile!.workoutTime} min',
    );
    expect(
      find.descendant(of: progress, matching: featuredTime),
      findsOneWidget,
    );
    expect(scheduleRect.top, progressRect.top);
    expect(scheduleRect.left, greaterThan(progressRect.right));
    expect(scheduleRect.width, greaterThan(progressRect.width));
    expect(calendarRect.left, scheduleRect.left);
    expect(calendarRect.right, lessThan(innerLandscape.size.width - 84));
    expect(calendarRect.right, lessThan(tester.getTopLeft(navigation).dx));
    expect(calendarRect.bottom, lessThan(innerLandscape.size.height));
    expect(tester.getRect(monthCard).bottom, closeTo(progressRect.bottom, .01));
    expect(
      tester.getTopLeft(featuredTime).dx,
      closeTo(progressRect.left + 16, .01),
    );
    final weekCard = find.descendant(
      of: schedule,
      matching: find.byType(DashboardGlassCard),
    );
    expect(
      find.descendant(of: weekCard, matching: find.text('Your Week')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: weekCard, matching: find.text('See All')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: monthCard, matching: find.text('Monthly Activity')),
      findsOneWidget,
    );
    final divider = find.byKey(const ValueKey('duo-week-header-divider'));
    expect(
      tester.getTopLeft(divider).dy,
      greaterThan(tester.getBottomRight(find.text('Your Week')).dy),
    );
    expect(
      tester.getTopLeft(divider).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('week-day-2026-11-15'))).dy,
      ),
    );
    expect(tester.getSize(startFromHome), const Size.square(53));
    expect(
      tester.getRect(startFromHome).left,
      greaterThan(tester.getRect(featuredTime).right),
    );
    final metricsRect = tester.getRect(featuredStatistics);
    expect(metricsRect.width, 800);
    expect(metricsRect.top, greaterThan(progressRect.bottom));
    expect(metricsRect.top, greaterThan(calendarRect.bottom));
    expect(metricsRect.bottom, lessThan(innerLandscape.size.height - 34));
    expect(metricsRect.right, lessThan(tester.getTopLeft(navigation).dx));

    final profile = api.restoredProfile!;
    final cards = find.descendant(
      of: featuredStatistics,
      matching: find.byType(DashboardGlassCard),
    );
    expect(cards, findsNWidgets(3));
    final base = tester.getRect(cards.first);
    for (var index = 0; index < 3; index++) {
      final card = tester.getRect(cards.at(index));
      expect(card.top, base.top);
      expect(card.height, base.height);
      expect(
        card.left,
        closeTo(base.left + index * (base.width + DuoLayout.columnGap), .01),
      );
    }
    final values = tester.widgetList<DashboardNumber>(
      find.descendant(
        of: featuredStatistics,
        matching: find.byType(DashboardNumber),
      ),
    );
    expect(values.map((value) => value.value), [
      CalorieFormat.format(profile.estimatedCalories),
      MeasurementUnits.formatWeight(profile.weight),
      profile.bmi.toStringAsFixed(1),
    ]);
    expect(
      values.every((value) => value.dotted && value.statisticTypography),
      isTrue,
    );

    await visibleTap(tester, find.byKey(const ValueKey('week-day-2026-11-15')));
    expect(find.text('Sunday · 11/15'), findsOneWidget);
    await visibleTap(tester, find.text('Close'));

    await visibleTap(tester, find.byTooltip('Previous activity month'));
    expect(find.text('OCT'), findsOneWidget);

    for (final viewport in [closed, innerPortrait, innerLandscape]) {
      setViewport(tester, viewport);
      await tester.pumpAndSettle();
      expect(find.text('OCT'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (viewport != innerLandscape) {
        expect(featuredStatistics, findsNothing);
        expect(tester.getTopLeft(schedule).dx, tester.getTopLeft(progress).dx);
        expect(tester.getTopLeft(schedule).dy, greaterThan(progressRect.top));
      }
    }
    for (var step = 0; step < 2; step++) {
      await visibleTap(tester, find.byTooltip('Previous activity month'));
    }
    expect(find.text('AUG'), findsOneWidget);
    expect(
      tester.getRect(monthCard).bottom,
      closeTo(tester.getRect(progress).bottom, .01),
    );
    expect(
      find.byKey(const ValueKey('month-number-2026-08-31')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'Duo Home integrates the 17.3-point card headings in ${mode.name}',
      (tester) async {
        setViewport(tester, innerLandscape);
        await pumpHome(tester, homeApi(), mode: mode);
        for (final heading in [
          "Today's Progress",
          'Your Week',
          'Monthly Activity',
        ]) {
          final style = tester.widget<Text>(find.text(heading)).style!;
          expect(style.fontSize, 17.3);
          expect(style.fontWeight, FontWeight.w600);
        }
        final weekday = find.byKey(const ValueKey('week-label-2026-11-16'));
        final monthWeekday = find.byKey(const ValueKey('month-weekday-0'));
        final date = find.byKey(const ValueKey('month-number-2026-11-16'));
        final colors = Theme.of(tester.element(monthWeekday)).colorScheme;
        final expected = mode == ThemeMode.light
            ? colors.onSurface
            : colors.onSurfaceVariant;
        expect(tester.widget<Text>(weekday).style?.color, expected);
        expect(tester.widget<Text>(monthWeekday).style?.color, expected);
        expect(tester.widget<Text>(date).style?.color, isNot(colors.onSurface));
        final expandedRowGap =
            tester
                .getCenter(
                  find.byKey(const ValueKey('month-number-2026-11-22')),
                )
                .dy -
            tester.getCenter(date).dy;

        setViewport(tester, innerPortrait);
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(weekday).style?.color, expected);
        expect(tester.widget<Text>(monthWeekday).style?.color, expected);
        expect(tester.widget<Text>(find.text('Your Week')).style?.fontSize, 20);
        expect(startFromHome, findsNothing);
        final portraitRowGap =
            tester
                .getCenter(
                  find.byKey(const ValueKey('month-number-2026-11-22')),
                )
                .dy -
            tester.getCenter(date).dy;
        expect(expandedRowGap, greaterThan(portraitRowGap));
      },
    );
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'Shared Light calendar styling keeps the selected day green on ${platform.name}',
      (tester) async {
        setViewport(tester, closed);
        await pumpHome(
          tester,
          homeApi(),
          deviceProfile: DeviceLayoutProfile.standard,
          platform: platform,
          mode: ThemeMode.light,
        );
        final currentLabel = find.byKey(
          const ValueKey('week-label-2026-11-15'),
        );
        final restLabel = find.byKey(const ValueKey('week-label-2026-11-16'));
        final badge = find.byKey(const ValueKey('week-badge-2026-11-15'));
        final theme = Theme.of(tester.element(currentLabel));
        final accent = DigiGymSurfaces.of(tester.element(currentLabel)).accent;
        expect(tester.widget<Text>(currentLabel).style?.color, accent);
        expect(
          tester.widget<Text>(restLabel).style?.color,
          theme.colorScheme.onSurface,
        );
        final decoration =
            tester.widget<Container>(badge).decoration! as BoxDecoration;
        expect(decoration.color, accent.withValues(alpha: .08));
        expect(
          (decoration.border! as Border).top.color,
          accent.withValues(alpha: .65),
        );
        expect(decoration.boxShadow, isNotEmpty);
        final artwork = find.descendant(
          of: badge,
          matching: find.byType(DigiGymIlluminatedGlyph),
        );
        final glyph = tester.widget<DigiGymIlluminatedGlyph>(artwork);
        final icon = glyph.child as Icon;
        expect(glyph.solid, isFalse);
        expect(icon.icon, Icons.accessibility_new_outlined);
        expect(icon.color, accent);
        expect(icon.size, tester.getSize(badge).width * .5);
        expect(
          find.descendant(of: badge, matching: find.byType(DigiGymGlyphGlow)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: badge,
            matching: find.byType(DigiGymGlyphHighlight),
          ),
          findsOneWidget,
        );
        final timeIcon = find.descendant(
          of: find.byKey(const ValueKey('dashboard-workout-action')),
          matching: find.byType(SoftGlowIcon),
        );
        expect(tester.widget<SoftGlowIcon>(timeIcon).color, accent);
        expect(tester.widget<SoftGlowIcon>(timeIcon).solid, isFalse);
        expect(
          find.descendant(
            of: timeIcon,
            matching: find.byType(DigiGymGlyphHighlight),
          ),
          findsOneWidget,
        );
        final flame = find.descendant(
          of: find.byKey(const ValueKey('dashboard-calories-action')),
          matching: find.byType(SoftGlowIcon),
        );
        expect(
          tester.widget<SoftGlowIcon>(flame).color,
          SoftGlowIcon.lightCalorieFlame,
        );
        final weekday = find.byKey(const ValueKey('month-weekday-0'));
        expect(
          tester.widget<Text>(weekday).style?.color,
          theme.colorScheme.onSurface,
        );
        expect(
          find.descendant(
            of: monthCard,
            matching: find.text('Monthly Activity'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('duo-week-header-divider')),
          findsNothing,
        );
      },
    );
  }

  testWidgets(
    'Duo Home Play reuses confirmation and starts a single shared session',
    (tester) async {
      setViewport(tester, innerLandscape);
      final api = homeApi();
      var elapsed = Duration.zero;
      await pumpHome(tester, api, workoutClock: () => elapsed);
      final dashboard = tester.widget<DashboardPage>(
        find.byType(DashboardPage),
      );
      final session = dashboard.session!;

      await visibleTap(tester, startFromHome);
      expect(find.text('Start Workout?'), findsOneWidget);
      await visibleTap(
        tester,
        find.byKey(const ValueKey('cancel-workout-start')),
      );
      expect(session.phase, isNull);
      expect(startFromHome, findsOneWidget);

      final playPosition = tester.getCenter(startFromHome);
      await tester.tapAt(playPosition);
      await tester.tapAt(playPosition);
      await tester.pumpAndSettle();
      expect(find.text('Start Workout?'), findsOneWidget);
      await visibleTap(
        tester,
        find.byKey(const ValueKey('confirm-workout-start')),
      );
      expect(session.phase, WorkoutSessionPhase.running);
      expect(session.title, WorkoutPlan.forUser(api.restoredProfile!).title);
      expect(startFromHome, findsNothing);
      expect(stopFromHome, findsOneWidget);
      expect(
        tester.getRect(stopFromHome),
        Rect.fromCenter(center: playPosition, width: 53, height: 53),
      );
      elapsed = const Duration(seconds: 19);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<StatCard>(featuredTime).value, '00:19');
      expect(
        tester.getTopLeft(featuredTime).dx,
        closeTo(tester.getTopLeft(progress).dx + 16, .01),
      );
      final dumbbell = tester.widget<SoftGlowIcon>(
        find.descendant(of: featuredTime, matching: find.byType(SoftGlowIcon)),
      );
      expect(dumbbell.solid, isFalse);
      expect(dumbbell.color, DigiGymDarkColors.softGreen);

      await visibleTap(tester, stopFromHome);
      expect(find.text('Discard workout?'), findsOneWidget);
      await visibleTap(tester, find.text('Keep Workout'));
      expect(session.phase, WorkoutSessionPhase.running);
      expect(session.elapsed, elapsed);

      await tapWithCountdown(tester, tab('Workout'));
      final workout = tester.widget<WorkoutsScreen>(
        find.byType(WorkoutsScreen),
      );
      expect(workout.session, same(session));
      expect(workout.startPreference, same(dashboard.startPreference));
      await tapWithCountdown(
        tester,
        find.byKey(const ValueKey('pause-resume-workout')),
      );
      await visibleTap(tester, tab('Home'));
      expect(session.phase, WorkoutSessionPhase.paused);
      expect(startFromHome, findsNothing);
      expect(stopFromHome, findsOneWidget);
      expect(tester.widget<StatCard>(featuredTime).value, '00:19');
      await visibleTap(tester, stopFromHome);
      await visibleTap(tester, find.text('Keep Workout'));
      expect(session.phase, WorkoutSessionPhase.paused);
      expect(session.elapsed, elapsed);
      await visibleTap(tester, stopFromHome);
      await visibleTap(
        tester,
        find.byKey(const ValueKey('confirm-workout-discard')),
      );
      expect(session.phase, isNull);
      expect(stopFromHome, findsNothing);
      expect(startFromHome, findsOneWidget);
      expect(api.completionCalls, 0);
    },
  );

  testWidgets('Duo Home Play honors the saved confirmation opt-out', (
    tester,
  ) async {
    setViewport(tester, innerLandscape);
    final api = homeApi();
    final storage = MemoryScheduleStorage();
    await WorkoutStartPreference(
      accountId: api.authenticatedAccountId!,
      storage: storage,
    ).setConfirmationEnabled(false);
    await pumpHome(tester, api, workoutPreferenceStorage: storage);
    final session = tester
        .widget<DashboardPage>(find.byType(DashboardPage))
        .session!;
    await visibleTap(tester, startFromHome);
    expect(find.text('Start Workout?'), findsNothing);
    expect(session.phase, WorkoutSessionPhase.running);
    expect(startFromHome, findsNothing);
  });

  testWidgets('Duo Home leaves the time aligned when Start cannot fit', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.25;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const size = Size(884, 669);
    setViewport(tester, (size: size, padding: innerLandscape.padding));
    final api = homeApi();
    api.restoredProfile!.workoutTime = 10000000;
    await pumpHome(
      tester,
      api,
      navigationRegions: const DuoNavigationRegions(
        size: size,
        safeArea: EdgeInsets.only(right: 84, bottom: 34),
        edge: DuoNavigationEdge.right,
        display: DuoDisplay.inner,
        occlusions: [Rect.fromLTWH(800, 0, 84, 124)],
      ),
    );
    expect(featuredTime, findsOneWidget);
    expect(tester.widget<StatCard>(featuredTime).value, '10000000 min');
    expect(
      tester.getTopLeft(featuredTime).dx,
      closeTo(tester.getTopLeft(progress).dx + 16, .01),
    );
    expect(startFromHome, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (label, size) in [
    ('narrow', const Size(870, 669)),
    ('short', const Size(951, 590)),
  ]) {
    testWidgets('Duo Home keeps the previous landscape layout when $label', (
      tester,
    ) async {
      setViewport(tester, (size: size, padding: innerLandscape.padding));
      await pumpHome(
        tester,
        homeApi(),
        navigationRegions: DuoNavigationRegions(
          size: size,
          safeArea: rightRegions.safeArea,
          edge: rightRegions.edge,
          display: rightRegions.display,
          occlusions: [Rect.fromLTWH(size.width - 84, 0, 84, 124)],
        ),
      );
      expect(
        tester.widget<FloatingBottomNavigationBar>(navigation).vertical,
        isTrue,
      );
      expect(featuredStatistics, findsNothing);
      expect(featuredTime, findsNothing);
      expect(
        tester.getTopLeft(schedule).dx,
        greaterThan(tester.getBottomRight(progress).dx),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Duo Home and its streak dialog handle short height at 3x text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    setViewport(tester, innerLandscape);
    await pumpHome(tester, homeApi());
    expect(tester.getTopLeft(schedule).dx, tester.getTopLeft(progress).dx);
    expect(featuredStatistics, findsNothing);

    await visibleTap(tester, find.byType(DailyStreakIndicator));
    setViewport(tester, closedLandscape);
    await tester.pumpAndSettle();
    expect(find.text('Your Workout Streak'), findsOneWidget);
    expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
    await visibleTap(tester, find.byTooltip('Close'));

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(DashboardPage),
        matching: find.byType(Scrollable),
      ),
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomRight(calendar).dy,
      lessThan(tester.getTopLeft(navigation).dy),
    );
    for (final label in ['Home', 'Workout', 'Meals', 'Groceries', 'Profile']) {
      expect(tab(label).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo Home and Workout keep the same running session on resize', (
    tester,
  ) async {
    setViewport(tester, closed);
    final api = homeApi();
    var elapsed = Duration.zero;
    await pumpHome(tester, api, workoutClock: () => elapsed);
    await visibleTap(tester, tab('Workout'));
    await startWorkout(tester);
    final session = tester
        .widget<WorkoutsScreen>(find.byType(WorkoutsScreen))
        .session!;
    elapsed = const Duration(seconds: 8);
    await tester.pump(const Duration(milliseconds: 16));
    setViewport(tester, innerLandscape);
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      tester.widget<WorkoutsScreen>(find.byType(WorkoutsScreen)).session,
      same(session),
    );
    expect(session.phase, WorkoutSessionPhase.running);

    await tapWithCountdown(tester, tab('Home'));
    expect(tester.widget<StatCard>(featuredTime).title, 'Active time');
    final ring = find.byType(SegmentedProgressRing);
    final previousProgress = tester
        .widget<SegmentedProgressRing>(ring)
        .progress;
    elapsed = const Duration(minutes: 8, seconds: 24);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<StatCard>(featuredTime).value, '08:24');
    expect(
      tester.widget<SegmentedProgressRing>(ring).progress,
      greaterThan(previousProgress),
    );
    setViewport(tester, closed);
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      tester.widget<DashboardPage>(find.byType(DashboardPage)).session,
      same(session),
    );
    expect(session.phase, WorkoutSessionPhase.running);
    expect(session.elapsed, elapsed);
    expect(featuredTime, findsNothing);
    expect(find.text('Active time'), findsOneWidget);
    expect(api.completionCalls, 0);
    expect(tester.takeException(), isNull);
  });
}
