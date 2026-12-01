import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/models/workout_record_details.dart';
import 'package:digigym/models/workout_schedule_day.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/workout_history_screen.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/services/workout_start_preference.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/digigym_workout_theme.dart';
import 'package:digigym/theme/digigym_dot_typography.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/daily_overview_card.dart';
import 'package:digigym/widgets/digigym_atmospheric_background.dart';
import 'package:digigym/widgets/digigym_dialog.dart';
import 'package:digigym/widgets/dot_matrix_text.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/monthly_activity_calendar.dart';
import 'package:digigym/widgets/recommended_workout_glass_card.dart';
import 'package:digigym/widgets/workout_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'fit_115_flows_test.dart'
    show FitApi, secondAccountId, completionTime, visibleTap;
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'workouts_screen_test.dart' as workout;

Finder key(String value) => find.byKey(ValueKey(value));
final countdown = key('workout-countdown');
final countdownGlyphs = find.descendant(
  of: countdown,
  matching: find.byType(DotMatrixText),
);
final recommendation = find.byType(RecommendedWorkoutGlassCard);
final startButton = key('start-live-workout');
final confirmStart = key('confirm-workout-start');
final skipStartConfirmation = key('skip-workout-start-confirmation');
final confirmDiscard = key('confirm-workout-discard');
final resumeLabel = find.descendant(
  of: key('pause-resume-workout'),
  matching: find.text('Resume'),
);

String countdownDigits(WidgetTester t) => t
    .widgetList<DotMatrixText>(countdownGlyphs)
    .map((dots) => dots.text)
    .join();
List<Rect> controlBounds(WidgetTester t) => [
  for (final name in [
    'pause-resume-workout',
    'finish-workout',
    'discard-workout',
  ])
    t.getRect(key(name)).shift(-t.getTopLeft(recommendation)),
];
List<Rect> countdownBounds(WidgetTester t) => [
  for (var i = 0; i < countdownGlyphs.evaluate().length; i++)
    t.getRect(countdownGlyphs.at(i)).shift(-t.getTopLeft(countdown)),
];

// A live countdown schedules frames continuously. Avoid scrolling other tab
// viewports when the requested control is already visible.
Future<void> tapWithCountdown(WidgetTester t, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) await t.ensureVisible(target);
  await t.pump();
  await t.tap(target);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> startWorkout(WidgetTester t) async {
  await visibleTap(t, startButton);
  await tapWithCountdown(t, confirmStart);
}

void expectWorkoutConfirmationMaterial(WidgetTester t) {
  final dialog = find.byType(DigiGymDialog);
  final glass = find.descendant(
    of: dialog,
    matching: find.byType(DashboardGlassCard),
  );
  final surface = t.widget<DashboardGlassCard>(glass);
  final reference = DigiGymDashboardTheme.bmiDialog(
    DigiGymDashboardTheme.content(
      DigiGymDashboardTheme.resolve(Theme.of(t.element(dialog))),
    ),
  ).extension<DigiGymSurfaces>()!;
  expect(surface.backdropSigma, reference.bmiBackdropSigma);
  expect(surface.surfaceOpacity, reference.bmiSurfaceOpacity);
  expect(
    find.descendant(of: glass, matching: find.byType(BackdropFilter)),
    findsOneWidget,
  );
}

Finder navigationTab(String name) => find.descendant(
  of: find.byType(FloatingBottomNavigationBar),
  matching: find.text(name),
);

