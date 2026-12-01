import 'package:digigym/config/platform_features.dart';
import 'package:digigym/screens/grocery_screen.dart';
import 'package:digigym/screens/getting_started_screen.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/screens/nutrition_workspace.dart';
import 'package:digigym/screens/workouts_screen.dart';
import 'package:digigym/screens/saved_grocery_lists_screen.dart';
import 'package:digigym/theme/groceries_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/widgets/diary_macro_goal_cards.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:digigym/widgets/workout_streak_dialog.dart';
import 'package:digigym/widgets/profile_fitness_dashboard.dart';
import 'package:digigym/widgets/grocery_empty_state.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/workout_session_controller.dart';
import 'package:digigym/widgets/workout_session_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'recommended_workout_routines_widgets_test.dart' show verticalIn;
import 'support/mock_secure_storage.dart';
import 'support/memory_schedule_storage.dart';
import 'duo_home_layout_test.dart' as native;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

const phoneWidth = 1280 / 3;

Finder k(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets(
        'Android compact Groceries, Meals and Profile $mode scale=$scale',
        (t) async {
          final f = integration.IntegrationFixture();
          await integration.mount(
            t,
            f,
            const Size(phoneWidth, 952),
            mode: mode,
            textScale: scale,
          );
          await integration.destination(t, 3);
          final groceries = find.byType(GroceryScreen);
          final c = t.widget<GroceryScreen>(groceries).controller!;
          final scope = t.element(groceries);
          expect(DigiGymFeatures.compactPresentation(scope), isTrue);
          expect(DigiGymFeatures.compactDuo(scope), isFalse);
          expect(DuoLayout.regionsOf(scope), isNull);
          expect(
            DuoLayout.columns(scope, phoneWidth, firstMin: 100, secondMin: 100),
            isNull,
          );
          for (final label in [
            'Shopping List',
            'My Groceries',
            'Saved Lists',
          ]) {
            expect(find.widgetWithText(Tab, label), findsOneWidget);
          }
          expect(find.byType(GroceryEmptyState), findsOneWidget);
          expect(find.text('Your List Is Empty'), findsOneWidget);
          expect(c.items, isEmpty);
          await tap(t, k('grocery-tab-library'));
          final add = k('personal-add-grocery');
          expect(add, findsOneWidget);
          expect(t.getRect(add).right, lessThanOrEqualTo(phoneWidth - 20));
          final accent = GroceriesTheme.sageAccentOf(t.element(add));
          expect(
            accent,
            mode == ThemeMode.dark
                ? MealsTheme.diaryAccent(Brightness.dark)
                : isNull,
          );
          final before = c.personalLibrary.length;
          await tap(t, add);
          expect(find.text('Add Custom Item'), findsOneWidget);
          await tap(t, find.text('Cancel'));
          expect(c.personalLibrary.length, before);
          await tap(t, k('grocery-tab-savedLists'));
          expect(find.byType(SavedGroceryListsScreen), findsOneWidget);
          expect(find.text('No Saved Lists'), findsOneWidget);
          expect(k('save-current-grocery-list'), findsOneWidget);
          expect(c.savedLists, isEmpty);
          await integration.destination(t, 2);
          expect(find.byType(DiaryMacroGoalCards), findsOneWidget);
          await tap(t, find.widgetWithText(Tab, 'Recommended'));
          expect(find.text('Recommended Meals'), findsOneWidget);
          expect(
            find.text('Explore meals for your goals and preferences.'),
            findsOneWidget,
          );
          final mealContext = t.element(find.byType(NutritionWorkspace));
          expect(MealsTheme.usesWorkoutCardTypography(mealContext), isTrue);
          expect(
            MealsTheme.sageAccentOf(mealContext),
            mode == ThemeMode.dark
                ? MealsTheme.diaryAccent(Brightness.dark)
                : isNull,
          );
          await integration.destination(t, 4);
          expect(find.byType(ProfilePage), findsOneWidget);
          expect(find.text('ACCOUNT'), findsOneWidget);
          expect(find.text('APP & SECURITY'), findsOneWidget);
          final nav = t.widget<FloatingBottomNavigationBar>(integration.nav);
          expect(nav.vertical, isFalse);
          await tap(t, k('profile-user-card'));
          final details = t.widget<ProfileFitnessDashboard>(
            find.byType(ProfileFitnessDashboard),
          );
          expect(details.showAvatar, isFalse);
          expect(details.onEditPhoto, isNull);
          expect(details.groupedLists, isTrue);
          await tap(t, find.byType(BackButton).first);
          await tap(t, k('profile-menu-preferences'));
          expect(find.text('Show Workout Recommendations'), findsOneWidget);
          expect(find.text('Show Meal Recommendations'), findsOneWidget);
          await tap(t, find.byType(BackButton).first);
          await tap(t, k('profile-menu-support'));
          expect(find.byType(GettingStartedScreen), findsOneWidget);
          expect(
            find.byKey(const ValueKey('help-welcome-heading')),
            findsOneWidget,
          );
          final guide = find.byType(GettingStartedScreen);
          for (final title in [
            'Home',
            'Workout',
            'Meals',
            'Groceries',
            'Profile',
            'Calories & Macros',
            'Workout Basics',
            'Plans & Progress',
          ]) {
            final row = find.byKey(PageStorageKey('getting-started-$title'));
            if (row.evaluate().isEmpty) {
              await t.scrollUntilVisible(
                row,
                180,
                scrollable: verticalIn(guide),
              );
            }
            expect(row, findsOneWidget);
          }
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'Android Workout tabs swipe and retain Recommended selection without Duo columns',
    (t) async {
      final f = integration.IntegrationFixture();
      await integration.mount(t, f, const Size(phoneWidth, 952));
      await integration.destination(t, 1);
      final workouts = find.byType(WorkoutsScreen);
      final pager = find.descendant(
        of: workouts,
        matching: find.byType(PageView),
      );
      expect(pager, findsOneWidget);
      await t.drag(pager, const Offset(-350, 0));
      await t.pumpAndSettle();
      expect(find.text('Recommended Workouts'), findsOneWidget);
      expect(
        find.text('Explore routines for different goals and fitness levels.'),
        findsOneWidget,
      );
      expect(find.text('Discover'), findsNothing);
      final list = t.state<ScrollableState>(verticalIn(workouts));
      list.position.jumpTo(180);
      await t.pumpAndSettle();
      await tap(t, find.widgetWithText(Tab, 'My Plans'));
      expect(find.text('My Workout Plans'), findsOneWidget);
      await tap(t, find.widgetWithText(Tab, 'Recommended'));
      expect(
        t.state<ScrollableState>(verticalIn(workouts)).position.pixels,
        closeTo(180, 1),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Android streak uses compact flame hierarchy and warm history action',
    (t) async {
      final f = integration.IntegrationFixture();
      await integration.mount(t, f, const Size(phoneWidth, 952));
      await tap(t, k('view-workout-streak'));
      expect(find.byType(WorkoutStreakDialog), findsOneWidget);
      expect(find.text('Workout Streak'), findsOneWidget);
      expect(t.widget<Text>(k('streak-count')).style!.fontSize, 80);
      expect(find.text('Days Streak'), findsOneWidget);
      expect(find.text('Your Last 7 Days'), findsNothing);
      final history = k('streak-view-history');
      final button = t.widget<OutlinedButton>(history);
      expect(button.style!.backgroundColor!.resolve({})!.a, greaterThan(0));
      expect(t.getSize(history).width, greaterThan(300));
      expect(
        DigiGymDashboardTheme.primaryTextOf(t.element(history)),
        DigiGymDarkColors.softPrimaryText,
      );
      await tap(t, history);
      expect(find.byType(WorkoutStreakDialog), findsNothing);
      expect(find.text('Workout History'), findsWidgets);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  for (final scale in [1.0, 1.5]) {
    testWidgets(
      'Android timed controls preserve pause/resume and compact actions scale=$scale',
      (t) async {
        final f = integration.IntegrationFixture();
        final user = f.api.restoredProfile!;
        final session = WorkoutSessionController(
          accountId: user.accountId!,
          api: f.api,
          storage: MemoryScheduleStorage(),
          monotonicNow: () => Duration.zero,
        );
        await session.initialize();
        addTearDown(session.dispose);
        session.start(WorkoutPlan.forUser(user));
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(phoneWidth, 952);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: ListenableBuilder(
                  listenable: session,
                  builder: (context, _) =>
                      WorkoutSessionControls(session: session),
                ),
              ),
            ),
          ),
        );
        await t.pump();
        final pause = k('pause-resume-workout');
        final finish = k('finish-workout');
        expect(t.getRect(pause).center.dy, t.getRect(finish).center.dy);
        expect(t.getSize(pause).height, greaterThanOrEqualTo(48));
        expect(t.getRect(finish).right, lessThanOrEqualTo(phoneWidth - 20));
        await t.tap(pause);
        await t.pump();
        expect(session.phase, WorkoutSessionPhase.paused);
        await t.tap(pause);
        await t.pump();
        expect(session.phase, WorkoutSessionPhase.running);
        session.pause();
        expect(f.api.completionCalls, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Duo unfolded portrait retains folded Profile details presentation',
    (t) async {
      final f = integration.IntegrationFixture();
      await integration.mount(
        t,
        f,
        native.innerPortraitRegions.size,
        platform: TargetPlatform.iOS,
        deviceProfile: DeviceLayoutProfile.iPhoneDuo,
        regions: native.innerPortraitRegions,
        insets: native.innerPortraitRegions.safeArea,
      );
      await integration.destination(t, 4);
      await tap(t, k('profile-user-card'));
      final details = t.widget<ProfileFitnessDashboard>(
        find.byType(ProfileFitnessDashboard),
      );
      expect(details.showAvatar, isFalse);
      expect(details.groupedLists, isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
