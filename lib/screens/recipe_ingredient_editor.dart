import 'package:flutter/material.dart';

import '../data/grocery_catalog.dart';
import '../models/grocery_amount.dart';
import '../models/meal.dart';
import '../models/meal_recipe.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/grocery_unit_selector.dart';

Future<RecipeIngredient?> editRecipeIngredient(
  BuildContext context, {
  RecipeIngredient? ingredient,
}) async {
  final name = TextEditingController(text: ingredient?.name ?? '');
  final quantity = TextEditingController(
    text: ingredient?.amount.number ?? '1',
  );
  var unit = ingredient?.amount.unit ?? GroceryUnit.gram;
  var category = ingredient?.category ?? GroceryCategory.pantry;
  String? catalogId = ingredient?.catalogId,
      ingredientId = ingredient?.ingredientId;
  var searching = ingredient == null;
  var needsAmount = false;
  String? error;
  final result = await showDialog<RecipeIngredient>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => DigiGymDialog(
        title: ingredient == null ? 'Add Ingredient' : 'Edit Ingredient',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('recipe-ingredient-name'),
              controller: name,
              decoration: const InputDecoration(labelText: 'Ingredient name'),
              maxLength: 100,
              onChanged: (_) => update(() {
                searching = true;
                catalogId = null;
                ingredientId = null;
              }),
            ),
            if (searching && name.text.trim().isNotEmpty)
              for (final entry in searchGroceries(name.text).take(4))
                ListTile(
                  dense: true,
                  title: Text(entry.name),
                  onTap: () => update(() {
                    name.text = entry.name;
                    category = entry.category;
                    catalogId = entry.id;
                    ingredientId = null;
                    searching = false;
                    final oil = entry.id == 'olive-oil';
                    unit = oil
                        ? GroceryUnit.tablespoon
                        : entry.amount.unit.group == GroceryUnitGroup.individual
                        ? entry.amount.unit
                        : GroceryUnit.gram;
                    quantity.text = unit == GroceryUnit.gram ? '100' : '1';
                  }),
                ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('recipe-ingredient-quantity'),
              controller: quantity,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Recipe quantity',
                helperText: needsAmount
                    ? 'Enter a quantity in ${unit.label}. No conversion was made.'
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            GroceryUnitSelector(
              value: unit,
              onChanged: (next) => update(() {
                final old = GroceryAmount.parse(quantity.text, unit);
                GroceryAmount? converted;
                try {
                  converted = old?.converted(next);
                } on ArgumentError {
                  converted = null;
                }
                unit = next;
                quantity.text = converted?.number ?? '';
                needsAmount = converted == null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<GroceryCategory>(
              key: ValueKey(('ingredient-category', category)),
              initialValue: category,
              decoration: const InputDecoration(labelText: 'Grocery category'),
              isExpanded: true,
              items: [
                for (final c in GroceryCategory.values)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (c) => update(() => category = c!),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('save-recipe-ingredient'),
            onPressed: () {
              final amount =
                  ingredient?.amount.unit == unit &&
                      quantity.text == ingredient?.amount.number
                  ? ingredient!.amount
                  : GroceryAmount.parse(quantity.text, unit);
              if (name.text.trim().isEmpty || amount == null) {
                update(
                  () => error = 'Enter an ingredient and a positive quantity.',
                );
                return;
              }
              Navigator.pop(
                context,
                RecipeIngredient(
                  name: name.text.trim(),
                  category: category,
                  amount: amount,
                  catalogId: catalogId,
                  ingredientId: ingredientId,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  Future<void>.delayed(const Duration(milliseconds: 400), () {
    name.dispose();
    quantity.dispose();
  });
  return result;
}
