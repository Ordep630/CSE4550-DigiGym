import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../config/platform_features.dart';
import '../widgets/duo_layout.dart';
import 'digigym_dashboard_theme.dart';

/// The nutrition workspace's local accent scope. The global palettes and Light
/// mode remain unchanged, including when a different main tab becomes active.
class MealsTheme extends StatelessWidget {
  final Widget child;
  const MealsTheme({super.key, required this.child});

  /// Reuse the approved meal presentation on Android and verified Duo displays.
  static bool usesWorkoutCardTypography(BuildContext context) {
    if (DigiGymFeatures.androidPresentation(context)) return true;
    if (Theme.of(context).platform != TargetPlatform.iOS) return false;
    return switch ((
      DuoLayout.poseOf(context),
      DuoLayout.regionsOf(context)?.display,
    )) {
      (DuoPose.closedPortrait, DuoDisplay.outer) ||
      (DuoPose.expandedPortrait, DuoDisplay.inner) ||
      (DuoPose.expandedLandscape, DuoDisplay.inner) => true,
      _ => false,
    };
  }

  /// Explicit Food Diary accents; never applied to the navigation theme.
  static Color diaryAccent(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFF83B7A5)
      : const Color(0xFF287A60);

  /// Present only inside current native Meals in dark mode; success green remains
  /// independent through DigiGymActionColors.
  static Color? sageAccentOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark &&
          Theme.of(context).extension<_MealsSageAccent>() != null
      ? diaryAccent(Brightness.dark)
      : null;

  static Color actionColor(BuildContext context) =>
      sageAccentOf(context) ?? DigiGymActionColors.of(context);

  static const softPrimaryText = DigiGymDarkColors.softPrimaryText;

  static Color primaryTextColor(BuildContext context) =>
      sageAccentOf(context) == null
      ? Theme.of(context).colorScheme.onSurface
      : softPrimaryText;

  /// Status green stays independent of the sage interactive accent.
  static Color activePlanColor(BuildContext context) =>
      sageAccentOf(context) == null
      ? DigiGymSurfaces.of(context).accent
      : DigiGymActionColors.of(context);

  /// Dialogs/editors rebuild dashboard control themes. Restore only the local
  /// Meals accent afterward, without changing their surface or geometry.
  static ThemeData retainAccent(BuildContext context, ThemeData theme) =>
      sageAccentOf(context) == null ? theme : apply(theme, sage: true);

  /// Carry the local accent through a pushed Meals route. Other callers retain
  /// their original theme, including light-mode routes.
  static Widget inheritAccent(BuildContext context, Widget child) =>
      sageAccentOf(context) == null ? child : MealsTheme(child: child);

