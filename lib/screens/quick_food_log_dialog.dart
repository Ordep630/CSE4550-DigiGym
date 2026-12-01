import '../config/platform_features.dart';

import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:digigym_nutrition/digigym_nutrition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../services/nutrition_controller.dart';
import '../services/usda_search_ranking.dart';
import '../theme/digigym_dashboard_theme.dart';
import '../theme/meals_theme.dart';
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

  // Nullable/lazy state also supports a dialog retained across hot reload.
  TextEditingController? _query;
  TextEditingController get _searchQuery => _query ??= TextEditingController();
  bool? _showSearch, _lookupBusy;
  int? _lookupEpoch;
  FoodSearchResult? _matches;
  NutritionController? _matchesFor;
  String? _lookupError;
  FoodPortion? _selectedPortion;
  bool get _inSearch => _showSearch == true;
  bool get _sameDiary =>
      widget.controller.current && widget.controller.date == _day;

  int _invalidateLookup() => _lookupEpoch = (_lookupEpoch ?? 0) + 1;

  void _openSearch() {
    if (_saving || _attempt != null || !_sameDiary) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _invalidateLookup();
      _searchQuery.text = _name.text.trim();
      _showSearch = true;
      _lookupBusy = false;
      _matches = null;
      _matchesFor = null;
      _lookupError = null;
    });
    if (_searchQuery.text.length >= 2) _searchFoods();
  }

  void _backToForm() {
    FocusScope.of(context).unfocus();
    setState(() {
      _invalidateLookup();
      _showSearch = false;
      _lookupBusy = false;
    });
  }

  Future<void> _searchFoods() async {
    if (_lookupBusy == true || !_inSearch) return;
    final data = widget.controller;
    final query = _searchQuery.text.trim();
    final epoch = _invalidateLookup();
    setState(() {
      _matches = null;
      _matchesFor = null;
      _lookupError = !_sameDiary
          ? 'The account or diary date changed. Reopen Quick Log.'
          : query.length < 2 || query.length > 100
          ? 'Enter 2–100 characters to search USDA.'
          : null;
      _lookupBusy = _lookupError == null;
    });
    if (_lookupBusy != true) return;
    try {
      // The existing account-scoped adapter uses the integrated Serverpod
      // client, auth session and configured SERVER_URL, not a separate client.
      final result = await data.source.searchCatalog(query);
      if (!mounted || !_inSearch || epoch != _lookupEpoch) return;
      setState(() {
        if (!identical(data, widget.controller) || !_sameDiary) {
          _lookupError = 'The account or diary date changed. Reopen Quick Log.';
        } else if (result.status != 'ready') {
          _lookupError = result.status == 'unconfigured'
              ? 'USDA search is not configured. You can still enter food manually.'
              : 'USDA search is unavailable. Try again or enter food manually.';
        } else {
          _matches = result;
          _matchesFor = data;
        }
      });
    } catch (_) {
      if (mounted && _inSearch && epoch == _lookupEpoch) {
        setState(
          () => _lookupError =
              'Could not search USDA foods. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted && _inSearch && epoch == _lookupEpoch) {
        setState(() => _lookupBusy = false);
      }
    }
  }

  // Preserve the returned precision in editable fields; null stays blank.
  String _nutrientText(double? value) => value == null
      ? ''
      : value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  String _basis(FoodPortion portion) =>
      '${NutritionMath.format(portion.referenceQuantity)} '
      '${NutritionMath.unitLabel(portion.referenceUnit)}';

  void _selectFood(FoodSearchFood food) {
    if (!_sameDiary || !identical(_matchesFor, widget.controller)) {
      setState(
        () => _lookupError =
            'The account or diary date changed. Reopen Quick Log.',
      );
      return;
    }
    final portion = food.portion;
    try {
      NutritionMath.name(food.name);
      NutritionMath.amount(portion.referenceQuantity, positive: true);
      NutritionMath.group(portion.referenceUnit);
      for (final value in [
        portion.referenceCalories,
        portion.referenceProtein,
        portion.referenceCarbs,
        portion.referenceFat,
      ]) {
        if (value != null) NutritionMath.amount(value);
      }
    } on ArgumentError {
      setState(
        () => _lookupError = 'This food has an unsupported nutrition reference. Choose another food.',
      );
      return;
    }
    setState(() {
      // Log the explicit reference amount. No household serving, density or
      // mass-to-volume conversion is inferred from the USDA description.
      _selectedPortion = portion.copyWith(
        quantity: portion.referenceQuantity,
        unit: portion.referenceUnit,
      );
      _name.text = food.name;
      _calories.text = _nutrientText(portion.referenceCalories);
      _protein.text = _nutrientText(portion.referenceProtein);
      _carbs.text = _nutrientText(portion.referenceCarbs);
      _fat.text = _nutrientText(portion.referenceFat);
      _error = null;
    });
    _backToForm();
  }

  Widget _searchContent(BuildContext context) {
    final theme = Theme.of(context);
    final foods = rankUsdaSearchResults(
      _searchQuery.text,
      _matches?.foods ?? const [],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('quick-log-usda-query'),
          controller: _searchQuery,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Search USDA foods',
            suffixIcon: IconButton(
              key: const ValueKey('quick-log-usda-submit'),
              tooltip: 'Search USDA foods',
              color: MealsTheme.actionColor(context),
              onPressed: _lookupBusy == true ? null : _searchFoods,
              icon: const Icon(Icons.search, size: 20),
            ),
          ),
          onSubmitted: (_) => _searchFoods(),
          onChanged: (_) => setState(() {
            _invalidateLookup();
            _lookupBusy = false;
            _matches = null;
            _matchesFor = null;
            _lookupError = null;
          }),
        ),
        const SizedBox(height: 10),
        Text(
          'USDA FoodData Central · nutrition per 100 g',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (_lookupBusy == true)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Searching USDA foods',
              ),
            ),
          )
        else if (_lookupError != null) ...[
          const SizedBox(height: 10),
          Text(_lookupError!, style: TextStyle(color: theme.colorScheme.error)),
          TextButton(
            onPressed: _searchFoods,
            child: const Text('Retry search'),
          ),
        ] else if (_matches != null)
          if (foods.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('No matching foods with reported calories.'),
            )
          else
            for (var i = 0; i < foods.length; i++)
              ListTile(
                key: ValueKey('quick-log-usda-result-$i'),
                contentPadding: EdgeInsets.zero,
                title: Text(foods[i].name),
                subtitle: Text(
                  '${_nutrientText(foods[i].portion.referenceCalories)} Cal per '
                  '${_basis(foods[i].portion)}',
                ),
                onTap: () => _selectFood(foods[i]),
              ),
      ],
    );
  }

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
                backgroundColor:
                    MealsTheme.sageAccentOf(context) ??
                    DigiGymSurfaces.light.accent,
                foregroundColor: MealsTheme.sageAccentOf(context) == null
                    ? Colors.white
                    : Theme.of(context).colorScheme.onPrimary,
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
    _invalidateLookup();
    _query?.dispose();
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
        quantity: _selectedPortion?.referenceQuantity ?? 1,
        unit: _selectedPortion?.referenceUnit ?? 'serving',
        referenceQuantity: _selectedPortion?.referenceQuantity ?? 1,
        referenceUnit: _selectedPortion?.referenceUnit ?? 'serving',
        referenceCalories: double.parse(_calories.text.trim()),
        referenceProtein: _macro(_protein),
        referenceCarbs: _macro(_carbs),
        referenceFat: _macro(_fat),
        sourceType: _selectedPortion?.sourceType ?? 'custom',
        sourceId: _selectedPortion?.sourceId,
        description: _selectedPortion?.description,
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
  Widget build(BuildContext context) {
    final duo = DigiGymFeatures.currentWorkflows(context);
    final searching = duo && _inSearch;
    return PopScope(
      canPop: !_saving && !searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && searching && !_saving) _backToForm();
      },
      child: DigiGymDialog(
        title: searching ? 'USDA Food Search' : 'Quick Log',
        translucentSurface: true,
        content: searching
            ? _searchContent(context)
            : Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (duo && !kIsWeb) ...[
                      Text(
                        'Enter food manually or tap the search icon for USDA nutrition per 100 g.',
                        key: const ValueKey('quick-log-instruction'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      key: const ValueKey('quick-log-name'),
                      controller: _name,
                      enabled: !_saving && _attempt == null,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Food Name',
                        suffixIconConstraints: duo
                            ? const BoxConstraints(minWidth: 44, minHeight: 44)
                            : null,
                        suffixIcon: duo
                            ? IconButton(
                                key: const ValueKey('quick-log-usda-open'),
                                tooltip: 'Search USDA foods',
                                color: MealsTheme.actionColor(context),
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 44,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed:
                                    _saving || _attempt != null || !_sameDiary
                                    ? null
                                    : _openSearch,
                                icon: const Icon(Icons.search, size: 20),
                              )
                            : null,
                      ),
                      validator: (value) {
                        try {
                          NutritionMath.name(value ?? '');
                          return null;
                        } on ArgumentError catch (error) {
                          return '${error.message}';
                        }
                      },
                    ),
                    if (duo && _selectedPortion != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Nutrition for ${_basis(_selectedPortion!)} · editable',
                        key: const ValueKey('quick-log-usda-basis'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _number(
                      'Calories',
                      'quick-log-calories',
                      _calories,
                      required: true,
                    ),
                    const SizedBox(height: 10),
                    _number(
                      'Protein (g, optional)',
                      'quick-log-protein',
                      _protein,
                    ),
                    const SizedBox(height: 10),
                    _number('Carbs (g, optional)', 'quick-log-carbs', _carbs),
                    const SizedBox(height: 10),
                    _number('Fat (g, optional)', 'quick-log-fat', _fat),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
        actions: [
          if (searching)
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                key: const ValueKey('quick-log-usda-back'),
                onPressed: _backToForm,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Quick Log'),
              ),
            )
          else
            _actions(context),
        ],
      ),
    );
  }
}
