import 'meal.dart';
import 'grocery_amount.dart';

/// Reusable purchase preference. It has no checkbox or meal-source state.
class GroceryLibraryItem {
  final String id;
  final String name;
  final GroceryCategory category;
  final GroceryAmount preferredAmount;
  final String? catalogId;
  final String? ingredientId;
  final List<String> sourceRefs;
  const GroceryLibraryItem({
    required this.id,
    required this.name,
    required this.category,
    required this.preferredAmount,
    this.catalogId,
    this.ingredientId,
    this.sourceRefs = const [],
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'preferredAmount': preferredAmount.toJson(),
    'catalogId': catalogId,
    'ingredientId': ingredientId,
    'sourceRefs': sourceRefs,
  };
  factory GroceryLibraryItem.fromJson(Map<String, dynamic> json) =>
      GroceryLibraryItem(
        id: json['id'] as String,
        name: json['name'] as String,
        category: GroceryCategory.values.byName(json['category'] as String),
        preferredAmount: GroceryAmount.fromJson(
          Map<String, dynamic>.from(json['preferredAmount'] as Map),
        ),
        catalogId: json['catalogId'] as String?,
        ingredientId: json['ingredientId'] as String?,
        sourceRefs: List<String>.from(json['sourceRefs'] as List? ?? const []),
      );
}

class GroceryItem {
  final String id;
  final String name;
  final GroceryCategory category;
  final List<IngredientQuantity> quantities;
  final bool purchased;
  final bool custom;
  final GroceryAmount? amount;
  final String? ingredientId;
  final String? catalogId;
  final String? libraryId;
  final List<String> sourceRefs;
  final bool overridden;
  final bool shoppingDefault;
  GroceryItem({
    required this.id,
    required this.name,
    required this.category,
    List<IngredientQuantity> quantities = const [],
    this.purchased = false,
    this.custom = false,
    this.amount,
    this.ingredientId,
    this.catalogId,
    this.libraryId,
    this.sourceRefs = const [],
    this.overridden = false,
    this.shoppingDefault = false,
  }) : quantities = List.unmodifiable(quantities);

  String get quantityLabel => shoppingDefault && !overridden && amount != null
      ? '${amount!.label} · suggested purchase'
      : sourceRefs.isNotEmpty && !overridden && quantities.isNotEmpty
      ? mergeIngredientQuantities(quantities).map((q) => q.label).join(' · ')
      : amount?.label ??
            quantities.map((quantity) => quantity.label).join(' · ');
  GroceryItem withPurchased(bool value) => GroceryItem(
    id: id,
    name: name,
    category: category,
    quantities: quantities,
    purchased: value,
    custom: custom,
    amount: amount,
    ingredientId: ingredientId,
    catalogId: catalogId,
    libraryId: libraryId,
    sourceRefs: sourceRefs,
    overridden: overridden,
    shoppingDefault: shoppingDefault,
  );
  GroceryItem copyWith({
    String? name,
    GroceryCategory? category,
    GroceryAmount? amount,
    bool? purchased,
    bool? overridden,
    List<String>? sourceRefs,
    bool? shoppingDefault,
    String? libraryId,
  }) => GroceryItem(
    id: id,
    name: name ?? this.name,
    category: category ?? this.category,
    quantities: quantities,
    custom: custom,
    amount: amount ?? this.amount,
    purchased: purchased ?? this.purchased,
    ingredientId: ingredientId,
    catalogId: catalogId,
    libraryId: libraryId ?? this.libraryId,
    sourceRefs: sourceRefs ?? this.sourceRefs,
    overridden: overridden ?? this.overridden,
    shoppingDefault: shoppingDefault ?? this.shoppingDefault,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'purchased': purchased,
    'custom': custom,
    'amount': amount?.toJson(),
    'ingredientId': ingredientId,
    'catalogId': catalogId,
    if (libraryId != null) 'libraryId': libraryId,
    'sourceRefs': sourceRefs,
    'overridden': overridden,
    'shoppingDefault': shoppingDefault,
    'quantities': [
      for (final q in quantities) {'amount': q.amount, 'unit': q.unit.name},
    ],
  };
  factory GroceryItem.fromJson(Map<String, dynamic> j) => GroceryItem(
    id: j['id'] as String,
    name: j['name'] as String,
    category: GroceryCategory.values.byName(j['category'] as String),
    purchased: j['purchased'] as bool,
    custom: j['custom'] as bool,
    amount: j['amount'] == null
        ? null
        : GroceryAmount.fromJson(Map<String, dynamic>.from(j['amount'] as Map)),
    ingredientId: j['ingredientId'] as String?,
    catalogId: j['catalogId'] as String?,
    libraryId: j['libraryId'] as String?,
    sourceRefs: List<String>.from(j['sourceRefs'] as List),
    overridden: j['overridden'] as bool,
    shoppingDefault: j['shoppingDefault'] as bool? ?? false,
    quantities: [
      for (final q in j['quantities'] as List)
        IngredientQuantity(
          (q['amount'] as num).toDouble(),
          IngredientUnit.values.byName(q['unit'] as String),
        ),
    ],
  );
}

/// Same dimensions combine; e.g. kg+g combine, but g+items never do.
List<IngredientQuantity> mergeIngredientQuantities(
  Iterable<IngredientQuantity> quantities,
) {
  final totals = <IngredientUnit, double>{};
  for (final quantity in quantities) {
    totals.update(
      quantity.baseUnit,
      (value) => value + quantity.baseAmount,
      ifAbsent: () => quantity.baseAmount,
    );
  }
  return List.unmodifiable([
    for (final unit in IngredientUnit.values)
      if (totals.containsKey(unit)) IngredientQuantity(totals[unit]!, unit),
  ]);
}

List<GroceryItem> generateGroceries(Iterable<Meal> meals) {
  final ingredients = <String, FoodIngredient>{};
  final amounts = <String, List<IngredientQuantity>>{};
  for (final meal in meals) {
    for (final item in meal.ingredients) {
      final id = item.ingredient.id;
      ingredients[id] = item.ingredient;
      amounts.putIfAbsent(id, () => []).add(item.quantity);
    }
  }
  return List.unmodifiable([
    for (final entry in ingredients.entries)
      GroceryItem(
        id: entry.key,
        name: entry.value.name,
        category: entry.value.category,
        quantities: mergeIngredientQuantities(amounts[entry.key]!),
      ),
  ]);
}