/// Current Home uses checklist/confirmed-history progress. Retained timed
/// sessions still use this real component; test it without obsolete Home cards.
class TimerFixture {
  TimerFixture({
    UserProfile? user,
    MemoryScheduleStorage? sessions,
    MemoryScheduleStorage? preferences,
  }) : user = user ?? workout.profile(),
       sessions = sessions ?? MemoryScheduleStorage(),
       preferences = preferences ?? MemoryScheduleStorage() {
    api.restoredProfile = this.user;
    session = WorkoutSessionController(
      accountId: this.user.accountId!,
      api: api,
      storage: this.sessions,
      monotonicNow: () => elapsed,
    );
    preference = WorkoutStartPreference(
      accountId: this.user.accountId!,
      storage: this.preferences,
    );
  }
  final UserProfile user;
  final api = FitApi();
  final MemoryScheduleStorage sessions;
  final MemoryScheduleStorage preferences;
  late final WorkoutSessionController session;
  late final WorkoutStartPreference preference;
  Duration elapsed = Duration.zero;
  bool closed = false;
  WorkoutPlan get plan => WorkoutPlan.forUser(user);
  Future<void> initialize() => session.initialize();
  void dispose() {
    if (!closed) {
      closed = true;
      session.dispose();
    }
  }
}

