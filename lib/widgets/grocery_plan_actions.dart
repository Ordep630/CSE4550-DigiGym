import 'dart:async';

import 'package:digigym_backend_client/digigym_backend_client.dart'
    show MealPlan;

import 'package:flutter/material.dart';

import '../models/meal.dart';
import '../models/user_profile.dart';
import '../services/grocery_list_controller.dart';
import '../services/meal_plan_grocery_adapter.dart';
import '../services/meal_recommendation_service.dart';
import '../services/nutrition_controller.dart';
import 'grocery_dialog.dart';

Future<void> addMealPlanGroceries(
  BuildContext context,
  GroceryListController groceries,
  NutritionController nutrition,
  MealPlan plan,
  int day,
) async {
  if (!groceries.ready || groceries.accountKey != nutrition.accountId) return;
  final scope = await showDialog<String>(
    context: context,
    builder: (context) => GroceryDialog(
      title: 'Add Ingredients to Groceries',
      content: Text(plan.name),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          key: const ValueKey('ingredients-selected-day'),
          onPressed: () => Navigator.pop(context, 'day'),
          child: Text(
            [
              'Monday',
              'Tuesday',
              'Wednesday',
              'Thursday',
              'Friday',
              'Saturday',
              'Sunday',
            ][day - 1],
          ),
        ),
        FilledButton(
          key: const ValueKey('ingredients-full-week'),
          onPressed: () => Navigator.pop(context, 'week'),
          child: const Text('Full week'),
        ),
      ],
    ),
  );
  if (scope == null || !context.mounted) return;
  try {
    await nutrition.loadItems(plan.id!);
    if (!context.mounted || !nutrition.current) return;
    final rows = nutrition
        .itemsFor(plan.id!)
        .where((i) => scope == 'week' || i.dayOfWeek == day)
        .toList();
    final snapshot = GroceryPlanSnapshot.custom(
      plan.id!,
      '${plan.name} · ${scope == 'week' ? 'Full week' : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day - 1]}',
      rows,
      customRecipes: nutrition.mealRecipes.recipes,
    );
    final update = groceries.preview(
      snapshot,
      individual: true,
      protectExistingPurchases: true,
    );
    if (!update.changesList) {
      if (update.protectedPurchases.isNotEmpty) {
        await showProtectedIngredientPurchases(context, update);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            snapshot.skippedMeals > 0
                ? '${snapshot.skippedMeals} meals have no supported ingredients. No shopping changes.'
                : 'These ingredients are already on your list.',
          ),
        ),
      );
      return;
    }
    if (await confirmGroceryUpdate(context, update) && context.mounted) {
      groceries.apply(update, individual: true);
      await groceries.flush();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(groceries.error ?? 'Ingredients added to Groceries.'),
          ),
        );
      }
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not load ingredients. Your list is unchanged.'),
        ),
      );
    }
  }
}

Future<void> showProtectedIngredientPurchases(
  BuildContext context,
  GroceryUpdate update,
) => showDialog<void>(
  context: context,
  builder: (context) => GroceryDialog(
    title: 'Existing purchases kept',
    content: Text(update.protectedPurchases.join('\n\n')),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Done'),
      ),
    ],
  ),
);

Future<bool> confirmGroceryUpdate(
  BuildContext context,
  GroceryUpdate update, {
  bool refined = false,
  bool generating = false,
}) async =>
    update.changesList &&
    (await showDialog<bool>(
          context: context,
          builder: (context) => GroceryDialog(
            translucentSurface:
                Theme.of(context).brightness == Brightness.light,
            title: refined
                ? (generating ? 'Generate ingredients?' : 'Update ingredients?')
                : 'Update shopping list?',
            content: Text(
              refined
                  ? _ingredientConfirmation(update, generating)
                  : 'From: ${update.sourceName}\n\n${update.added} new · ${update.changed} updated · ${update.removed} removed'
                        '\n\n${update.removed > 0 ? 'This removes ${update.removed} suggestions no longer needed. ' : ''}'
                        'Manual items are kept. Matching ingredients keep their checked state and edited amounts. Previously removed suggestions stay removed.'
                        '${update.protectedPurchases.isEmpty ? '' : '\n\n${update.protectedPurchases.join('\n')}'}'
                        '${update.skipped > 0 ? '\n\n${update.skipped} planned meals have no supported recipe ingredients and will be skipped.' : ''}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey('grocery-confirm-update'),
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  refined
                      ? (generating
                            ? 'Generate Ingredients'
                            : 'Update Ingredients')
                      : 'Update List',
                ),
              ),
            ],
          ),
        ) ??
        false);

