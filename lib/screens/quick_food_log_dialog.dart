import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';

import '../services/nutrition_controller.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../widgets/digigym_dialog.dart';

enum QuickFoodLogResult { saved, detailed }

class QuickFoodLogDialog extends StatefulWidget {
  final NutritionController controller;
  const QuickFoodLogDialog({super.key, required this.controller});

  @override
  State<QuickFoodLogDialog> createState() => _QuickFoodLogDialogState();
}

class _QuickFoodLogDialogState extends State<QuickFoodLogDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _request = nutritionRequestId();
  late final DateTime _day;
  ({String name, FoodPortion portion, DateTime at})? _attempt;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _day = widget.controller.date;
  }

  Widget _actions(BuildContext context) {
    final theme = Theme.of(context);
    final red = theme.colorScheme.error;
    const shape = StadiumBorder();
    const size = Size(48, 48);
    const padding = EdgeInsets.symmetric(horizontal: 12);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('cancel-quick-log'),
              style: OutlinedButton.styleFrom(
                foregroundColor: red,
                backgroundColor: red.withValues(
                  alpha: theme.brightness == Brightness.dark ? .10 : .05,
                ),
                side: BorderSide(color: red.withValues(alpha: .4)),
                minimumSize: size,
                padding: padding,
                shape: shape,
              ),
              onPressed: _saving ? null : () => Navigator.pop(context),
              child: const Text('Cancel', textAlign: TextAlign.center),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              key: const ValueKey('save-quick-log'),
              style: FilledButton.styleFrom(
                // The existing deep brand green keeps white text legible in
                // both palettes, including the dark theme's brighter accents.
                backgroundColor: DigiGymSurfaces.light.accent,
                foregroundColor: Colors.white,
                minimumSize: size,
                padding: padding,
                shape: shape,
              ),
              onPressed: _saving ? null : _save,
              child: Text(
                _saving ? 'Saving…' : 'Save Entry',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    for (final field in [_name, _calories, _protein, _carbs, _fat]) {
      field.dispose();
    }
    super.dispose();
  }

  Widget _number(
    String label,
    String key,
    TextEditingController field, {
    bool required = false,
  }) => TextFormField(
    key: ValueKey(key),
    controller: field,
    enabled: !_saving && _attempt == null,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(labelText: label),
    validator: (text) {
      if (!required && (text == null || text.trim().isEmpty)) return null;
      final value = double.tryParse(text?.trim() ?? '');
      if (value == null ||
          !value.isFinite ||
          value < 0 ||
          value > NutritionMath.maximum) {
        return 'Enter a number from 0 to 100,000.';
      }
      return null;
    },
  );

  double? _macro(TextEditingController field) =>
      field.text.trim().isEmpty ? null : double.parse(field.text.trim());

  Future<void> _save() async {
    final data = widget.controller;
    if (_saving || data.busy || !_form.currentState!.validate()) return;
    if (!data.current || data.date != _day) {
      setState(
        () => _error = 'The account or diary date changed. Reopen Quick Log.',
      );
      return;
    }
    // A retry must send the original snapshot, including its timestamp, because
    // the backend may have saved it before a connection failure was reported.
    final now = data.clock().toLocal();
    final attempt = _attempt ??= (
      name: _name.text.trim(),
      portion: FoodPortion(
        quantity: 1,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: double.parse(_calories.text.trim()),
        referenceProtein: _macro(_protein),
        referenceCarbs: _macro(_carbs),
        referenceFat: _macro(_fat),
        sourceType: 'custom',
      ),
      at: DateTime(
        _day.year,
        _day.month,
        _day.day,
        now.hour,
        now.minute,
        now.second,
        now.millisecond,
        now.microsecond,
      ),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await data.mutate(
        () => data.source.saveFood(
          name: attempt.name,
          portion: attempt.portion,
          consumedAt: attempt.at,
          category: 'Snacks',
          requestId: _request,
        ),
        food: true,
      );
      if (mounted && saved != null) {
        Navigator.pop(context, QuickFoodLogResult.saved);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not save. Check your connection and retry this entry.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: DigiGymDialog(
      title: 'Quick Log',
      translucentSurface: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const ValueKey('quick-log-name'),
              controller: _name,
              enabled: !_saving && _attempt == null,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Food Name'),
              validator: (value) {
                try {
                  NutritionMath.name(value ?? '');
                  return null;
                } on ArgumentError catch (error) {
                  return '${error.message}';
                }
              },
            ),
            const SizedBox(height: 10),
            _number(
              'Calories',
              'quick-log-calories',
              _calories,
              required: true,
            ),
            const SizedBox(height: 10),
            _number('Protein (g, optional)', 'quick-log-protein', _protein),
            const SizedBox(height: 10),
            _number('Carbs (g, optional)', 'quick-log-carbs', _carbs),
            const SizedBox(height: 10),
            _number('Fat (g, optional)', 'quick-log-fat', _fat),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [_actions(context)],
    ),
  );
}
