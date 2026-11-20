import 'package:flutter/material.dart';

/// Scoped to Food Diary labels; values and other Meals surfaces stay neutral.
class NutritionMacroColors {
  static const labelWeight = FontWeight.w600;
  final Color protein;
  final Color carbs;
  final Color fat;
  const NutritionMacroColors(this.protein, this.carbs, this.fat);

  static NutritionMacroColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const NutritionMacroColors(
          Color(0xFF4AC7E8),
          Color(0xFFF3B94F),
          Color(0xFFC4A4F7),
        )
      : const NutritionMacroColors(
          Color(0xFF126785),
          Color(0xFF8A5700),
          Color(0xFF6C3E98),
        );
}