Future<void> addRecipeGroceries(
  BuildContext context,
  GroceryListController controller,
  Meal meal,
) async {
  if (!controller.ready) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Open Groceries to load your saved list first.'),
      ),
    );
    return;
  }
  final update = controller.preview(
    GroceryPlanSnapshot.recipes('recipe:${meal.id}', meal.name, [meal]),
    individual: true,
    protectExistingPurchases: true,
  );
  if (!update.changesList) {
    if (update.protectedPurchases.isNotEmpty) {
      await showProtectedIngredientPurchases(context, update);
      return;
    }
    controller.apply(update, individual: true);
    await controller.flush();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('These ingredients are already on your list.'),
        ),
      );
    }
    return;
  }
  if (await confirmGroceryUpdate(context, update) && context.mounted) {
    controller.apply(update, individual: true);
    await controller.flush();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(controller.error ?? 'Ingredients added to Groceries.'),
        ),
      );
    }
  }
}

class GroceryPlanActions extends StatefulWidget {
  final GroceryListController controller;
  final NutritionController? nutrition;
  final UserProfile? user;
  final bool refined;
  const GroceryPlanActions({
    super.key,
    required this.controller,
    this.nutrition,
    this.user,
    this.refined = false,
  });
  @override
  State<GroceryPlanActions> createState() => _GroceryPlanActionsState();
}

