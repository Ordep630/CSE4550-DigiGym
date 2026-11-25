import 'package:digigym/screens/edit_profile_screen.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/digigym_atmospheric_background.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount;
import 'duo_39_refinements_test.dart' show tap;
import 'duo_home_layout_test.dart' as native;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder key(String id) => find.byKey(ValueKey(id));
Finder get vertical => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

void expectFullBackdrop(WidgetTester t) {
  final background = find.byType(DigiGymAtmosphericBackground);
  expect(background, findsOneWidget);
  expect(t.getRect(background), Offset.zero & native.outerPortraitRegions.size);
}

Future<void> reachBottom(WidgetTester t) async {
  for (final element in vertical.evaluate().toList()) {
    final state = t.state<ScrollableState>(
      find.byElementPredicate((candidate) => identical(candidate, element)),
    );
    state.position.jumpTo(state.position.maxScrollExtent);
  }
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'default wide preview never opens a folded destination ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.rightRegions, mode: mode);
        await integration.destination(t, 4);
        final navigator = Navigator.of(t.element(key('profile-user-card')));
        for (var round = 0; round < 3; round++) {
          expect(key('profile-fitness-dashboard'), findsOneWidget);
          expect(key('duo-profile-detail-heading'), findsNothing);
          await mount(t, f, native.outerPortraitRegions, mode: mode);
          expect(key('profile-settings-menu'), findsOneWidget);
          expect(key('profile-fitness-dashboard'), findsNothing);
          expect(key('navigation-icon-4'), findsOneWidget);
          expect(find.byType(BackButton), findsNothing);
          expect(navigator.canPop(), isFalse);
          expectFullBackdrop(t);
          await mount(t, f, native.rightRegions, mode: mode);
          expect(navigator.canPop(), isFalse);
        }
        // Explicit selection of that same default preview must still count.
        await tap(t, key('profile-user-card'));
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        expect(key('profile-fitness-dashboard'), findsOneWidget);
        expect(navigator.canPop(), isTrue);
        await tap(t, find.byType(BackButton).first);
        expect(key('profile-settings-menu'), findsOneWidget);
        expect(navigator.canPop(), isFalse);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'all seven folded destinations share the viewport and reachable final content ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 4);
        for (final (id, finalContent) in [
          ('profile-user-card', key('profile-stat-diet')),
          ('profile-menu-edit', find.text('SAVE CHANGES')),
          ('profile-menu-preferences', key('confirm-before-starting-workouts')),
          ('profile-menu-notifications', find.byType(Image)),
          ('profile-menu-appearance', find.text('Follow System')),
          ('profile-change-password', find.text('Update Password')),
          ('profile-menu-support', find.text('Profile').last),
        ]) {
          await tap(t, key(id));
          expectFullBackdrop(t);
          // The background fills the display; interactive content keeps the
          // existing 84-point status/cutout reservation on the right.
          final scope = find.byType(ProfileDestinationViewport).last;
          expect(t.getRect(scope).right, lessThanOrEqualTo(382));
          // Check the page viewport, excluding smaller text-field viewports.
          for (final scroll
              in find
                  .ancestor(of: finalContent, matching: vertical)
                  .evaluate()
                  .take(1)) {
            final page = find.byElementPredicate((e) => identical(e, scroll));
            if (t.state<ScrollableState>(page).position.maxScrollExtent > 0) {
              expect(
                t.getRect(page).bottom,
                closeTo(native.outerPortraitRegions.size.height, 1),
                reason: id,
              );
            }
          }
          await reachBottom(t);
          if (id == 'profile-menu-notifications') {
            // The placeholder artwork is a passive image, not an input target.
            expect(finalContent, findsOneWidget);
          } else {
            expect(finalContent.hitTestable(), findsOneWidget, reason: id);
          }
          final end = t.getRect(finalContent);
          expect(end.bottom, lessThanOrEqualTo(658), reason: id);
          expect(end.right, lessThanOrEqualTo(382), reason: id);
          // A short page retains its natural extent, without an artificial
          // viewport-height spacer added to its content.
          if (id == 'profile-menu-appearance') {
            expect(
              t.state<ScrollableState>(vertical.first).position.maxScrollExtent,
              0,
            );
          }
          await mount(t, f, native.rightRegions, mode: mode);
          expect(key('profile-settings-menu'), findsOneWidget);
          expect(
            Navigator.of(t.element(key('profile-user-card'))).canPop(),
            isFalse,
          );
          await mount(t, f, native.outerPortraitRegions, mode: mode);
          expectFullBackdrop(t);
          await tap(t, find.byType(BackButton).first);
          expect(key('profile-settings-menu'), findsOneWidget);
          expect(
            Navigator.of(t.element(key('profile-user-card'))).canPop(),
            isFalse,
          );
          expect(t.takeException(), isNull);
        }
        expect(f.api.updateRequest, isNull);
        expect(f.api.passwordCalls, 0);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'expanded support finishes above safe clearance without a bottom band ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 4);
        // Visiting Edit retains its offstage draft. It must not share the
        // current Support page's keyboard scroll position.
        await tap(t, key('profile-menu-edit'));
        await tap(t, find.byType(BackButton).first);
        await tap(t, key('profile-menu-support'));
        final last = find.byKey(
          const PageStorageKey('getting-started-Profile'),
        );
        await t.ensureVisible(last);
        await t.pumpAndSettle();
        await tap(t, find.descendant(of: last, matching: find.text('Profile')));
        // Focus the visible page's Back control, outside the ListView itself,
        // so ScrollAction resolves its primary controller as real hardware does.
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await t.pumpAndSettle();
        final card = find.ancestor(
          of: last,
          matching: find.byType(DashboardGlassCard),
        );
        expect(t.getRect(card).bottom, lessThanOrEqualTo(624));
        expect(last.hitTestable(), findsOneWidget);
        expectFullBackdrop(t);
        expect(t.getRect(vertical.first).bottom, 678);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'folded edit keeps its draft and bottom action usable with the keyboard ${mode.name}',
      (t) async {
        final f = integration.IntegrationFixture();
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        await integration.destination(t, 4);
        await tap(t, key('profile-menu-edit'));
        final edit = find.byType(EditProfileScreen);
        final name = find
            .descendant(of: edit, matching: find.byType(TextField))
            .first;
        final state = t.state(edit);
        await t.enterText(name, 'Unsaved 3.12 draft');
        t.view.viewInsets = const FakeViewPadding(bottom: 260);
        addTearDown(t.view.resetViewInsets);
        await t.pumpAndSettle();
        await reachBottom(t);
        final save = find.text('SAVE CHANGES');
        expect(save.hitTestable(), findsOneWidget);
        expect(t.getRect(save).bottom, lessThan(418));
        expectFullBackdrop(t);
        t.view.resetViewInsets();
        FocusManager.instance.primaryFocus?.unfocus();
        await mount(t, f, native.rightRegions, mode: mode);
        await mount(t, f, native.outerPortraitRegions, mode: mode);
        expect(identical(t.state(edit), state), isTrue);
        expect(
          t.widget<TextField>(name).controller!.text,
          'Unsaved 3.12 draft',
        );
        expect(f.api.updateRequest, isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
