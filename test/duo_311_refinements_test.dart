import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/screens/app_appearance_screen.dart';
import 'package:digigym/screens/change_password_screen.dart';
import 'package:digigym/screens/nutrition_goals_screen.dart';
import 'package:digigym/screens/edit_profile_screen.dart';
import 'package:digigym/screens/getting_started_screen.dart';
import 'package:digigym/screens/profile_details_screen.dart';
import 'package:digigym/screens/workout_preferences_screen.dart';
import 'package:digigym/widgets/soft_glow_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount;
import 'duo_39_refinements_test.dart' as prior;
import 'duo_home_layout_test.dart' as native;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;
import 'support/mock_secure_storage.dart';

Finder key(String s) => find.byKey(ValueKey(s));
Future<void> tap(WidgetTester t, Finder f) => prior.tap(t, f);
Finder get vertical => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);
Finder scrollFor(Finder child) =>
    find.ancestor(of: child, matching: vertical).first;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'viewer and editor share continuous column scrolling ${mode.name}',
      (t) async {
        final f = await prior.plans(t, mode: mode);
        final exercises =
            CustomWorkoutExercise.catalog(f.app.api.restoredProfile!)
                .take(8)
                .map(
                  (e) => CustomWorkoutExercise(
                    id: const Uuid().v4(),
                    catalogId: CustomWorkoutExercise.catalogKey(e),
                    exercise: e,
                  ),
                )
                .toList();
        final plan = CustomWorkoutPlan(
          id: f.alpha.id,
          name: f.alpha.name,
          days: [
            CustomWorkoutDay(rest: false, exercises: exercises),
            ...f.alpha.days.skip(1),
          ],
        );
        await f.store.save(plan);
        await t.pumpAndSettle();
        await tap(t, key('custom-plan-${plan.id}'));
        final left = t.getRect(key('custom-plan-${plan.id}'));
        final viewer = key('custom-plan-detail-${plan.id}');
        final viewerScroll = scrollFor(viewer);
        final viewerHeading = find.descendant(
          of: viewer,
          matching: find.text(plan.name),
        );
        await t.drag(viewerScroll, const Offset(0, -280));
        await t.pumpAndSettle();
        expect(
          t.getRect(viewerHeading).bottom,
          lessThan(t.getRect(viewerScroll).top),
        );
        t.state<ScrollableState>(viewerScroll).position.jumpTo(0);
        await t.pumpAndSettle();
        await tap(t, key('edit-custom-workout'));
        final editor = key('inline-workout-editor');
        final editorScroll = scrollFor(editor);
        expect(find.descendant(of: editor, matching: vertical), findsNothing);
        final title = find.descendant(
          of: editor,
          matching: find.text('Edit Workout Plan'),
        );
        final firstTitleTop = t.getRect(title).top;
        await t.drag(editorScroll, const Offset(0, -280));
        await t.pumpAndSettle();
        expect(t.getRect(title).top, lessThan(firstTitleTop - 150));
        expect(t.getRect(title).bottom, lessThan(t.getRect(editorScroll).top));
        await t.scrollUntilVisible(
          key('cancel-custom-workout'),
          230,
          scrollable: editorScroll,
        );
        await t.pumpAndSettle();
        for (final id in [
          'add-custom-exercise',
          'save-custom-workout',
          'cancel-custom-workout',
        ]) {
          expect(key(id).hitTestable(), findsOneWidget);
        }
        expect(t.getRect(key('custom-plan-${plan.id}')), left);
        await tap(t, key('save-custom-workout'));
        expect(editor, findsNothing);
        expect(
          f.store.plans.first.days.first.exercises.map((e) => e.id),
          exercises.map((e) => e.id),
        );
        expect(f.store.activePlanId, isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'rest spacing and wording remain posture specific ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 1);
        await tap(t, key('week-day-2026-11-24'));
        final card = key('workout-assignment-message');
        final height = t.getSize(card).height;
        expect(height / 379, inInclusiveRange(.74, .8));
        expect(
          find.descendant(of: card, matching: find.text('Rest Day')),
          findsOneWidget,
        );
        final moon = find.descendant(
          of: key('duo-rest-message'),
          matching: find.byType(SoftGlowIcon),
        );
        expect(t.widget<SoftGlowIcon>(moon).iconSize, 44);
        expect(key('workout-set-progress-label'), findsNothing);
        await mount(t, f, native.rightRegions, mode: mode);
        expect(
          find.descendant(
            of: card,
            matching: find.text('No Workout Scheduled'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text('Rest Day')),
          findsOneWidget,
        );
        expect(key('duo-rest-message'), findsOneWidget);
        await mount(t, f, native.innerPortraitRegions, mode: mode);
        expect(find.text('No Workout Scheduled'), findsNothing);
        expect(f.api.completionCalls, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'all seven Profile destinations survive both posture directions without routes ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 4);
        expect(find.text('ACCOUNT'), findsOneWidget);
        expect(find.text('APP & SECURITY'), findsOneWidget);
        for (final (id, title, type) in [
          ('profile-user-card', 'Profile Details', ProfileDetailsScreen),
          ('profile-menu-edit', 'Edit Profile', EditProfileScreen),
          ('profile-menu-preferences', 'Preferences', WorkoutPreferencesScreen),
          (
            'profile-menu-nutrition-goals',
            'Nutrition Goals',
            NutritionGoalsScreen,
          ),
          ('profile-menu-appearance', 'App Appearance', AppAppearanceScreen),
          ('profile-change-password', 'Change Password', ChangePasswordScreen),
          ('profile-menu-support', 'Help & Support', GettingStartedScreen),
        ]) {
          await tap(t, key(id));
          final destination = find.byType(type);
          expect(destination, findsOneWidget);
          final element = destination.evaluate().single;
          final navigator = Navigator.of(t.element(destination));
          expect(navigator.canPop(), isTrue);
          expect(key('navigation-icon-4'), findsNothing);
          await mount(t, f, native.rightRegions, mode: mode);
          expect(key('profile-settings-menu'), findsOneWidget);
          expect(destination, findsOneWidget);
          expect(identical(destination.evaluate().single, element), isTrue);
          expect(navigator.canPop(), isFalse);
          expect(key('navigation-icon-4'), findsOneWidget);
          if (title != 'Profile Details') {
            expect(
              t.widget<Text>(key('duo-profile-detail-heading')).data,
              title,
            );
          }
          await mount(t, f, native.outerPortraitRegions, mode: mode);
          expect(destination, findsOneWidget);
          expect(identical(destination.evaluate().single, element), isTrue);
          expect(navigator.canPop(), isTrue);
          await tap(t, find.byType(BackButton).first);
          expect(key('profile-settings-menu'), findsOneWidget);
          expect(navigator.canPop(), isFalse);
          expect(key('navigation-icon-4'), findsOneWidget);
          expect(t.takeException(), isNull);
        }
        expect(f.api.completionCalls, 0);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Profile draft, password input and wide scroll survive posture changes ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 4);
        await tap(t, key('profile-menu-edit'));
        final edit = find.byType(EditProfileScreen);
        final state = t.state(edit);
        Finder name() =>
            find.descendant(of: edit, matching: find.byType(TextField)).first;
        await t.enterText(name(), 'Unsubmitted posture draft');
        FocusManager.instance.primaryFocus?.unfocus();
        await mount(t, f, native.rightRegions, mode: mode);
        expect(identical(t.state(edit), state), isTrue);
        expect(
          t.widget<TextField>(name()).controller!.text,
          'Unsubmitted posture draft',
        );
        final scroll = scrollFor(edit);
        t.state<ScrollableState>(scroll).position.jumpTo(150);
        await t.pumpAndSettle();
        final offset = t.state<ScrollableState>(scroll).position.pixels;
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await mount(t, f, native.rightRegions, mode: mode);
        expect(
          t.state<ScrollableState>(scrollFor(edit)).position.pixels,
          offset,
        );
        expect(
          t.widget<TextField>(name()).controller!.text,
          'Unsubmitted posture draft',
        );
        await tap(t, key('profile-menu-preferences'));
        await tap(t, key('profile-menu-edit'));
        expect(
          t.widget<TextField>(name()).controller!.text,
          'Unsubmitted posture draft',
        );
        await tap(t, key('profile-change-password'));
        final password = find.byKey(const ValueKey('change-password-current'));
        final field = find.descendant(
          of: password,
          matching: find.byType(TextFormField),
        );
        await t.enterText(field, 'test-only-unsubmitted');
        FocusManager.instance.primaryFocus?.unfocus();
        final passwordState = t.state(find.byType(ChangePasswordScreen));
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await mount(t, f, native.rightRegions, mode: mode);
        expect(
          identical(t.state(find.byType(ChangePasswordScreen)), passwordState),
          isTrue,
        );
        expect(
          t.widget<TextFormField>(field).controller!.text,
          'test-only-unsubmitted',
        );
        expect(f.api.updateRequest, isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
