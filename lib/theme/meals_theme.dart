import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';
import 'digigym_dashboard_theme.dart';

/// The nutrition workspace's local accent scope. The global palettes and Light
/// mode remain unchanged, including when a different main tab becomes active.
class MealsTheme extends StatelessWidget {
  final Widget child;
  const MealsTheme({super.key, required this.child});

  /// Match exercise-card typography only on the verified iPhone Duo displays.
  /// Requiring native geometry keeps Android and ordinary iOS windows unchanged.
  static bool usesWorkoutCardTypography(BuildContext context) {
    if (Theme.of(context).platform != TargetPlatform.iOS) return false;
    return switch ((
      DuoLayout.poseOf(context),
      DuoLayout.regionsOf(context)?.display,
    )) {
      (DuoPose.closedPortrait, DuoDisplay.outer) ||
      (DuoPose.expandedLandscape, DuoDisplay.inner) => true,
      _ => false,
    };
  }

  /// Explicit Food Diary accents; never applied to the navigation theme.
  static Color diaryAccent(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFF83B7A5)
      : const Color(0xFF287A60);

  static ThemeData apply(ThemeData base) {
    if (base.brightness != Brightness.dark) return base;
    const green = DigiGymDarkColors.loginGreen;
    const ink = DigiGymDarkColors.graphite;
    final surfaces = base.extension<DigiGymSurfaces>() ?? DigiGymSurfaces.dark;
    final container = Color.alphaBlend(
      green.withValues(alpha: .16),
      base.colorScheme.surface,
    );
    return base.copyWith(
      primaryColor: green,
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
        ...base.extensions.values.where((value) => value is! DigiGymSurfaces),
        surfaces.copyWith(
          accent: green,
          onAccent: ink,
          navigationActive: green,
        ),
      ],
      iconTheme: base.iconTheme.copyWith(color: green),
      listTileTheme: base.listTileTheme.copyWith(iconColor: green),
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
        ? Theme(data: apply(base), child: child)
        : child;
  }
}