class _GroceryPlanActionsState extends State<GroceryPlanActions> {
  NutritionController? get _data =>
      widget.nutrition?.accountId == widget.controller.accountKey
      ? widget.nutrition
      : null;
  bool _busy = false;
  String? _notice;
  Future<void> _generate() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final nutrition = _data;
      GroceryPlanSnapshot snapshot;
      final id = nutrition?.activeMealPlanId;
      if (id != null && nutrition != null) {
        final plan = nutrition.availablePlans.singleWhere((p) => p.id == id);
        await nutrition.loadItems(id);
        if (!mounted ||
            !nutrition.current ||
            nutrition.activeMealPlanId != id) {
          return;
        }
        snapshot = GroceryPlanSnapshot.custom(
          id,
          plan.name,
          nutrition.itemsFor(id),
          customRecipes: nutrition.mealRecipes.recipes,
        );
      } else {
        final user = widget.user;
        snapshot = GroceryPlanSnapshot.recommended(
          user == null ? [] : const MealRecommendationService().recommend(user),
        );
      }
      if (!mounted) return;
      final update = widget.controller.preview(snapshot);
      if (!await confirmGroceryUpdate(context, update) || !mounted) return;
      widget.controller.apply(update);
      await widget.controller.flush();
      if (mounted) {
        setState(
          () => _notice = snapshot.skippedMeals > 0
              ? '${snapshot.skippedMeals} meals skipped: ingredient details unavailable. Add those groceries manually.'
              : snapshot.ingredients.isEmpty
              ? 'This plan has no ingredients to add. Catalog and custom items are available.'
              : 'Shopping list updated.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice = 'Could not read this plan. Your shopping list is unchanged. Please retry when connected.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.refined) {
      return _IngredientSourceActions(
        controller: widget.controller,
        nutrition: _data,
        user: widget.user,
      );
    }
    final data = _data;
    return AnimatedBuilder(
      animation: data ?? widget.controller,
      builder: (context, _) {
        final pending =
            data != null &&
            (data.libraryLoading || !data.mealPlanPreference.ready);
        final plan = data?.availablePlans
            .where((p) => p.id == data.activeMealPlanId)
            .firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.controller.visibleSourceName != null) ...[
              Text(
                'From: ${widget.controller.visibleSourceName}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
            ],
            Text(
              plan != null
                  ? 'Active meal plan: ${plan.name}'
                  : pending
                  ? 'Loading active meal plan…'
                  : 'No active meal plan. Shop freely or use recommended meal options.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (data?.libraryError != null ||
                data?.mealPlanPreference.error != null)
              const Text(
                'Active meal plan unavailable. Your saved list is unchanged.',
              ),
            TextButton.icon(
              key: const ValueKey('grocery-generate'),
              onPressed:
                  _busy ||
                      pending ||
                      !widget.controller.ready ||
                      data?.libraryError != null ||
                      data?.mealPlanPreference.error != null
                  ? null
                  : _generate,
              icon: Icon(
                widget.controller.hasGenerated
                    ? Icons.refresh
                    : Icons.playlist_add,
              ),
              label: Text(
                _busy
                    ? 'Reading ingredients…'
                    : widget.controller.hasGenerated
                    ? 'Update List'
                    : plan == null
                    ? 'Use Recommended Meal Options'
                    : 'Generate Shopping List',
              ),
            ),
            if (_notice != null)
              Text(
                _notice!,
                key: const ValueKey('grocery-source-notice'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        );
      },
    );
  }
}

String _ingredientConfirmation(GroceryUpdate update, bool generating) {
  final counts = [
    if (update.added > 0)
      '${update.added} ingredient${update.added == 1 ? '' : 's'} added',
    if (update.changed > 0)
      '${update.changed} quantit${update.changed == 1 ? 'y' : 'ies'} changed',
    if (update.removed > 0)
      '${update.removed} suggested ingredient${update.removed == 1 ? '' : 's'} removed',
  ];
  return '${generating ? 'Add meal ingredients to your shopping list?' : 'Your meal selections have changed. Update the suggested ingredients in your shopping list?'}'
      '\n\n${counts.join(' · ')}'
      '${update.removed > 0 ? '\n\nSuggestions no longer needed will be removed, including any checked or edited entries among them.' : ''}'
      '\n\nManual items are kept. Matching ingredients keep their checks and edited amounts. Previously removed suggestions stay removed.'
      '${update.skipped > 0 ? '\n\n${update.skipped} planned meals have no supported recipe ingredients and will be skipped.' : ''}';
}

/// Duo presentation: compare actual meal requirements before offering an action.
/// Nutrition reads remain separate from the user's saved shopping checklist.
class _IngredientSourceActions extends StatefulWidget {
  const _IngredientSourceActions({
    required this.controller,
    this.nutrition,
    this.user,
  });
  final GroceryListController controller;
  final NutritionController? nutrition;
  final UserProfile? user;
  @override
  State<_IngredientSourceActions> createState() =>
      _IngredientSourceActionsState();
}

class _IngredientSourceActionsState extends State<_IngredientSourceActions> {
  GroceryPlanSnapshot? _snapshot;
  int? _loadedPlan;
  int _epoch = 0;
  bool _loading = false, _scheduled = false, _busy = false;
  String? _failure, _notice;

  @override
  void initState() {
    super.initState();
    widget.nutrition?.addListener(_queueRefresh);
    widget.controller.addListener(_queueRefresh);
    _queueRefresh();
  }

  @override
  void didUpdateWidget(_IngredientSourceActions old) {
    super.didUpdateWidget(old);
    if (old.nutrition != widget.nutrition ||
        old.controller != widget.controller) {
      old.nutrition?.removeListener(_queueRefresh);
      old.controller.removeListener(_queueRefresh);
      widget.nutrition?.addListener(_queueRefresh);
      widget.controller.addListener(_queueRefresh);
      _loadedPlan = null;
      _epoch++;
      _loading = false;
    }
    _queueRefresh();
  }

  @override
  void dispose() {
    _epoch++;
    widget.nutrition?.removeListener(_queueRefresh);
    widget.controller.removeListener(_queueRefresh);
    super.dispose();
  }

