import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('pearl is opt-in and retains $brightness material', (
      tester,
    ) async {
      final base = ThemeData(brightness: brightness);
      final theme = brightness == Brightness.light
          ? DigiGymDashboardTheme.light(base)
          : DigiGymDashboardTheme.dark(base);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: DashboardGlassCard(
              variant: DashboardGlassVariant.pearl,
              child: Text('Pearl'),
            ),
          ),
        ),
      );
      final surface = brightness == Brightness.light
          ? DigiGymSurfaces.light
          : DigiGymSurfaces.dark;
      final layers = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(DashboardGlassCard),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration as BoxDecoration)
          .toList();
      expect(layers[0].boxShadow, [surface.glassShadow]);
      expect(layers[1], surface.glass);
      expect(layers[2], surface.glassLighting);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        const DashboardGlassCard(child: SizedBox()).variant,
        DashboardGlassVariant.standard,
      );
    });
  }
}