  static ThemeData apply(ThemeData base, {bool sage = false}) {
    if (base.brightness != Brightness.dark) return base;
    final useSage = sage || base.extension<_MealsSageAccent>() != null;
    final green = useSage
        ? diaryAccent(Brightness.dark)
        : DigiGymDarkColors.loginGreen;
    const ink = DigiGymDarkColors.graphite;
    final surfaces = base.extension<DigiGymSurfaces>() ?? DigiGymSurfaces.dark;
    final container = Color.alphaBlend(
      green.withValues(alpha: .16),
      base.colorScheme.surface,
    );
    WidgetStateProperty<Color?> enabledColor(
      Color color,
      WidgetStateProperty<Color?>? previous,
    ) => WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? previous?.resolve(states)
          : color,
    );
    // Change only primary text colors; preserve secondary/semantic styles and
    // keep onSurface intact because cards also use it for fills and dividers.
    TextStyle? soften(TextStyle? style) =>
        style != null &&
            style.foreground == null &&
            (style.color == null ||
                style.color == base.colorScheme.onSurface ||
                style.color == Colors.white)
        ? style.copyWith(color: softPrimaryText)
        : style;
    final typography = base.textTheme;
    final primaryText = useSage
        ? typography.copyWith(
            displayLarge: soften(typography.displayLarge),
            displayMedium: soften(typography.displayMedium),
            displaySmall: soften(typography.displaySmall),
            headlineLarge: soften(typography.headlineLarge),
            headlineMedium: soften(typography.headlineMedium),
            headlineSmall: soften(typography.headlineSmall),
            titleLarge: soften(typography.titleLarge),
            titleMedium: soften(typography.titleMedium),
            titleSmall: soften(typography.titleSmall),
            bodyLarge: soften(typography.bodyLarge),
            bodyMedium: soften(typography.bodyMedium),
            bodySmall: soften(typography.bodySmall),
            labelLarge: soften(typography.labelLarge),
            labelMedium: soften(typography.labelMedium),
            labelSmall: soften(typography.labelSmall),
          )
        : typography;
    final tileTitle =
        base.listTileTheme.titleTextStyle ??
        (base.useMaterial3 || base.listTileTheme.style == ListTileStyle.drawer
            ? typography.bodyLarge
            : typography.titleMedium);
    final filled = base.filledButtonTheme.style ?? const ButtonStyle();
    final outlined = base.outlinedButtonTheme.style ?? const ButtonStyle();
    final text = base.textButtonTheme.style ?? const ButtonStyle();
    final icon = base.iconButtonTheme.style ?? const ButtonStyle();
    return base.copyWith(
      primaryColor: green,
      textTheme: primaryText,
      colorScheme: base.colorScheme.copyWith(
        primary: green,
        onPrimary: ink,
        primaryContainer: container,
        onPrimaryContainer: green,
        secondary: green,
        onSecondary: ink,
        secondaryContainer: container,
        onSecondaryContainer: green,
      ),
      extensions: [
        ...base.extensions.values.where(
          (value) => value is! DigiGymSurfaces && value is! _MealsSageAccent,
        ),
        if (useSage) const _MealsSageAccent(),
        surfaces.copyWith(
          accent: green,
          onAccent: ink,
          // Keep the existing signature navigation green independent of sage.
          navigationActive: DigiGymDarkColors.loginGreen,
        ),
      ],
      filledButtonTheme: useSage
          ? FilledButtonThemeData(
              style: filled.copyWith(
                backgroundColor: enabledColor(green, filled.backgroundColor),
                foregroundColor: enabledColor(ink, filled.foregroundColor),
              ),
            )
          : base.filledButtonTheme,
      outlinedButtonTheme: useSage
          ? OutlinedButtonThemeData(
              style: outlined.copyWith(
                foregroundColor: enabledColor(green, outlined.foregroundColor),
                side: WidgetStateProperty.resolveWith((states) {
                  final previous = outlined.side?.resolve(states);
                  if (states.contains(WidgetState.disabled)) return previous;
                  return (previous ?? const BorderSide()).copyWith(
                    color: green,
                  );
                }),
              ),
            )
          : base.outlinedButtonTheme,
      textButtonTheme: useSage
          ? TextButtonThemeData(
              style: text.copyWith(
                foregroundColor: enabledColor(green, text.foregroundColor),
              ),
            )
          : base.textButtonTheme,
      iconButtonTheme: useSage
          ? IconButtonThemeData(
              style: icon.copyWith(
                foregroundColor: enabledColor(green, icon.foregroundColor),
              ),
            )
          : base.iconButtonTheme,
      expansionTileTheme: useSage
          ? base.expansionTileTheme.copyWith(textColor: green, iconColor: green)
          : base.expansionTileTheme,
      snackBarTheme: useSage
          ? base.snackBarTheme.copyWith(actionTextColor: green)
          : base.snackBarTheme,
      iconTheme: base.iconTheme.copyWith(color: green),
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: green,
        titleTextStyle: useSage
            ? soften(tileTitle)
            : base.listTileTheme.titleTextStyle,
      ),
      tabBarTheme: base.tabBarTheme.copyWith(
        labelColor: green,
        indicatorColor: green,
      ),
      textSelectionTheme: base.textSelectionTheme.copyWith(
        cursorColor: green,
        selectionColor: green.withValues(alpha: .24),
        selectionHandleColor: green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return base.brightness == Brightness.dark
        ? Theme(
            data: apply(
              base,
              sage: !kIsWeb && usesWorkoutCardTypography(context),
            ),
            child: child,
          )
        : child;
  }
}

/// A captured Theme marker, so popup routes retain the local Meals scope.
class _MealsSageAccent extends ThemeExtension<_MealsSageAccent> {
  const _MealsSageAccent();
  @override
  _MealsSageAccent copyWith() => this;
  @override
  _MealsSageAccent lerp(covariant _MealsSageAccent? other, double t) => this;
}
