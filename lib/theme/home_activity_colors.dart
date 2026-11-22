import 'package:flutter/material.dart' show Brightness, Color;

/// Home-only semantic colors; this does not configure the application's theme.
abstract final class HomeActivityColors {
  static const calorieOrange = Color(0xFFFF8800);
  static const lightCalorieOrange = Color(0xFFC45412);

  static Color calories(Brightness brightness) =>
      brightness == Brightness.light ? lightCalorieOrange : calorieOrange;
}