Future<void> mountTimer(
  WidgetTester t,
  TimerFixture f, {
  TargetPlatform platform = TargetPlatform.android,
  ThemeMode mode = ThemeMode.light,
  double width = 426,
  double height = 952,
  double scale = 1,
  Widget? child,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, height);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  final base = ThemeData(platform: platform);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DigiGymWorkoutTheme.apply(
        DigiGymDashboardTheme.content(DigiGymDashboardTheme.light(base)),
      ),
      darkTheme: DigiGymWorkoutTheme.apply(
        DigiGymDashboardTheme.content(DigiGymDashboardTheme.dark(base)),
      ),
      themeMode: mode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: DuoLayout(
          sideNavigation: false,
          pose: platform == TargetPlatform.iOS ? DuoPose.closedPortrait : null,
          navigationRegions: platform == TargetPlatform.iOS
              ? DuoNavigationRegions(
                  size: Size(width, height),
                  safeArea: EdgeInsets.zero,
                  edge: DuoNavigationEdge.right,
                  display: DuoDisplay.outer,
                  occlusions: const [],
                )
              : null,
          child: child!,
        ),
      ),
      home:
          child ??
          DigiGymAtmosphericBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                title: const Text('Workout'),
                actions: [
                  Builder(
                    builder: (context) => IconButton(
                      tooltip: 'Workout History',
                      icon: const Icon(Icons.history),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkoutHistoryScreen(
                            api: f.api,
                            session: f.session,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: WorkoutOverview(
                  plan: f.plan,
                  session: f.session,
                  startPreference: f.preference,
                  onViewExercises: () {},
                ),
              ),
            ),
          ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'retained timer preserves timing, pause, overtime and confirmed history on ${platform.name}',
      (t) async {
        final f = TimerFixture();
        addTearDown(f.dispose);
        await f.initialize();
        await mountTimer(t, f, platform: platform);
        expect(f.session.phase, isNull);
        final planned = Duration(seconds: f.plan.estimatedSeconds);
        await visibleTap(t, startButton);
        expectWorkoutConfirmationMaterial(t);
        expect(
          find.textContaining("You're about to begin ${f.plan.title}."),
          findsOneWidget,
        );
        await tapWithCountdown(t, confirmStart);
        expect(countdownDigits(t), '${formatWorkoutTime(planned)}.00');
        final bounds = countdownBounds(t);
        final controls = controlBounds(t);
        final cardSize = t.getSize(recommendation);
        final glyphs = t.widgetList<DotMatrixText>(countdownGlyphs).toList();
        expect(glyphs, hasLength(8));
        expect(glyphs.map((g) => g.fillRatio), everyElement(.84));
        expect(
          glyphs.map((g) => g.softenedDigits),
          everyElement(DigiGymDotTypography.softenedDigits),
        );
        expect(
          glyphs.map((g) => g.color),
          everyElement(DigiGymSurfaces.of(t.element(countdown)).numeralInk),
        );
        expect(controls.first.center.dy, controls[1].center.dy);
        expect(controls.last.top, greaterThanOrEqualTo(controls.first.bottom));
        for (final rect in controls) {
          expect(rect.shortestSide, greaterThanOrEqualTo(48));
        }
        f.elapsed = const Duration(seconds: 59, milliseconds: 370);
        await t.pump(const Duration(milliseconds: 16));
        expect(
          countdownDigits(t),
          '${formatWorkoutTime(planned - f.elapsed)}.63',
        );
        expect(
          countdownBounds(t),
          bounds.map((rect) => rectMoreOrLessEquals(rect, epsilon: .01)),
        );
        expect(f.api.completionCalls, 0);
        await tapWithCountdown(t, key('pause-resume-workout'));
        expect(resumeLabel, findsOneWidget);
        final paused = countdownDigits(t);
        f.elapsed += const Duration(minutes: 9);
        await t.pump(const Duration(seconds: 1));
        expect(countdownDigits(t), paused);
        expect(controlBounds(t), controls);
        expect(t.getSize(recommendation), cardSize);
        await tapWithCountdown(t, key('pause-resume-workout'));
        f.elapsed +=
            planned -
            const Duration(seconds: 59, milliseconds: 370) +
            const Duration(seconds: 2, milliseconds: 340);
        await t.pump(const Duration(milliseconds: 16));
        expect(countdownDigits(t), '00:02.34');
        expect(
          find.descendant(of: countdown, matching: find.text('+')),
          findsOneWidget,
        );
        expect(f.api.completionCalls, 0);
        await tapWithCountdown(t, key('finish-workout'));
        expect(f.api.completionCalls, 1);
        expect(f.api.recordedDays, [completionTime]);
        expect(
          WorkoutRecordDetails.decode(f.api.history.single.details).activeTime,
          planned + const Duration(seconds: 2, milliseconds: 340),
        );
        expect(find.text('Workout saved'), findsOneWidget);
        await visibleTap(t, find.byTooltip('Workout History'));
        expect(find.byType(WorkoutHistoryScreen), findsOneWidget);
        await visibleTap(t, find.text(f.plan.title));
        expect(
          find.text(
            'Active time: ${formatWorkoutTime(planned + const Duration(seconds: 2, milliseconds: 340))}',
          ),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
        f.dispose();
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'current timer component goldens ${platform.name} ${mode.name}',
        (t) async {
          final f = TimerFixture();
          addTearDown(f.dispose);
          await f.initialize();
          final shadows = debugDisableShadows;
          debugDisableShadows = false;
          try {
            await mountTimer(t, f, platform: platform, mode: mode);
            final path = 'goldens/workout_${mode.name}_integrated_timer';
            Future<void> capture(String state) => expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('${path}_${state}_${platform.name}.png'),
            );
            await capture('ready');
            await visibleTap(t, startButton);
            await capture('confirm_start');
            await tapWithCountdown(t, confirmStart);
            f.elapsed = const Duration(seconds: 12, milliseconds: 340);
            await t.pump(const Duration(milliseconds: 16));
            await capture('running');
            await tapWithCountdown(t, key('discard-workout'));
            await capture('confirm_discard');
            await tapWithCountdown(t, find.text('Keep Workout'));
            f.session.pause();
            expect(f.api.completionCalls, 0);
            expect(t.takeException(), isNull);
          } finally {
            debugDisableShadows = shadows;
            f.dispose();
            await t.pumpWidget(const SizedBox());
          }
        },
      );
    }
  }

  testWidgets(
    'retained countdown and controls remain accessible on a narrow screen at 3x text',
    (t) async {
      final f = TimerFixture();
      addTearDown(f.dispose);
      await f.initialize();
      await mountTimer(t, f, width: 320, height: 740, scale: 3);
      await startWorkout(t);
      expect(t.getSize(countdown).width, lessThanOrEqualTo(280));
      final running = controlBounds(t);
      for (final rect in running) {
        expect(rect.shortestSide, greaterThanOrEqualTo(48));
      }
      await tapWithCountdown(t, key('pause-resume-workout'));
      expect(controlBounds(t), running);
      expect(resumeLabel, findsOneWidget);
      await tapWithCountdown(t, key('discard-workout'));
      await tapWithCountdown(t, confirmDiscard);
      expect(countdown, findsNothing);
      expect(f.api.completionCalls, 0);
      expect(t.takeException(), isNull);
      f.dispose();
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('reopened timer restores its paused checkpoint', (t) async {
    final storage = MemoryScheduleStorage();
    final first = TimerFixture(sessions: storage);
    addTearDown(first.dispose);
    await first.initialize();
    await mountTimer(t, first);
    await startWorkout(t);
    first.elapsed = const Duration(seconds: 14, milliseconds: 210);
    await t.pump(const Duration(milliseconds: 16));
    final checkpoint = countdownDigits(t);
    await first.session.prepareLogout();
    first.dispose();
    await t.pumpWidget(const SizedBox());
    final second = TimerFixture(sessions: storage);
    addTearDown(second.dispose);
    await second.initialize();
    await mountTimer(t, second);
    expect(resumeLabel, findsOneWidget);
    expect(countdownDigits(t), checkpoint);
    second.elapsed = const Duration(minutes: 1);
    await t.pump(const Duration(seconds: 1));
    expect(countdownDigits(t), checkpoint);
    await tapWithCountdown(t, key('pause-resume-workout'));
    second.elapsed += const Duration(milliseconds: 120);
    await t.pump(const Duration(milliseconds: 16));
    expect(
      second.session.elapsed,
      const Duration(seconds: 14, milliseconds: 330),
    );
    expect(second.api.completionCalls, 0);
    second.dispose();
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('discard is confirmed and clears only the pending local timer', (
    t,
  ) async {
    final f = TimerFixture();
    addTearDown(f.dispose);
    await f.initialize();
    await mountTimer(t, f);
    await startWorkout(t);
    await tapWithCountdown(t, key('discard-workout'));
    expectWorkoutConfirmationMaterial(t);
    await tapWithCountdown(t, find.text('Keep Workout'));
    expect(countdown, findsOneWidget);
    await tapWithCountdown(t, key('discard-workout'));
    await tapWithCountdown(t, confirmDiscard);
    expect(countdown, findsNothing);
    expect(f.session.phase, isNull);
    expect(f.sessions.values, isEmpty);
    expect(f.api.completionCalls, 0);
    f.dispose();
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'confirmation opt-out remains account scoped and resets through Profile',
    (t) async {
      final preferences = MemoryScheduleStorage();
      final f = TimerFixture(preferences: preferences);
      addTearDown(f.dispose);
      await f.initialize();
      await mountTimer(t, f);
      await visibleTap(t, startButton);
      await visibleTap(t, skipStartConfirmation);
      await visibleTap(t, key('cancel-workout-start'));
      expect(preferences.writes, 0);
      expect(f.sessions.writes, 0);
      await visibleTap(t, startButton);
      await visibleTap(t, skipStartConfirmation);
      final confirm = t.widget<FilledButton>(confirmStart).onPressed!;
      confirm();
      confirm();
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(f.sessions.writes, 1);
      expect(preferences.writes, 1);
      await tapWithCountdown(t, key('discard-workout'));
      await tapWithCountdown(t, confirmDiscard);
      final other = TimerFixture(
        user: UserProfile(
          accountId: secondAccountId,
          name: 'Second test user',
          email: 'second@example.test',
        ),
        preferences: preferences,
      );
      addTearDown(other.dispose);
      await other.initialize();
      await mountTimer(t, other);
      await visibleTap(t, startButton);
      expect(confirmStart, findsOneWidget);
      expect(t.widget<CheckboxListTile>(skipStartConfirmation).value, isFalse);
      await visibleTap(t, key('cancel-workout-start'));
      await mountTimer(t, f);
      await tapWithCountdown(t, startButton);
      expect(confirmStart, findsNothing);
      expect(countdown, findsOneWidget);
      await tapWithCountdown(t, key('discard-workout'));
      await tapWithCountdown(t, confirmDiscard);
      await mountTimer(
        t,
        f,
        child: ProfilePage(
          user: f.user,
          api: f.api,
          onLogout: () async {},
          onUpdateProfile: (_) {},
          workoutStartPreference: f.preference,
        ),
      );
      await visibleTap(t, key('profile-menu-preferences'));
      final toggle = key('confirm-before-starting-workouts');
      expect(t.widget<SwitchListTile>(toggle).value, isFalse);
      await visibleTap(t, toggle);
      expect(t.widget<SwitchListTile>(toggle).value, isTrue);
      expect(preferences.values, isEmpty);
      await mountTimer(t, f);
      await visibleTap(t, startButton);
      expect(confirmStart, findsOneWidget);
      expect(t.takeException(), isNull);
      f.dispose();
      other.dispose();
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'current Home uses confirmed records, not timer elapsed time, and history deletion refreshes the calendar',
    (t) async {
      final f = integration.IntegrationFixture();
      await integration.mount(t, f, const Size(426, 952));
      await integration.destination(t, 1);
      final screen = t.widget<WorkoutsScreen>(find.byType(WorkoutsScreen));
      final plan = screen.schedule!
          .week(user: screen.user, date: integration.today)
          .singleWhere((day) => day.date == workoutLocalDate(integration.today))
          .plan!;
      final session = screen.session!;
      expect(startButton, findsNothing);
      expect(countdown, findsNothing);
      session.start(plan);
      await t.pump();
      await integration.destination(t, 0);
      DailyOverviewCard overview() =>
          t.widget<DailyOverviewCard>(find.byType(DailyOverviewCard));
      expect(overview().data.workoutProgress, 0);
      await t.pump(const Duration(seconds: 3));
      expect(overview().data.workoutProgress, 0);
      await session.finish();
      await t.pumpAndSettle();
      // The fake backend returns its fixed receipt date; Home must not invent a
      // completion on a different local day just because this session finished.
      expect(overview().data.workoutProgress, 0);
      expect(f.api.history, hasLength(1));
      final recorded = workoutLocalDate(f.api.history.single.completedAt);
      final calendar = find.byType(MonthlyActivityCalendar);
      await t.ensureVisible(calendar);
      await t.pumpAndSettle();
      await visibleTap(
        t,
        key('month-day-${recorded.toIso8601String().split('T').first}'),
      );
      expect(find.byType(WorkoutHistoryScreen), findsOneWidget);
      expect(
        t.widget<WorkoutHistoryScreen>(find.byType(WorkoutHistoryScreen)).day,
        recorded,
      );
      await t.longPress(find.text(plan.title));
      await t.pumpAndSettle();
      await visibleTap(t, find.byTooltip('Delete selected workouts'));
      await visibleTap(t, key('confirm-delete-workouts'));
      expect(f.api.history, isEmpty);
      expect(find.text('No workouts recorded on this day.'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('calendar browses earlier months and selects only saved dates', (
    t,
  ) async {
    final selected = <DateTime>[];
    final earlier = DateTime(2026, 10, 31);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthlyActivityCalendar(
            clock: () => DateTime(2026, 11, 1, 3),
            days: [WorkoutScheduleDay(date: earlier, isCompleted: true)],
            onCompletedDate: selected.add,
          ),
        ),
      ),
    );
    expect(find.text('NOV'), findsOneWidget);
    await t.tap(find.byTooltip('Previous activity month'));
    await t.pumpAndSettle();
    expect(find.text('OCT'), findsOneWidget);
    await t.tap(key('month-day-2026-10-30'));
    expect(selected, isEmpty);
    await t.tap(key('month-day-2026-10-31'));
    expect(selected, [earlier]);
    await t.tap(find.byTooltip('Next activity month'));
    await t.pumpAndSettle();
    expect(find.text('NOV'), findsOneWidget);
  });
}
