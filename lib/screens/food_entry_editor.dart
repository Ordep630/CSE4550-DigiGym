import '../services/account_document_storage.dart';

import 'dart:math' as math;

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../widgets/duo_layout.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../models/meal_recipe.dart';
import 'recipe_ingredient_editor.dart';
import '../services/nutrition_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/meals_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/meal_nutrition_summary.dart';
import '../widgets/digigym_atmospheric_background.dart';
import '../widgets/workout_app_bar.dart';

FoodPortion manualFoodPortion() => FoodPortion(
  quantity: 1,
  unit: 'serving',
  referenceQuantity: 1,
  referenceUnit: 'serving',
  referenceCalories: 0,
  sourceType: 'custom',
);

Future<FoodTemplate?> chooseNutritionFood(
  BuildContext context,
  NutritionController controller,
  List<Meal> meals,
) {
  var query = '';
  return showModalBottomSheet<FoodTemplate>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, available) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Choose food',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('food-picker-search'),
                    decoration: const InputDecoration(
                      labelText: 'Search meals and recent foods',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) => update(() => query = value),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: available.maxHeight * .4,
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final food in controller.foods(meals, query))
                          ListTile(
                            title: Text(food.name),
                            subtitle: Text(
                              '${hasKnownMealCalories(food.portion) ? '${NutritionMath.format(food.portion.referenceCalories)} Cal' : 'Nutrition unknown'} per '
                              '${NutritionMath.format(food.portion.referenceQuantity)} ${food.portion.referenceUnit}',
                            ),
                            onTap: () => Navigator.pop(context, food),
                          ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    key: const ValueKey('manual-food-entry'),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Enter food manually'),
                    onPressed: () => Navigator.pop(
                      context,
                      FoodTemplate('', manualFoodPortion()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class FoodEntryEditor extends StatefulWidget {
  final NutritionController controller;
  final FoodTemplate? template;
  final FoodEntry? entry;
  final int? planId;
  final MealPlanItem? planItem;
  final int? planDay;
  final String? category;
  final bool duoDiary;
  final bool embedded;
  final ValueChanged<bool>? onFinished;
  const FoodEntryEditor({
    super.key,
    required this.controller,
    this.template,
    this.entry,
    this.planId,
    this.planItem,
    this.planDay,
    this.category,
    this.duoDiary = false,
    this.embedded = false,
    this.onFinished,
  });
  @override
  State<FoodEntryEditor> createState() => _FoodEntryEditorState();
}

class _FoodEntryEditorState extends State<FoodEntryEditor> {
  late FoodPortion _original;
  late TextEditingController _name,
      _quantity,
      _referenceQuantity,
      _calories,
      _protein,
      _carbs,
      _fat;
  late String _unit, _referenceUnit, _category;
  late DateTime _at;
  late int _day;
  final _request = nutritionRequestId();
  bool _saving = false;
  String? _error;
  bool get _planning => widget.planId != null;
  late List<RecipeIngredient> _ingredients;
  bool _ingredientsChanged = false;
  CustomMealRecipe? _savedRecipe;
  String? _recipeSignature;
  Map<TextEditingController, ({String display, double exact})>? _displayNumbers;

  TextEditingController _numberController(double value) {
    if (!widget.duoDiary) return TextEditingController(text: value.toString());
    // Trim binary floating-point noise for editing, retaining the exact value
    // unless the user changes that field's displayed text.
    final parts = value.toStringAsPrecision(15).split('e');
    final mantissa = parts.first.contains('.')
        ? parts.first
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '')
        : parts.first;
    final display = parts.length == 1 ? mantissa : '${mantissa}e${parts.last}';
    final field = TextEditingController(text: display);
    (_displayNumbers ??= {})[field] = (display: display, exact: value);
    return field;
  }

  void _finish(bool saved) {
    if (widget.onFinished case final finished?) {
      finished(saved);
    } else {
      Navigator.pop(context, saved);
    }
  }

  @override
  void initState() {
    super.initState();
    final template = widget.entry != null
        ? FoodTemplate.entry(widget.entry!)
        : widget.planItem != null
        ? FoodTemplate(widget.planItem!.name, widget.planItem!.portion)
        : widget.template ?? FoodTemplate('', manualFoodPortion());
    _original = template.portion;
    _ingredients = List.of(
      widget.planItem == null
          ? widget.controller.recipeIngredients(_original)
          : widget.controller.ingredientsForItem(widget.planItem!),
    );
    _name = TextEditingController(text: template.name);
    _quantity = _numberController(_original.quantity);
    _referenceQuantity = _numberController(_original.referenceQuantity);
    _calories = template.name.trim().isEmpty || !hasKnownMealCalories(_original)
        ? TextEditingController()
        : _numberController(_original.referenceCalories);
    _protein = _original.referenceProtein == null
        ? TextEditingController()
        : _numberController(_original.referenceProtein!);
    _carbs = _original.referenceCarbs == null
        ? TextEditingController()
        : _numberController(_original.referenceCarbs!);
    _fat = _original.referenceFat == null
        ? TextEditingController()
        : _numberController(_original.referenceFat!);
    _unit = _original.unit;
    _referenceUnit = _original.referenceUnit;
    _category =
        widget.entry?.mealCategory ??
        widget.planItem?.mealCategory ??
        widget.category ??
        'Snacks';
    final now = widget.controller.clock();
    final date = widget.controller.date;
    _at =
        widget.entry?.consumedAt.toLocal() ??
        DateTime(date.year, date.month, date.day, now.hour, now.minute);
    _day = widget.planItem?.dayOfWeek ?? widget.planDay ?? date.weekday;
  }

  double _number(TextEditingController field) {
    final original = _displayNumbers?[field];
    if (original != null && field.text == original.display) {
      return original.exact;
    }
    final value = double.tryParse(field.text.trim());
    if (value == null) {
      throw ArgumentError('Enter a valid number in every required field.');
    }
    return value;
  }

  double? _macro(TextEditingController field, double? original) {
    if (field.text.trim().isEmpty) {
      if (original != null) {
        throw ArgumentError(
          'Keep existing macros or enter a new value. Blank values mean unknown.',
        );
      }
      return null;
    }
    return _number(field);
  }

  FoodPortion _portion() {
    final unknown = _planning && _calories.text.trim().isEmpty;
    return _original.copyWith(
      quantity: _number(_quantity),
      unit: _unit,
      referenceQuantity: _number(_referenceQuantity),
      referenceUnit: _referenceUnit,
      referenceCalories: unknown ? 0 : _number(_calories),
      description: unknown
          ? unknownMealNutrition
          : _original.description == unknownMealNutrition
          ? null
          : _original.description,
      referenceProtein: _macro(_protein, _original.referenceProtein),
      referenceCarbs: _macro(_carbs, _original.referenceCarbs),
      referenceFat: _macro(_fat, _original.referenceFat),
    );
  }

  Future<void> _ingredient([int? index]) async {
    final result = await editRecipeIngredient(
      context,
      ingredient: index == null ? null : _ingredients[index],
    );
    if (result != null && mounted) {
      setState(() {
        _ingredientsChanged = true;
        if (index == null) {
          _ingredients.add(result);
        } else {
          _ingredients[index] = result;
        }
      });
    }
  }

  Future<void> _save() async {
    if (_saving || widget.controller.busy) return;
    try {
      NutritionMath.name(_name.text);
      var portion = _portion();
      portionTotals(portion);
      setState(() {
        _saving = true;
        _error = null;
      });
      if (_planning &&
          (widget.controller.hasSourceRecipe(_original) ||
              _original.sourceType == 'custom' ||
              _original.sourceType == 'custom-recipe' ||
              _ingredientsChanged)) {
        final signature =
            '${_name.text}|${portion.toJson()}|${_ingredients.map((i) => i.toJson()).toList()}';
        if (_recipeSignature != signature) {
          if (!widget.controller.mealRecipes.ready) {
            await widget.controller.mealRecipes.retry();
          }
          _savedRecipe = await widget.controller.mealRecipes.save(
            _name.text.trim(),
            portion,
            _ingredients,
          );
          _recipeSignature = signature;
        }
        portion = _savedRecipe!.portion;
      }
      final result = await widget.controller.mutate(
        () => _planning
            ? widget.controller.savePlannedMeal(
                id: widget.planItem?.id,
                planId: widget.planId!,
                day: _day,
                category: _category,
                name: _name.text,
                portion: portion,
                requestId: _request,
              )
            : widget.controller.source.saveFood(
                id: widget.entry?.id,
                name: _name.text,
                portion: portion,
                consumedAt: _at,
                category: _category,
                requestId: _request,
              ),
        food: !_planning,
        planId: widget.planId,
      );
      if (mounted && result != null) _finish(true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ArgumentError
              ? '${error.message}'
              : error is AccountSyncConflict
              ? error.toString()
              : 'Could not save. Check your connection and retry. Your changes are still here.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _dateTime() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (time != null && mounted) {
      setState(
        () => _at = DateTime(
          day.year,
          day.month,
          day.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  Widget _numeric(String label, TextEditingController field, String key) =>
      TextField(
        key: ValueKey(key),
        controller: field,
        enabled: !_saving,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() {}),
      );

  @override
  Widget build(BuildContext context) {
    final nativeDuo = !kIsWeb && MealsTheme.usesWorkoutCardTypography(context);
    final refined = widget.duoDiary && nativeDuo;
    final duoPlan = _planning && nativeDuo;
    final duoScroll = refined || duoPlan;
    final unfoldedHeader =
        widget.embedded &&
        nativeDuo &&
        DuoLayout.poseOf(context) == DuoPose.expandedLandscape &&
        DuoLayout.regionsOf(context)?.display == DuoDisplay.inner;
    final media = MediaQuery.of(context);
    final bottomClearance = duoScroll
        ? math.max(
            media.viewPadding.bottom,
            math.max(media.padding.bottom, media.systemGestureInsets.bottom),
          )
        : 0.0;
    Widget dateTime() => OutlinedButton.icon(
      key: const ValueKey('food-consumed-time'),
      onPressed: _saving ? null : _dateTime,
      icon: const Icon(Icons.event_outlined),
      label: Text(
        '${MaterialLocalizations.of(context).formatMediumDate(_at)} · ${TimeOfDay.fromDateTime(_at).format(context)}',
      ),
    );
    final duoSummary = nativeDuo && (widget.entry != null || _planning);
    Widget preview;
    try {
      final values = portionTotals(_portion());
      String macro(double? value) =>
          value == null ? 'unknown' : '${NutritionMath.format(value)} g';
      preview = duoSummary
          ? MealNutritionValues(
              key: const ValueKey('portion-preview'),
              calories: hasKnownMealCalories(_portion())
                  ? values.calories
                  : null,
              protein: MealMacroPills.amount(values.protein),
              carbs: MealMacroPills.amount(values.carbs),
              fat: MealMacroPills.amount(values.fat),
            )
          : Text(
              '${!hasKnownMealCalories(_portion()) ? 'Calories unknown' : '${values.calories} Cal'} · Protein ${macro(values.protein)}\n'
              'Carbs ${macro(values.carbs)} · Fat ${macro(values.fat)}',
              key: const ValueKey('portion-preview'),
              style: Theme.of(context).textTheme.titleSmall,
            );
    } catch (_) {
      preview = const Text(
        'Complete the serving and nutrition fields to preview this portion.',
      );
    }
    final form = SafeArea(
      top: false,
      bottom: !duoScroll,
      left: !widget.embedded,
      right: !widget.embedded,
      child: ListView(
        key: widget.duoDiary || duoPlan
            ? const ValueKey('food-editor-scroll')
            : null,
        primary: widget.duoDiary || duoPlan ? false : null,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: duoScroll
            ? EdgeInsets.fromLTRB(
                refined && widget.embedded ? 0 : 20,
                20,
                refined && widget.embedded ? 0 : 20,
                20 + bottomClearance,
              )
            : const EdgeInsets.all(20),
        children: [
          TextField(
            key: const ValueKey('food-name'),
            controller: _name,
            enabled: !_saving,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: _planning ? 'Meal name' : 'Food name',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const ValueKey('food-category'),
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Meal category'),
            isExpanded: true,
            items: [
              for (final item in NutritionMath.categories)
                DropdownMenuItem(value: item, child: Text(item)),
            ],
            onChanged: _saving
                ? null
                : (value) => setState(() => _category = value!),
          ),
          const SizedBox(height: 18),
          _fieldPair(
            _numeric(
              _planning ? 'Servings planned' : 'Quantity consumed',
              _quantity,
              'food-quantity',
            ),
            DropdownButtonFormField<String>(
              key: ValueKey('portion-unit-$_referenceUnit'),
              initialValue: _unit,
              decoration: const InputDecoration(labelText: 'Unit'),
              isExpanded: true,
              items: [
                for (final unit in NutritionMath.compatibleUnits(
                  _referenceUnit,
                ))
                  DropdownMenuItem(
                    value: unit,
                    child: Text(NutritionMath.unitLabel(unit)),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _unit = value!),
            ),
          ),
          const SizedBox(height: 18),
          DashboardGlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nutrition for this portion',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                preview,
              ],
            ),
          ),
          if (_planning) ...[
            const SizedBox(height: 16),
            Text('Ingredients', style: Theme.of(context).textTheme.titleMedium),
            for (final (index, ingredient) in _ingredients.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(ingredient.name),
                subtitle: Text(ingredient.amount.label),
                onTap: _saving ? null : () => _ingredient(index),
                trailing: IconButton(
                  tooltip: 'Remove ingredient',
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _ingredients.removeAt(index);
                          _ingredientsChanged = true;
                        }),
                  icon: const Icon(Icons.close),
                ),
              ),
            if (nativeDuo)
              OutlinedButton.icon(
                key: const ValueKey('add-recipe-ingredient'),
                onPressed: _saving ? null : () => _ingredient(),
                icon: const Icon(Icons.add),
                label: const Text('Add Ingredient'),
              )
            else
              TextButton.icon(
                key: const ValueKey('add-recipe-ingredient'),
                onPressed: _saving ? null : () => _ingredient(),
                icon: const Icon(Icons.add),
                label: const Text('Add Ingredient'),
              ),
          ],
          const SizedBox(height: 12),
          if (refined && !_planning) ...[
            dateTime(),
            const SizedBox(height: 12),
          ],
          ExpansionTile(
            key: refined ? const ValueKey('food-nutrition-details') : null,
            initiallyExpanded:
                !refined && !_planning && _name.text.trim().isEmpty,
            tilePadding: EdgeInsets.zero,
            title: Text(
              refined
                  ? 'Nutrition Details'
                  : _planning
                  ? 'Nutrition details (optional)'
                  : 'Reference serving & nutrition',
            ),
            subtitle: refined
                ? null
                : const Text(
                    'Values below describe one reference amount. Blank macros mean unknown.',
                  ),
            children: [
              if (refined)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Values below describe one reference amount. Blank macros mean unknown.',
                  ),
                ),
              if (_original.description != null &&
                  _original.description != unknownMealNutrition)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_original.description!),
                ),
              _fieldPair(
                _numeric(
                  'Reference amount',
                  _referenceQuantity,
                  'food-reference-quantity',
                ),
                DropdownButtonFormField<String>(
                  initialValue: _referenceUnit,
                  decoration: const InputDecoration(
                    labelText: 'Reference unit',
                  ),
                  isExpanded: true,
                  items: [
                    for (final unit in NutritionMath.units)
                      DropdownMenuItem(
                        value: unit,
                        child: Text(NutritionMath.unitLabel(unit)),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() {
                          _referenceUnit = value!;
                          if (!NutritionMath.compatibleUnits(value)
                              .contains(_unit)) {
                            _unit = value;
                          }
                        }),
                ),
              ),
              const SizedBox(height: 12),
              _numeric(
                'Calories per reference amount',
                _calories,
                'food-reference-calories',
              ),
              const SizedBox(height: 12),
              _numeric('Protein (g, optional)', _protein, 'food-protein'),
              const SizedBox(height: 12),
              _numeric('Carbohydrates (g, optional)', _carbs, 'food-carbs'),
              const SizedBox(height: 12),
              _numeric('Fat (g, optional)', _fat, 'food-fat'),
            ],
          ),
          const SizedBox(height: 16),
          if (_planning)
            DropdownButtonFormField<int>(
              initialValue: _day,
              decoration: const InputDecoration(labelText: 'Plan day'),
              isExpanded: true,
              items: [
                for (var i = 1; i <= 7; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      const [
                        'Monday',
                        'Tuesday',
                        'Wednesday',
                        'Thursday',
                        'Friday',
                        'Saturday',
                        'Sunday',
                      ][i - 1],
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _day = value!),
            )
          else if (!refined)
            dateTime(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton.icon(
            key: const ValueKey('save-food'),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(
              _saving
                  ? 'Saving…'
                  : _planning
                  ? 'Save Planned Meal'
                  : 'Save Food',
            ),
          ),
          if (!duoScroll) const SizedBox(height: 24),
        ],
      ),
    );
    final header = Row(
      key: unfoldedHeader ? const ValueKey('duo-food-editor-header') : null,
      children: [
        if (!unfoldedHeader)
          BackButton(
            onPressed: () {
              if (!_saving) _finish(false);
            },
          ),
        Expanded(
          child: Text(
            _planning ? 'Plan Meal' : 'Edit Food',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(
          onPressed: _saving ? null : () => _finish(false),
          child: const Text('Cancel'),
        ),
      ],
    );
    final content = Theme(
      data: MealsTheme.retainAccent(
        context,
        DigiGymDashboardTheme.content(Theme.of(context)),
      ),
      child: widget.embedded
          ? Column(
              children: [
                if (unfoldedHeader)
                  Padding(
                    // Same top inset and title-row bounds as the unfolded
                    // Food Diary and Recommended details headings.
                    padding: const EdgeInsets.only(top: 16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: kMinInteractiveDimension,
                      ),
                      child: header,
                    ),
                  )
                else
                  header,
                Expanded(child: form),
              ],
            )
          : DigiGymAtmosphericBackground(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: workoutAppBar(
                  context,
                  title: _planning
                      ? 'Plan Meal'
                      : widget.entry == null
                      ? 'Log Food'
                      : 'Edit Food',
                  showBack: true,
                ),
                body: form,
              ),
            ),
    );
    return widget.embedded ? content : DuoSafeRoute(child: content);
  }

  Widget _fieldPair(Widget first, Widget second) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      if (constraints.maxWidth / scale < 300) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 12), second],
        );
      }
      return Row(
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    },
  );

  @override
  void dispose() {
    for (final field in [
      _name,
      _quantity,
      _referenceQuantity,
      _calories,
      _protein,
      _carbs,
      _fat,
    ]) {
      field.dispose();
    }
    super.dispose();
  }
}
