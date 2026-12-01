import 'meal.dart';

enum GroceryUnitGroup {
  weight('Weight'),
  volume('Volume'),
  individual('Individual'),
  packaging('Packaging');

  const GroceryUnitGroup(this.label);
  final String label;
}

/// Shopping measures only. Count, whole, weight and volume are distinct.
enum GroceryUnit {
  gram('g', 'weight', 1),
  kilogram('kg', 'weight', 1000),
  ounce('oz', 'weight', 28.349523125),
  pound('lb', 'weight', 453.59237),
  milliliter('ml', 'volume', 1),
  liter('L', 'volume', 1000),
  fluidOunce('fl oz', 'volume', 29.5735295625),
  tablespoon('tbsp', 'volume', 14.78676478125),
  quart('US qt', 'volume', 946.352946),
  gallon('US gal', 'volume', 3785.411784),
  count('count', 'count', 1),
  whole('whole', 'whole', 1),
  teaspoon('tsp', 'volume', 4.92892159375),
  cup('cups', 'volume', 236.5882365),
  bag('bag', 'package:bag', 1),
  box('box', 'package:box', 1),
  can('can', 'package:can', 1),
  bottle('bottle', 'package:bottle', 1),
  bunch('bunch', 'package:bunch', 1),
  pack('pack', 'package:pack', 1);

  const GroceryUnit(this.label, this.dimension, this.factor);
  final String label;
  final String dimension;
  final double factor;
  GroceryUnitGroup get group => switch (dimension) {
    'weight' => GroceryUnitGroup.weight,
    'volume' => GroceryUnitGroup.volume,
    'whole' || 'count' => GroceryUnitGroup.individual,
    _ => GroceryUnitGroup.packaging,
  };
  List<GroceryUnit> get compatible =>
      values.where((u) => u.dimension == dimension).toList();
}

/// Millionths avoid visible binary rounding on repeated decimal additions.
/// Input accepts positive plain decimals with at most three decimal places.
class GroceryAmount {
  final int micros;
  final GroceryUnit unit;
  const GroceryAmount._(this.micros, this.unit);
  factory GroceryAmount(double value, GroceryUnit unit) {
    if (!value.isFinite || value <= 0 || value > 1000000) {
      throw ArgumentError(
        'Enter a quantity greater than 0 and at most 1,000,000.',
      );
    }
    final micros = (value * 1000000).round();
    if (micros <= 0) throw ArgumentError('Quantity is too small.');
    return GroceryAmount._(micros, unit);
  }
  static GroceryAmount? parse(String text, GroceryUnit unit) {
    if (!RegExp(r'^\d{1,7}(?:\.\d{1,3})?$').hasMatch(text.trim())) return null;
    final value = double.tryParse(text.trim());
    if (value == null ||
        value <= 0 ||
        value > 1000000 ||
        ((unit == GroceryUnit.count || unit == GroceryUnit.whole) &&
            value % 1 != 0)) {
      return null;
    }
    return GroceryAmount(value, unit);
  }

  factory GroceryAmount.ingredient(IngredientQuantity q) => GroceryAmount(
    q.baseUnit == IngredientUnit.gram
        ? q.baseAmount / 28.349523125
        : q.baseAmount,
    switch (q.baseUnit) {
      IngredientUnit.gram => GroceryUnit.ounce,
      IngredientUnit.milliliter => GroceryUnit.milliliter,
      _ => GroceryUnit.count,
    },
  );
  double get value => micros / 1000000;
  double get baseValue => value * unit.factor;
  String get number =>
      value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
  String get label =>
      '$number ${unit == GroceryUnit.cup && value == 1 ? 'cup' : unit.label}';
  GroceryAmount? converted(GroceryUnit target) =>
      unit.dimension != target.dimension
      ? null
      : GroceryAmount(baseValue / target.factor, target);
  GroceryAmount? plus(GroceryAmount other) {
    final converted = other.converted(unit);
    return converted == null
        ? null
        : GroceryAmount((micros + converted.micros) / 1000000, unit);
  }

  Map<String, Object> toJson() => {'micros': micros, 'unit': unit.name};
  factory GroceryAmount.fromJson(Map<String, dynamic> json) {
    final micros = json['micros'] as int;
    final unit = GroceryUnit.values.byName(json['unit'] as String);
    if (micros <= 0 || micros > 1000000000000) {
      throw const FormatException('Invalid quantity');
    }
    return GroceryAmount._(micros, unit);
  }
}
