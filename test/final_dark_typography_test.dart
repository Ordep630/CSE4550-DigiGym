import 'package:digigym/theme/digigym_dashboard_theme.dart';
import 'package:digigym/theme/digigym_workout_theme.dart';
import 'package:digigym/theme/meals_theme.dart';
import 'package:digigym/widgets/dashboard_number.dart';
import 'package:digigym/widgets/dot_matrix_text.dart';
import 'package:digigym/widgets/profile_information.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

void main() {
  setUpAll(loadWorkoutVisualFonts);
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final dark in [false, true]) {
      testWidgets(
        'shared primary text changes only iPhone dark text $platform dark=$dark',
        (t) async {
          final base = ThemeData(platform: platform);
          final theme = DigiGymDashboardTheme.content(
            dark
                ? DigiGymDashboardTheme.dark(base)
                : DigiGymDashboardTheme.light(base),
          );
          final expected = dark && platform == TargetPlatform.iOS
              ? DigiGymDarkColors.softPrimaryText
              : theme.colorScheme.onSurface;
          expect(theme.textTheme.titleLarge!.color, expected);
          expect(theme.textTheme.bodyMedium!.color, expected);
          expect(theme.textTheme.labelLarge!.color, expected);
          expect(MealsTheme.softPrimaryText, DigiGymDarkColors.softPrimaryText);
          if (dark) {
            expect(theme.colorScheme.onSurface, DigiGymDarkColors.primaryText);
            expect(
              theme.colorScheme.onSurfaceVariant,
              DigiGymDarkColors.secondaryText,
            );
            expect(
              theme.colorScheme.outlineVariant,
              DigiGymDarkColors.primaryText.withValues(alpha: .08),
            );
            final surfaces = theme.extension<DigiGymSurfaces>()!;
            expect(surfaces.glass, DigiGymSurfaces.dark.glass);
            expect(surfaces.glassLighting, DigiGymSurfaces.dark.glassLighting);
            expect(surfaces.glassShadow, DigiGymSurfaces.dark.glassShadow);
            expect(surfaces.background, DigiGymSurfaces.dark.background);
            expect(surfaces.atmosphere, DigiGymSurfaces.dark.atmosphere);
            expect(
              DigiGymWorkoutTheme.apply(theme).colorScheme.primary,
              DigiGymDarkColors.loginGreen,
            );
            expect(
              theme.appBarTheme.foregroundColor,
              DigiGymDarkColors.primaryText,
            );
          }
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Builder(
                builder: (context) => Theme(
                  data: DigiGymDashboardTheme.content(Theme.of(context)),
                  child: const Scaffold(
                    body: Column(
                      children: [
                        Text('Heading'),
                        ListTile(
                          title: Text('List title'),
                          subtitle: Text('Secondary'),
                        ),
                        DashboardNumber(value: '123'),
                        DashboardNumber(
                          key: ValueKey('statistic-number'),
                          value: '123',
                          statisticTypography: true,
                        ),
                        ProfileInformation(title: 'Value', value: '123'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          final titleStyle = DefaultTextStyle.of(
            t.element(find.text('List title')),
          ).style;
          expect(titleStyle.color, expected);
          final resolved = Theme.of(t.element(find.text('List title')));
          expect(
            titleStyle.fontFamily,
            resolved.textTheme.bodyLarge!.fontFamily,
          );
          expect(titleStyle.fontSize, resolved.textTheme.bodyLarge!.fontSize);
          expect(
            titleStyle.fontWeight,
            resolved.textTheme.bodyLarge!.fontWeight,
          );
          expect(
            DefaultTextStyle.of(t.element(find.text('Secondary'))).style.color,
            theme.colorScheme.onSurfaceVariant,
          );
          final number = find.byType(DashboardNumber).first;
          final statistic = find.descendant(
            of: find.byKey(const ValueKey('statistic-number')),
            matching: find.byType(DotMatrixText),
          );
          expect(
            t.widget<DotMatrixText>(statistic).color,
            dark && platform == TargetPlatform.iOS
                ? DigiGymDarkColors.softPrimaryText
                : theme.extension<DigiGymSurfaces>()!.numeralInk,
          );
          final context = t.element(number);
          expect(DigiGymDashboardTheme.primaryTextOf(context), expected);
          expect(
            DigiGymDashboardTheme.primaryTextOf(
              context,
              fallback: Colors.white,
            ),
            dark && platform == TargetPlatform.iOS ? expected : Colors.white,
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
