import 'package:digigym/widgets/dashboard_glass_card.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';

import '../widgets/dashboard_card_action.dart';
import '../widgets/digigym_dialog.dart';
import '../widgets/digigym_page_shell.dart';

import '../services/digigym_api.dart';
import '../client.dart';

class CalorieTrackerScreen extends StatefulWidget {
  final DigiGymApi api;

  const CalorieTrackerScreen({super.key, this.api = digiGymApi});

  @override
  State<CalorieTrackerScreen> createState() => _CalorieTrackerScreenState();
}

class _CalorieTrackerScreenState extends State<CalorieTrackerScreen> {
  List<FoodEntry> _entries = [];
  bool _loading = true;
  Object? _error;
  DateTime _selectedDay = DateTime.now();

  int get dailyCalories =>
      _entries.fold(0, (total, entry) => total + entry.calories);

  double? get dailyProtein {
    final values = _entries
        .map((entry) => entry.proteinGrams)
        .whereType<double>()
        .toList();

    if (values.isEmpty) return null;
    return values.fold<double>(0.0, (total, value) => total + value);
  }

  double? get dailyCarbohydrates {
    final values = _entries
        .map((entry) => entry.carbohydrateGrams)
        .whereType<double>()
        .toList();

    if (values.isEmpty) return null;
    return values.fold<double>(0.0, (total, value) => total + value);
  }

  double? get dailyFat {
    final values = _entries
        .map((entry) => entry.fatGrams)
        .whereType<double>()
        .toList();

    if (values.isEmpty) return null;
    return values.fold<double>(0.0, (total, value) => total + value);
  }

  Future<void> _changeDay(int offset) async {
    setState(() {
      _selectedDay = DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day + offset,
      );
      _loading = true;
    });

    await _loadEntries();
  }

  bool get _isToday {
    final now = DateTime.now();

    return _selectedDay.year == now.year &&
        _selectedDay.month == now.month &&
        _selectedDay.day == now.day;
  }

  String get _selectedDayLabel {
    if (_isToday) return 'Today';

    return '${_selectedDay.month}/${_selectedDay.day}/${_selectedDay.year}';
  }

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    try {
      final entries = await client.foodEntry.findFoodEntries(_selectedDay);

      if (!mounted) return;

      setState(() {
        _entries = entries;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<List<NutritionResult>?> _searchNutrition(String query) async {
    try {
      return await widget.api.searchNutrition(query);
    } catch (error) {
      if (!mounted) return null;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to retrieve nutrition information.'),
        ),
      );

      return null;
    }
  }

  Future<void> _showNutritionSearch() async {
    final controller = TextEditingController();

    final query = await showDialog<String>(
      context: context,
      builder: (context) => DigiGymDialog(
        title: 'Search Nutrition',
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            labelText: 'Food name',
            hintText: 'Example: banana',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final query = controller.text.trim();
              if (query.isNotEmpty) {
                Navigator.pop(context, query);
              }
            },
            child: const Text('Search'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (query == null || query.isEmpty) return;

    final results = await _searchNutrition(query);

    if (!mounted || results == null) return;
    if (results.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No nutrition information found for that food.'),
        ),
      );
      return;
    }

    final selected = await showDialog<NutritionResult>(
      context: context,
      builder: (context) => DigiGymDialog(
        title: 'Nutrition Results',
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: results.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (context, index) {
              final result = results[index];

              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(result.name),
                subtitle: Text(
                  [
                    if (result.calories != null)
                      '${result.calories!.round()} Cal',
                    if (result.proteinGrams != null)
                      '${result.proteinGrams}g protein',
                    if (result.carbohydrateGrams != null)
                      '${result.carbohydrateGrams}g carbs',
                    if (result.fatGrams != null) '${result.fatGrams}g fat',
                  ].join(' • '),
                ),
                onTap: () => Navigator.pop(context, result),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (!mounted || selected == null) return;

    await _addNutritionFood(selected);
  }

  Future<void> _addNutritionFood(NutritionResult result) async {
    final calories = result.calories;

    if (calories == null) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Calories are unavailable for this food.'),
        ),
      );
      return;
    }

    await client.foodEntry.addFoodEntry(
      result.name,
      calories.round(),
      DateTime.now(),
      foodId: result.foodId,
      proteinGrams: result.proteinGrams,
      carbohydrateGrams: result.carbohydrateGrams,
      fatGrams: result.fatGrams,
    );

    await _loadEntries();
  }

  Future<(String, int)?> _showFoodDialog({FoodEntry? entry}) async {
    final name = TextEditingController(text: entry?.name ?? '');
    final calories = TextEditingController(
      text: entry?.calories.toString() ?? '',
    );

    return showDialog<(String, int)>(
      context: context,
      builder: (context) => DigiGymDialog(
        title: entry == null ? 'Add Food' : 'Edit Food',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Food name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: calories,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Calories'),
            ),
          ],
        ),
        actions: [
          if (entry != null)
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _deleteFoodEntry(entry);
              },

              child: const Text('Delete'),
            ),

          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),

          FilledButton(
            onPressed: () {
              final calorieValue = int.tryParse(calories.text);

              if (name.text.trim().isEmpty ||
                  calorieValue == null ||
                  calorieValue < 0) {
                return;
              }

              Navigator.pop(context, (name.text.trim(), calorieValue));
            },
            child: Text(entry == null ? 'Add Food' : 'Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _addFood() async {
    final food = await _showFoodDialog();

    if (food == null) return;

    await client.foodEntry.addFoodEntry(food.$1, food.$2, DateTime.now());

    await _loadEntries();
  }

  Future<void> _editFood(FoodEntry entry) async {
    final food = await _showFoodDialog(entry: entry);

    if (food == null) return;

    await client.foodEntry.updateFoodEntry(
      entry.id!,
      food.$1,
      food.$2,
      entry.consumedAt,
    );

    await _loadEntries();
  }

  Future<void> _deleteFoodEntry(FoodEntry entry) async {
    await client.foodEntry.deleteFoodEntry(entry.id!);
    await _loadEntries();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DigiGymPageShell(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: theme.colorScheme.primary),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text('Calorie Tracker'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DashboardGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous day',
                        onPressed: () => _changeDay(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          _selectedDayLabel,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next day',
                        onPressed: _isToday ? null : () => _changeDay(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$dailyCalories Cal',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (dailyProtein != null ||
                      dailyCarbohydrates != null ||
                      dailyFat != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      [
                        if (dailyProtein != null)
                          '${dailyProtein!.toStringAsFixed(1)}g protein',
                        if (dailyCarbohydrates != null)
                          '${dailyCarbohydrates!.toStringAsFixed(1)}g carbs',
                        if (dailyFat != null)
                          '${dailyFat!.toStringAsFixed(1)}g fat',
                      ].join(' • '),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text(
              _isToday ? "Today's Food" : 'Food History',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Tap a food item to edit',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),

            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_error != null)
              const Text('Unable to load food entries.')
            else if (_entries.isEmpty)
              const Text('No food entries yet.')
            else
              for (final entry in _entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(entry.name),
                  trailing: Text('${entry.calories} Cal'),
                  onTap: () => _editFood(entry),
                ),

            const SizedBox(height: 20),
            DashboardCardAction(
              label: 'Search Nutrition',
              onTap: () => _showNutritionSearch(),
              child: DashboardGlassCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    const Text('Search Nutrition'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            DashboardCardAction(
              label: 'Add Food',
              onTap: () => _addFood(),
              child: DashboardGlassCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text('Add Food'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
