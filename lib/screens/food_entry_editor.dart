import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';

import '../widgets/duo_layout.dart';

import '../models/meal.dart';
import '../models/nutrition.dart';
import '../services/nutrition_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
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
                              '${NutritionMath.format(food.portion.referenceCalories)} Cal per '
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
  const FoodEntryEditor({
    super.key,
    required this.controller,
    this.template,
    this.entry,
    this.planId,
    this.planItem,
    this.planDay,
    this.category,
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

  @override
  void initState() {
    super.initState();
    final template = widget.entry != null
        ? FoodTemplate.entry(widget.entry!)
        : widget.planItem != null
        ? FoodTemplate(widget.planItem!.name, widget.planItem!.portion)
        : widget.template ?? FoodTemplate('', manualFoodPortion());
    _original = template.portion;
    _name = TextEditingController(text: template.name);
    _quantity = TextEditingController(text: _original.quantity.toString());
    _referenceQuantity = TextEditingController(
      text: _original.referenceQuantity.toString(),
    );
    _calories = TextEditingController(
      text: template.name.trim().isEmpty
          ? ''
          : _original.referenceCalories.toString(),
    );
    _protein = TextEditingController(
      text: _original.referenceProtein == null
          ? ''
          : _original.referenceProtein!.toString(),
    );
    _carbs = TextEditingController(
      text: _original.referenceCarbs == null
          ? ''
          : _original.referenceCarbs!.toString(),
    );
    _fat = TextEditingController(
      text: _original.referenceFat == null
          ? ''
          : _original.referenceFat!.toString(),
    );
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

  FoodPortion _portion() => _original.copyWith(
    quantity: _number(_quantity),
    unit: _unit,
    referenceQuantity: _number(_referenceQuantity),
    referenceUnit: _referenceUnit,
    referenceCalories: _number(_calories),
    referenceProtein: _macro(_protein, _original.referenceProtein),
    referenceCarbs: _macro(_carbs, _original.referenceCarbs),
    referenceFat: _macro(_fat, _original.referenceFat),
  );

  Future<void> _save() async {
    if (_saving || widget.controller.busy) return;
    try {
      NutritionMath.name(_name.text);
      final portion = _portion();
      portionTotals(portion);
      setState(() {
        _saving = true;
        _error = null;
      });
      final result = await widget.controller.mutate(
        () => _planning
            ? widget.controller.source.savePlanItem(
                id: widget.planItem?.id,
                planId: widget.planId!,
                day: _day,
                category: _category,
                name: _name.text,
                portion: portion,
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
      if (mounted && result != null) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ArgumentError ? '${error.message}' : 'Could not save. Check your connection and retry. Your changes are still here.',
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
    Widget preview;
    try {
      final values = portionTotals(_portion());
      String macro(double? value) =>
          value == null ? 'unknown' : '${NutritionMath.format(value)} g';
      preview = Text(
        '${values.calories} Cal · Protein ${macro(values.protein)}\n'
        'Carbs ${macro(values.carbs)} · Fat ${macro(values.fat)}',
        key: const ValueKey('portion-preview'),
        style: Theme.of(context).textTheme.titleSmall,
      );
    } catch (_) {
      preview = const Text(
        'Complete the serving and nutrition fields to preview this portion.',
      );
    }
    return DuoSafeRoute(
      child: Theme(
        data: DigiGymDashboardTheme.content(Theme.of(context)),
        child: DigiGymAtmosphericBackground(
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
            body: SafeArea(
              top: false,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(20),
                children: [
                  TextField(
                    key: const ValueKey('food-name'),
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 200,
                    decoration: const InputDecoration(labelText: 'Food name'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const ValueKey('food-category'),
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Meal category',
                    ),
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
                    _numeric('Quantity consumed', _quantity, 'food-quantity'),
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
                  const SizedBox(height: 12),
                  ExpansionTile(
                    initiallyExpanded: _name.text.trim().isEmpty,
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Reference serving & nutrition'),
                    subtitle: const Text(
                      'Values below describe one reference amount. Blank macros mean unknown.',
                    ),
                    children: [
                      if (_original.description != null)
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
                      _numeric(
                        'Protein (g, optional)',
                        _protein,
                        'food-protein',
                      ),
                      const SizedBox(height: 12),
                      _numeric(
                        'Carbohydrates (g, optional)',
                        _carbs,
                        'food-carbs',
                      ),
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
                  else
                    OutlinedButton.icon(
                      key: const ValueKey('food-consumed-time'),
                      onPressed: _saving ? null : _dateTime,
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        '${MaterialLocalizations.of(context).formatMediumDate(_at)} · ${TimeOfDay.fromDateTime(_at).format(context)}',
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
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
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
