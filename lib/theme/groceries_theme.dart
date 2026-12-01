import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../config/platform_features.dart';
import '../widgets/duo_layout.dart';
import 'digigym_dashboard_theme.dart';
import 'meals_theme.dart';

/// Groceries opts into the already-approved Meals sage control treatment.
/// The scope stays below main navigation and never changes other screens.
class GroceriesTheme extends StatelessWidget {
  const GroceriesTheme({super.key, required this.child});
  final Widget child;

  static bool isNativeDuo(BuildContext context) =>
      !kIsWeb &&
      Theme.of(context).platform == TargetPlatform.iOS &&
      DuoLayout.poseOf(context) != null &&
      DuoLayout.regionsOf(context) != null;

  static bool usesCurrentPresentation(BuildContext context) =>
      DigiGymFeatures.androidPresentation(context) || isNativeDuo(context);

  static Color? sageAccentOf(BuildContext context) =>
      usesCurrentPresentation(context) &&
          Theme.of(context).brightness == Brightness.dark
      ? MealsTheme.diaryAccent(Brightness.dark)
      : null;

  static Color actionColor(BuildContext context) =>
      sageAccentOf(context) ?? DigiGymActionColors.of(context);

  static ThemeData apply(BuildContext context, ThemeData base) =>
      sageAccentOf(context) == null ? base : MealsTheme.apply(base, sage: true);

  @override
  Widget build(BuildContext context) => sageAccentOf(context) == null
      ? child
      : Theme(data: apply(context, Theme.of(context)), child: child);
}
