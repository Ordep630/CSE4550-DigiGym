import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PortionTotals scale({
    double quantity = 1.5,
    String unit = 'serving',
    double referenceQuantity = 1,
    String referenceUnit = 'serving',
    double calories = 201.3,
    double? protein = 10,
    double? carbs = 20,
    double? fat = 3,
  }) => NutritionMath.scale(
    quantity: quantity,
    unit: unit,
    referenceQuantity: referenceQuantity,
    referenceUnit: referenceUnit,
    referenceCalories: calories,
    referenceProtein: protein,
    referenceCarbs: carbs,
    referenceFat: fat,
  );

  test(
    'fractional portions scale independent label calories and known macros',
    () {
      final values = scale();
      expect(values, (calories: 302, protein: 15.0, carbs: 30.0, fat: 4.5));
      expect(scale(protein: null).protein, isNull);
      expect(scale(protein: 0).protein, 0);
    },
  );
  test('mass and volume convert only within their documented dimensions', () {
    expect(
      scale(
        quantity: 150,
        unit: 'g',
        referenceQuantity: 100,
        referenceUnit: 'g',
      ).calories,
      302,
    );
    expect(
      scale(
        quantity: 1,
        unit: 'oz',
        referenceQuantity: 28.349523125,
        referenceUnit: 'g',
      ).calories,
      201,
    );
    expect(
      scale(
        quantity: 1,
        unit: 'cup',
        referenceQuantity: 236.5882365,
        referenceUnit: 'ml',
      ).calories,
      201,
    );
    expect(
      scale(quantity: 2, unit: 'piece', referenceUnit: 'piece').calories,
      403,
    );
    expect(() => scale(unit: 'g'), throwsArgumentError);
    expect(() => scale(unit: 'cup', referenceUnit: 'g'), throwsArgumentError);
  });
  test('repeated edits always use the original fractional reference', () {
    for (var i = 0; i < 50; i++) {
      expect(scale(quantity: 1).calories, 201);
      expect(scale(quantity: 1.5).calories, 302);
    }
  });
  for (final invalid in [0.0, -1.0, double.nan, double.infinity, 100001.0]) {
    test(
      'invalid quantity $invalid is rejected',
      () => expect(() => scale(quantity: invalid), throwsArgumentError),
    );
  }
  for (final invalid in [-1.0, double.nan, double.infinity, 100001.0]) {
    test(
      'invalid nutrient $invalid is rejected',
      () => expect(() => scale(protein: invalid), throwsArgumentError),
    );
  }
  test(
    'scaled overflow is rejected',
    () => expect(() => scale(quantity: 100000), throwsArgumentError),
  );
}
