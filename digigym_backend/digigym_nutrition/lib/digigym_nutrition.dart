/// Pure Dart rules shared by the Flutter application and authenticated server.
library;

typedef PortionTotals = ({
  int calories,
  double? protein,
  double? carbs,
  double? fat,
});

abstract final class NutritionMath {
  static const categories = ['Breakfast', 'Lunch', 'Dinner', 'Snacks'];
  static const units = ['serving', 'piece', 'g', 'oz', 'ml', 'cup'];
  static const maximum = 100000.0;
  static String unitLabel(String unit) => unit == 'cup'
      ? 'cup (US)'
      : unit == 'oz'
      ? 'oz (weight)'
      : unit;

  static void name(String value) {
    if (value.trim().isEmpty || value.trim().length > 200) {
      throw ArgumentError('Enter a food or plan name of 1–200 characters.');
    }
  }

  static void category(String? value) {
    if (value != null && !categories.contains(value)) {
      throw ArgumentError('Choose Breakfast, Lunch, Dinner or Snacks.');
    }
  }

  static void amount(double value, {bool positive = false}) {
    if (!value.isFinite ||
        value > maximum ||
        value < (positive ? .000001 : 0)) {
      throw ArgumentError(
        'Enter a finite ${positive ? 'positive' : 'non-negative'} amount up to 100,000.',
      );
    }
  }

  static String group(String unit) => switch (unit) {
    'g' || 'oz' => 'mass',
    'ml' || 'cup' => 'volume',
    'piece' || 'serving' => unit,
    _ => throw ArgumentError('Unknown serving unit.'),
  };

  static List<String> compatibleUnits(String unit) =>
      units.where((candidate) => group(candidate) == group(unit)).toList();

  static double _base(double quantity, String unit) =>
      quantity *
      switch (unit) {
        'oz' => 28.349523125,
        'cup' =>
          236.5882365, // US cup; never a conversion between mass and volume.
        _ => 1.0,
      };

  static PortionTotals scale({
    required double quantity,
    required String unit,
    required double referenceQuantity,
    required String referenceUnit,
    required double referenceCalories,
    double? referenceProtein,
    double? referenceCarbs,
    double? referenceFat,
  }) {
    amount(quantity, positive: true);
    amount(referenceQuantity, positive: true);
    if (group(unit) != group(referenceUnit)) {
      throw ArgumentError('These serving units have no documented conversion.');
    }
    final factor =
        _base(quantity, unit) / _base(referenceQuantity, referenceUnit);
    double? scaled(double? value) {
      if (value == null) return null;
      amount(value);
      final result = value * factor;
      amount(result);
      return result;
    }

    return (
      calories: scaled(referenceCalories)!.round(),
      protein: scaled(referenceProtein),
      carbs: scaled(referenceCarbs),
      fat: scaled(referenceFat),
    );
  }

  static String format(num value) =>
      value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
}
