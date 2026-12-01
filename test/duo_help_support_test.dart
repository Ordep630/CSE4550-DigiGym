import 'package:digigym/screens/getting_started_screen.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_32_refinements_test.dart' show mount, key;
import 'duo_home_layout_test.dart' as native;
import 'recommended_workout_routines_widgets_test.dart'
    show verticalIn, revealAndTap;
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final wide in [false, true]) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'Duo Help guide keeps accordions and final content reachable wide=$wide ${mode.name}',
        (t) async {
          final fixture = integration.IntegrationFixture();
          final regions = wide
              ? native.rightRegions
              : native.outerPortraitRegions;
          await mount(t, fixture, regions, mode: mode);
          await integration.destination(t, 4);
          final stores = [
            fixture.sessionStore,
            fixture.checklistStore,
            fixture.customWorkoutStore,
            fixture.mealPlanPreferenceStore,
            fixture.groceryStore,
          ];
          final before = [for (final store in stores) Map.of(store.values)];
          await revealAndTap(
            t,
            key('profile-menu-support'),
            verticalIn(find.byType(ProfilePage)),
          );
          // Check the narrow guide with larger text as well as normal layouts.
          if (!wide && mode == ThemeMode.light) {
            await integration.mount(
              t,
              fixture,
              regions.size,
              platform: TargetPlatform.iOS,
              mode: mode,
              deviceProfile: DeviceLayoutProfile.iPhoneDuo,
              regions: regions,
              insets: regions.safeArea,
              textScale: 1.5,
            );
          }
          final guide = find.byType(GettingStartedScreen);
          expect(guide, findsOneWidget);
          expect(t.widget<GettingStartedScreen>(guide).embedded, wide);
          expect(
            find.byKey(const ValueKey('help-welcome-heading')),
            findsOneWidget,
          );
          expect(
            find.text(
              'Everything you need to know about workouts, meals, groceries, and tracking your progress.',
            ),
            findsOneWidget,
          );
          expect(find.text('Recommend. Log. Visualize.'), findsNothing);
          expect(find.text('Getting Started'), findsOneWidget);
          final scroll = wide
              ? find
                    .ancestor(of: guide, matching: find.byType(Scrollable))
                    .first
              : verticalIn(guide);
          final state = t.state<ScrollableState>(scroll);
          Future<void> reveal(Finder target) async {
            if (target.evaluate().isEmpty) {
              await t.scrollUntilVisible(target, 180, scrollable: scroll);
            }
            await state.position.ensureVisible(t.renderObject(target));
            await t.pumpAndSettle();
          }

          for (final (title, phrase) in [
            ('Home', 'planned workout time'),
            ('Workout', 'Do Today'),
            ('Meals', '100 g'),
            ('Groceries', 'food library'),
            ('Profile', 'Nutrition Goals'),
            ('Calories & Macros', 'Target is your daily goal'),
            ('Workout Basics', 'One repetition'),
            ('Plans & Progress', 'does not mean'),
          ]) {
            final tile = find.byKey(PageStorageKey('getting-started-$title'));
            await reveal(tile);
            final heading = find.descendant(
              of: tile,
              matching: find.text(title),
            );
            expect(heading.hitTestable(), findsOneWidget);
            final glass = t.widget<DashboardGlassCard>(
              find
                  .ancestor(of: tile, matching: find.byType(DashboardGlassCard))
                  .first,
            );
            expect(glass.padding, EdgeInsets.zero);
            expect(t.widget<ExpansionTile>(tile).leading, isA<Icon>());
            await t.tap(heading);
            await t.pumpAndSettle();
            final body = find.descendant(
              of: tile,
              matching: find.textContaining(phrase),
            );
            expect(body, findsOneWidget);
            final rows = find.descendant(
              of: tile,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Column &&
                    w.key is ValueKey<(String, String, String)> &&
                    (w.key as ValueKey<(String, String, String)>).value.$1 ==
                        'help-feature',
              ),
            );
            final count = rows.evaluate().length;
            if (['Calories & Macros', 'Workout Basics'].contains(title)) {
              expect(count, 5);
            } else {
              expect(count, inInclusiveRange(2, 4));
            }
            final labels = <String>[];
            for (final row in rows.evaluate()) {
              final item = find.byWidget(row.widget);
              final texts = find.descendant(
                of: item,
                matching: find.byType(Text),
              );
              expect(texts, findsNWidgets(2));
              final label = t.widget<Text>(texts.first);
              final explanation = t.widget<Text>(texts.last);
              labels.add(label.data!);
              expect(label.style!.fontWeight, FontWeight.w600);
              expect(explanation.style!.fontWeight, FontWeight.w400);
              expect(label.style!.fontFamily, 'DigiGymInter');
              for (final text in [texts.first, texts.last]) {
                expect(
                  t.getRect(text).left,
                  greaterThanOrEqualTo(t.getRect(tile).left + 16 - .01),
                );
                expect(
                  t.getRect(text).right,
                  lessThanOrEqualTo(t.getRect(tile).right - 16 + .01),
                );
              }
              expect(
                find.descendant(
                  of: item,
                  matching: find.byType(DashboardGlassCard),
                ),
                findsNothing,
              );
              expect(
                find.descendant(of: item, matching: find.byType(Icon)),
                findsNothing,
              );
            }
            if (title == 'Calories & Macros') {
              expect(labels, [
                'Calories',
                'Protein',
                'Carbs',
                'Fat',
                'Consumed vs Target',
              ]);
            }
            if (title == 'Workout Basics') {
              expect(labels, [
                'Rep',
                'Set',
                'Duration',
                'Rest',
                'Recovery Day',
              ]);
            }
            if (title == 'Plans & Progress') {
              expect(labels, [
                'Plan ahead',
                'Record what you did',
                'Review history',
              ]);
            }
            if (title == 'Workout') {
              expect(
                find.descendant(
                  of: tile,
                  matching: find.textContaining('Mark Workout Complete'),
                ),
                findsOneWidget,
              );
            }
            if (title == 'Calories & Macros') {
              expect(find.text('Fitness & Nutrition Basics'), findsOneWidget);
            }
          }
          final last = find.descendant(
            of: find.byKey(
              const PageStorageKey('getting-started-Plans & Progress'),
            ),
            matching: find.textContaining('Open Workout History'),
          );
          for (var pass = 0; pass < 3; pass++) {
            state.position.jumpTo(state.position.maxScrollExtent);
            await t.pumpAndSettle();
          }
          expect(state.position.extentAfter, 0);
          expect(last.hitTestable(), findsOneWidget);
          expect(
            t.getRect(last).bottom,
            lessThanOrEqualTo(regions.size.height - regions.safeArea.bottom),
          );
          expect(
            t.getRect(last).right,
            lessThanOrEqualTo(regions.size.width - regions.safeArea.right),
          );
          // Collapsing and reopening a topic remains a read-only interaction.
          final lastTitle = find.byKey(
            const PageStorageKey('getting-started-Plans & Progress'),
          );
          await reveal(lastTitle);
          final heading = find.descendant(
            of: lastTitle,
            matching: find.text('Plans & Progress'),
          );
          await t.tap(heading);
          await t.pumpAndSettle();
          expect(last.hitTestable(), findsNothing);
          await t.tap(heading);
          await t.pumpAndSettle();
          expect(last, findsOneWidget);
          expect(
            find.descendant(of: guide, matching: find.byType(TextButton)),
            findsNothing,
          );
          if (wide) {
            expect(key('profile-settings-menu'), findsOneWidget);
            expect(Navigator.of(t.element(guide)).canPop(), isFalse);
          } else {
            expect(Navigator.of(t.element(guide)).canPop(), isTrue);
            expect(
              t
                  .widget<ListView>(
                    find.descendant(of: guide, matching: find.byType(ListView)),
                  )
                  .padding,
              ProfileDestinationViewport.scrollPadding(t.element(guide)),
            );
            await t.tap(find.byType(BackButton).first);
            await t.pumpAndSettle();
            expect(guide, findsNothing);
            expect(key('profile-settings-menu'), findsOneWidget);
          }
          for (var index = 0; index < stores.length; index++) {
            expect(stores[index].values, before[index]);
          }
          expect(fixture.api.completionCalls, 0);
          expect(fixture.api.recordedDays, isEmpty);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
