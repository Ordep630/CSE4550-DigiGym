import 'package:digigym/screens/dashboard_screen.dart';
import 'package:digigym/screens/home_screen.dart';
import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/widgets/dashboard_progress_card.dart';
import 'package:digigym/widgets/duo_layout.dart';
import 'package:digigym/widgets/floating_bottom_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'duo_home_layout_test.dart' as duo;
import 'support/demo_harness.dart';
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final (name, viewport, regions) in [
    ('closed portrait', duo.closed, duo.outerPortraitRegions),
    ('unfolded portrait', duo.innerPortrait, duo.innerPortraitRegions),
    ('expanded landscape', duo.innerLandscape, duo.rightRegions),
  ]) {
    for (final mode in [ThemeMode.dark, ThemeMode.light]) {
      offlineWidgetTest('shared demo Home $name ${mode.name}', (tester) async {
        final harness = DemoHarness();
        await harness.mount(
          tester,
          platform: TargetPlatform.iOS,
          mode: mode,
          size: viewport.size,
          device: DeviceLayoutProfile.iPhoneDuo,
          regions: regions,
        );
        duo.setViewport(tester, viewport);
        await demoPump(tester);
        final home = tester.widget<HomeScreen>(find.byType(HomeScreen));
        final dashboard = tester.widget<DashboardPage>(
          find.byType(DashboardPage),
        );
        expect(home.dataSource, same(harness.environment.repository));
        expect(home.onResetDemo, isNotNull);
        expect(dashboard.user.name, 'Demo User');
        expect(dashboard.streakDays, 3);
        expect(harness.session(tester).history.value, hasLength(12));
        final progress = find.byType(DashboardProgressCard);
        expect(tester.widget<DashboardProgressCard>(progress).progress, 0);
        expect(
          tester.widget<FloatingBottomNavigationBar>(duo.navigation).vertical,
          name != 'unfolded portrait',
        );
        if (name == 'expanded landscape') {
          expect(find.text('Daily calorie target'), findsOneWidget);
          expect(find.text('Calorie Goal'), findsNothing);
          expect(duo.featuredStatistics, findsOneWidget);
          expect(duo.startFromHome, findsOneWidget);
        } else {
          expect(find.text('Calorie Goal'), findsOneWidget);
          expect(find.text('Daily calorie target'), findsNothing);
          expect(duo.startFromHome, findsNothing);
          final cards = find.descendant(
            of: demoKey('dashboard-portrait-statistics'),
            matching: find.byType(DashboardGlassCard),
          );
          expect(cards, findsNWidgets(3));
          final rects = [
            for (final element in cards.evaluate())
              tester.getRect(find.byWidget(element.widget)),
          ];
          expect(rects.first.top, closeTo(tester.getRect(progress).top, .01));
          expect(
            rects.last.bottom,
            closeTo(tester.getRect(progress).bottom, .01),
          );
          for (var index = 1; index < rects.length; index++) {
            expect(rects[index].height, closeTo(rects.first.height, .01));
            expect(
              rects[index].top - rects[index - 1].bottom,
              closeTo(10, .01),
            );
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
