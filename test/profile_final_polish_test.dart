import 'package:digigym/screens/getting_started_screen.dart';
import 'package:digigym/screens/profile_screen.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_information_dialogs.dart';
import 'package:digigym/widgets/digigym_atmospheric_background.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/profile_components.dart';
import 'package:digigym/widgets/profile_fitness_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_3_integration_test.dart' as integration;
import 'duo_home_layout_test.dart' as native;
import 'fit_115_flows_test.dart' show accountId, secondAccountId;
import 'support/memory_schedule_storage.dart';
import 'support/mock_secure_storage.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

Finder k(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
}

Finder goal(String field) => k('profile-stat-nutrition-$field');
String value(WidgetTester t, String field) => t
    .widgetList<Text>(
      find.descendant(of: goal(field), matching: find.byType(Text)),
    )
    .map((text) => text.data ?? '')
    .join('|');

class ReadOnlyGoals extends NutritionGoalPreferences {
  ReadOnlyGoals(this.snapshot)
    : super(accountId: accountId, storage: MemoryScheduleStorage()) {
    ready = true;
  }
  final NutritionGoalValues snapshot;
  @override
  NutritionGoalValues get values => snapshot;
}

void main() {
  setUpAll(loadWorkoutVisualFonts);
  setUp(mockSecureStorage);
  for (final regions in <DuoNavigationRegions?>[
    null,
    native.outerPortraitRegions,
    native.innerPortraitRegions,
    native.rightRegions,
  ]) {
    final name = regions?.pose?.name ?? 'android';
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'Profile targets, information and plain-text Help $name $mode scale=$scale',
          (t) async {
            final f = integration.IntegrationFixture();
            await integration.mount(
              t,
              f,
              regions?.size ?? const Size(1280 / 3, 952),
              mode: mode,
              textScale: scale,
              platform: regions == null
                  ? TargetPlatform.android
                  : TargetPlatform.iOS,
              deviceProfile: regions == null
                  ? DeviceLayoutProfile.standard
                  : DeviceLayoutProfile.iPhoneDuo,
              regions: regions,
              insets:
                  regions?.safeArea ??
                  const EdgeInsets.only(top: 24, bottom: 24),
            );
            await integration.destination(t, 4);
            final page = t.widget<ProfilePage>(find.byType(ProfilePage));
            final goals = page.nutritionGoalPreferences!;
            expect(goals.ready, isTrue);
            if (regions == null) {
              expect(find.byType(DigiGymAtmosphericBackground), findsOneWidget);
              expect(
                t
                    .widget<ProfileUpperLighting>(
                      find.byType(ProfileUpperLighting),
                    )
                    .enabled,
                isFalse,
              );
            }
            final wide = regions == native.rightRegions;
            if (!wide) await tap(t, k('profile-user-card'));
            expect(k('profile-details-avatar'), findsNothing);
            expect(k('profile-photo-camera'), findsNothing);
            expect(k('edit-profile-picture'), findsNothing);
            if (!wide) {
              expect(
                t
                    .widget<ProfileFitnessDashboard>(
                      find.byType(ProfileFitnessDashboard),
                    )
                    .showAvatar,
                isFalse,
              );
            }
            expect(find.byType(ProfileGroupedList), findsNWidgets(3));
            expect(value(t, 'calories'), contains('Suggested'));
            expect(value(t, 'calories'), contains('Cal'));
            for (final field in ['protein', 'carbohydrates', 'fat']) {
              expect(value(t, field), contains('Not set'));
            }
            for (final topic in ProfileNutritionTopic.values) {
              await tap(t, goal(topic.name));
              expect(find.text(topic.explanation), findsOneWidget);
              expect(
                t.widget<Dialog>(find.byType(Dialog)).backgroundColor,
                Colors.transparent,
              );
              await tap(t, find.text('Got It'));
              expect(find.byType(Dialog), findsNothing);
            }
            await tap(t, k('profile-stat-bmi'));
            expect(find.text('What is BMI?'), findsOneWidget);
            await tap(t, find.text('Got It'));
            await goals.save(
              const NutritionGoalValues(
                calories: 2345,
                proteinGrams: 123.5,
                carbohydrateGrams: 220,
                fatGrams: 66,
              ),
            );
            await t.pumpAndSettle();
            expect(value(t, 'calories'), contains('2,345 Cal'));
            expect(value(t, 'calories'), isNot(contains('Suggested')));
            expect(value(t, 'protein'), contains('123.5 g'));
            expect(value(t, 'carbohydrates'), contains('220 g'));
            expect(value(t, 'fat'), contains('66 g'));
            expect(find.byType(TextField), findsNothing);
            if (!wide) await tap(t, find.byType(BackButton).first);
            await tap(t, k('profile-menu-support'));
            final guide = find.byType(GettingStartedScreen);
            expect(k('help-welcome-heading'), findsOneWidget);
            final title = t.widget<Text>(k('help-welcome-heading'));
            expect(title.style!.fontWeight, FontWeight.w600);
            expect(title.data, 'Welcome to DigiGym');
            expect(title.textSpan, isNull);
            expect(k('help-digigym-wordmark'), findsNothing);
            final introduction = find.text(
              'Everything you need to know about workouts, meals, groceries, and tracking your progress.',
            );
            expect(
              t.getTopLeft(find.text('Getting Started')).dy -
                  t.getBottomRight(introduction).dy,
              closeTo(24, .01),
            );
            final localCards = find.descendant(
              of: guide,
              matching: find.byType(DashboardGlassCard),
            );
            expect(
              find.ancestor(
                of: k('help-welcome-heading'),
                matching: localCards,
              ),
              findsNothing,
            );
            expect(
              find.text(
                'Everything you need to know about workouts, meals, groceries, and tracking your progress.',
              ),
              findsOneWidget,
            );
            expect(t.takeException(), isNull);
            await t.pumpWidget(const SizedBox());
          },
        );
      }
    }
  }

  testWidgets(
    'goal summary distinguishes zero, unset, loading and another account',
    (t) async {
      final zero = ReadOnlyGoals(
        const NutritionGoalValues(calories: 0, proteinGrams: 0),
      );
      final loading = NutritionGoalPreferences(
        accountId: accountId,
        storage: MemoryScheduleStorage(),
      );
      addTearDown(zero.dispose);
      addTearDown(loading.dispose);
      Future<void> mount(
        NutritionGoalPreferences controller, {
        String account = accountId,
      }) async {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProfileNutritionGoalsCard(
                accountId: account,
                controller: controller,
                suggestedCalories: 2009,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await mount(zero);
      expect(value(t, 'calories'), contains('0 Cal'));
      expect(value(t, 'protein'), contains('0 g'));
      expect(value(t, 'carbohydrates'), contains('Not set'));
      await mount(loading);
      expect(value(t, 'calories'), contains('Loading…'));
      expect(value(t, 'protein'), isNot(contains('Not set')));
      await loading.initialize();
      await t.pumpAndSettle();
      expect(value(t, 'calories'), contains('2,009 Cal'));
      expect(value(t, 'calories'), contains('Suggested'));
      await mount(zero, account: secondAccountId);
      expect(value(t, 'calories'), contains('Unavailable'));
      expect(value(t, 'calories'), isNot(contains('0 Cal')));
      await t.pumpWidget(const SizedBox());
    },
  );
}