  void _queueRefresh() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) unawaited(_refresh());
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _refresh() async {
    final data = widget.nutrition;
    final id = data?.activeMealPlanId;
    if (!widget.controller.ready ||
        data != null &&
            (!data.current ||
                data.libraryLoading ||
                !data.mealPlanPreference.ready ||
                data.libraryError != null ||
                data.mealPlanPreference.error != null)) {
      setState(() => _snapshot = null);
      return;
    }
    if (id != null && data != null && _loadedPlan != id) {
      final epoch = ++_epoch;
      _loadedPlan = id;
      setState(() {
        _loading = true;
        _snapshot = null;
        _failure = null;
      });
      try {
        await data.loadItems(id);
      } catch (_) {
        if (mounted && epoch == _epoch) {
          setState(() {
            _failure = 'Could not read meal ingredients.';
            _loading = false;
          });
        }
        return;
      }
      if (!mounted || epoch != _epoch) return;
      _loading = false;
      if (!data.current || data.activeMealPlanId != id) {
        _queueRefresh();
        return;
      }
    } else if (id != null && (_loading || _failure != null)) {
      return;
    }
    GroceryPlanSnapshot snapshot;
    if (id == null) {
      _epoch++;
      _loadedPlan = null;
      _loading = false;
      snapshot = GroceryPlanSnapshot.recommended(
        widget.user == null
            ? []
            : const MealRecommendationService().recommend(widget.user!),
      );
    } else {
      final plan = data!.availablePlans.where((p) => p.id == id).firstOrNull;
      if (plan == null) return;
      snapshot = GroceryPlanSnapshot.custom(
        id,
        plan.name,
        data.itemsFor(id),
        customRecipes: data.mealRecipes.recipes,
      );
    }
    final c = widget.controller;
    if (!c.sourceMatches(snapshot) &&
        !c.preview(snapshot).changesList &&
        (c.hasGenerated || snapshot.ingredients.isNotEmpty)) {
      c.acknowledgeUnchangedSource(snapshot);
    }
    if (mounted) {
      setState(() {
        _snapshot = snapshot;
        _failure = null;
      });
    }
  }

  Future<void> _generate() async {
    final snapshot = _snapshot;
    if (_busy || snapshot == null) return;
    final generating = !widget.controller.hasGenerated;
    final update = widget.controller.preview(snapshot);
    // Recheck at the moment of interaction; user edits may have masked a change.
    if (!update.changesList) {
      widget.controller.acknowledgeUnchangedSource(snapshot);
      return;
    }
    setState(() => _busy = true);
    try {
      final approved = await confirmGroceryUpdate(
        context,
        update,
        refined: true,
        generating: generating,
      );
      if (!mounted ||
          !approved ||
          _snapshot == null ||
          !GroceryListController.sameSource(_snapshot!, snapshot)) {
        return;
      }
      // Do not apply a stale preview over shopping changes made while it was open.
      final latest = widget.controller.preview(snapshot);
      if (latest.changesList) {
        widget.controller.apply(latest);
      } else {
        widget.controller.acknowledgeUnchangedSource(snapshot);
      }
      await widget.controller.flush();
      if (mounted) {
        setState(
          () => _notice = snapshot.skippedMeals > 0
              ? '${snapshot.skippedMeals} meals skipped: ingredient details unavailable.'
              : null,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final snapshot = _snapshot;
    final useful =
        snapshot != null &&
        !c.sourceMatches(snapshot) &&
        c.preview(snapshot).changesList &&
        (c.hasGenerated || snapshot.ingredients.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (useful)
          TextButton.icon(
            key: const ValueKey('grocery-generate'),
            style: TextButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
            onPressed: _busy ? null : _generate,
            icon: Icon(
              c.hasGenerated ? Icons.refresh : Icons.playlist_add,
              size: 18,
            ),
            label: Text(
              c.hasGenerated ? 'Update Ingredients' : 'Generate Ingredients',
            ),
          ),
        if (_failure != null)
          TextButton(
            onPressed: () {
              _loadedPlan = null;
              _failure = null;
              _queueRefresh();
            },
            child: const Text('Retry meal ingredients'),
          ),
        if (_notice != null)
          Text(
            _notice!,
            key: const ValueKey('grocery-source-notice'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}
