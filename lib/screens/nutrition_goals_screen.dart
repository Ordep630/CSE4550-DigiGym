import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/nutrition_goal_preferences.dart';
import '../widgets/digigym_form_components.dart';

class NutritionGoalsScreen extends StatefulWidget {
  final UserProfile user;
  final NutritionGoalPreferences? preference;
  final bool embedded;

  const NutritionGoalsScreen({
    super.key,
    required this.user,
    required this.preference,
    this.embedded = false,
  });

  @override
  State<NutritionGoalsScreen> createState() => _NutritionGoalsScreenState();
}

class _NutritionGoalsScreenState extends State<NutritionGoalsScreen>
    with WidgetsBindingObserver {
  final _form = GlobalKey<FormState>();
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  bool _dirty = false;
  int _generation = 0;

  NutritionGoalPreferences? get _preference =>
      widget.preference?.accountId == widget.user.accountId
      ? widget.preference
      : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bind();
  }

  void _populate(NutritionGoalValues values) {
    String grams(double? value) => value == null
        ? ''
        : value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
    _calories.text = values.calories?.toString() ?? '';
    _protein.text = grams(values.proteinGrams);
    _carbs.text = grams(values.carbohydrateGrams);
    _fat.text = grams(values.fatGrams);
  }

  void _bind() {
    _generation++;
    _loaded = false;
    _saving = false;
    _dirty = false;
    _populate(const NutritionGoalValues());
    final preference = _preference;
    preference?.addListener(_changed);
    if (preference?.hasValues == true || preference?.ready == true) {
      _populate(preference!.values);
      _loaded = true;
    }
    if (preference?.hasValues == true ||
        preference?.ready == true ||
        preference?.error != null) {
      preference?.refresh();
    } else {
      preference?.initialize();
    }
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      final preference = _preference;
      if (!_dirty && !_saving && preference?.hasValues == true) {
        _populate(preference!.values);
        _loaded = true;
      }
    });
  }

  void _refresh() {
    if (mounted && !_dirty && !_saving) _preference?.refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      _refresh();
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addObserver(this);
    // Also load conflict controls into an already-open form after hot reload.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void didUpdateWidget(NutritionGoalsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preference != widget.preference ||
        oldWidget.user.accountId != widget.user.accountId) {
      oldWidget.preference?.removeListener(_changed);
      _bind();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.preference?.removeListener(_changed);
    for (final controller in [_calories, _protein, _carbs, _fat]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validate(String? input, {required bool calories}) {
    final text = input?.trim() ?? '';
    if (text.isEmpty) return null;
    final syntax = calories
        ? RegExp(r'^[0-9]+$')
        : RegExp(r'^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$');
    final value = calories ? int.tryParse(text) : double.tryParse(text);
    if (!syntax.hasMatch(text) ||
        value == null ||
        !NutritionGoalValues.validTarget(value)) {
      return calories
          ? 'Enter a supported positive whole number, or leave blank for suggested.'
          : 'Enter positive grams, or leave blank for Not set.';
    }
    return null;
  }

  Future<void> _save({bool restore = false}) async {
    final preference = _preference;
    if (_saving ||
        preference == null ||
        !preference.ready ||
        preference.busy ||
        preference.refreshing) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!restore && !_form.currentState!.validate()) return;
    double? grams(TextEditingController controller) =>
        controller.text.trim().isEmpty
        ? null
        : double.parse(controller.text.trim());
    final next = restore
        ? const NutritionGoalValues()
        : NutritionGoalValues(
            calories: _calories.text.trim().isEmpty
                ? null
                : int.parse(_calories.text.trim()),
            proteinGrams: grams(_protein),
            carbohydrateGrams: grams(_carbs),
            fatGrams: grams(_fat),
          );
    final generation = _generation;
    setState(() => _saving = true);
    final saved = await (restore
        ? preference.restoreSuggestedGoals()
        : preference.save(next));
    if (!mounted ||
        generation != _generation ||
        !identical(preference, _preference)) {
      return;
    }
    setState(() {
      _saving = false;
      if (saved) {
        if (restore) _form.currentState!.reset();
        _dirty = false;
        _populate(preference.values);
      }
    });
    if (saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            restore ? 'Suggested goals restored.' : 'Nutrition goals saved.',
          ),
        ),
      );
    }
  }

  Future<void> _useServerGoals() async {
    final preference = _preference;
    if (_saving ||
        preference == null ||
        preference.busy ||
        preference.refreshing ||
        preference.serverValues == null) {
      return;
    }
    final generation = _generation;
    if (_dirty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Use Server Goals?'),
          content: const Text(
            'Your unsaved values will be kept on this device for review. Replace the form with the saved server goals?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Use Server Goals'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted ||
        generation != _generation ||
        !identical(preference, _preference)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final draft = _dirty
        ? jsonEncode({
            'calories': _calories.text,
            'proteinGrams': _protein.text,
            'carbohydrateGrams': _carbs.text,
            'fatGrams': _fat.text,
          })
        : null;
    setState(() => _saving = true);
    final adopted = await preference.useServerGoals(formDraft: draft);
    if (!mounted ||
        generation != _generation ||
        !identical(preference, _preference)) {
      return;
    }
    setState(() {
      _saving = false;
      if (adopted) {
        _dirty = false;
        _loaded = true;
        _populate(preference.values);
      }
    });
  }

  String _serverSummary(NutritionGoalValues goals) {
    String grams(double? value) => value == null
        ? 'Not set'
        : '${value == value.roundToDouble() ? value.toInt() : value} g';
    return 'Server goals: ${goals.calories == null ? 'Suggested calories' : '${goals.calories} Cal'} · '
        'Protein ${grams(goals.proteinGrams)} · Carbs ${grams(goals.carbohydrateGrams)} · Fat ${grams(goals.fatGrams)}';
  }

  Widget _field(
    String id,
    String label,
    TextEditingController controller, {
    bool calories = false,
    required bool enabled,
  }) => DigiGymGlassField(
    alignLightSurface: true,
    child: TextFormField(
      key: ValueKey('nutrition-goal-$id'),
      controller: controller,
      enabled: enabled,
      onChanged: (_) => _dirty = true,
      keyboardType: TextInputType.numberWithOptions(decimal: !calories),
      textInputAction: id == 'fat'
          ? TextInputAction.done
          : TextInputAction.next,
      validator: (value) => _validate(value, calories: calories),
      decoration: digiGymFormDecoration(context, label, alignLightSurface: true)
          .copyWith(
            hintText: calories ? '${widget.user.estimatedCalories}' : 'Not set',
            helperText: calories
                ? 'Suggested: ${widget.user.estimatedCalories} Cal. Leave blank to use suggested.'
                : null,
            helperMaxLines: 3,
          ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final preference = _preference;
    final enabled =
        _loaded &&
        preference?.ready == true &&
        !preference!.busy &&
        !preference.refreshing &&
        !_saving;
    final form = Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Set your daily targets. Macro targets are optional; leave them blank for Not set.',
          ),
          const SizedBox(height: 20),
          if (preference == null)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text('Sign in to save nutrition goals on this device.'),
            ),
          if (preference != null &&
              !preference.ready &&
              preference.error == null)
            const LinearProgressIndicator(),
          _field(
            'calories',
            'Calories (Cal)',
            _calories,
            calories: true,
            enabled: enabled,
          ),
          const SizedBox(height: 15),
          _field('protein', 'Protein (g)', _protein, enabled: enabled),
          const SizedBox(height: 15),
          _field(
            'carbohydrates',
            'Carbohydrates (g)',
            _carbs,
            enabled: enabled,
          ),
          const SizedBox(height: 15),
          _field('fat', 'Fat (g)', _fat, enabled: enabled),
          if (preference?.error != null) ...[
            const SizedBox(height: 12),
            Text(
              preference!.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            if (preference.hasConflict && preference.serverValues != null) ...[
              const SizedBox(height: 8),
              Text(
                _serverSummary(preference.serverValues!),
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
              OutlinedButton(
                key: const ValueKey('use-server-nutrition-goals'),
                onPressed:
                    !preference.busy && !preference.refreshing && !_saving
                    ? _useServerGoals
                    : null,
                child: const Text('Use Server Goals'),
              ),
            ],
            if (!preference.ready)
              TextButton(
                onPressed:
                    !preference.busy && !preference.refreshing && !_saving
                    ? preference.retryLoading
                    : null,
                child: Text(preference.hasConflict ? 'Refresh Goals' : 'Retry'),
              ),
          ],
          const SizedBox(height: 25),
          DigiGymPrimaryButton(
            key: const ValueKey('save-nutrition-goals'),
            label: 'Save Goals',
            loading: _saving,
            onPressed: enabled ? _save : null,
            icon: Icons.check_rounded,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const ValueKey('restore-nutrition-goals'),
            onPressed: enabled ? () => _save(restore: true) : null,
            child: const Text(
              'Restore Suggested Goals',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
    return widget.embedded
        ? form
        : DigiGymFormPage(title: 'Nutrition Goals', child: form);
  }
}
