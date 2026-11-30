import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/workout_exercise_picker_info.dart';
import '../models/custom_workout_plan.dart';
import '../models/exercise.dart';
import '../theme/digigym_dashboard_theme.dart';
import 'digigym_dialog.dart';
import 'workout_glass_card.dart';

/// A chooser and the existing prescription form on one dialog route. Selecting
/// or browsing an exercise changes only this draft until the user presses Done.
class DuoCustomWorkoutExerciseDialog extends StatefulWidget {
  final Map<String, Exercise> choices;
  final Exercise initialExercise;
  final String initialCatalogId;
  final String? existingId;
  final TextEditingController sets;
  final TextEditingController amount;
  final GlobalKey<FormState> form;
  final String? Function(String?, int) positive;
  const DuoCustomWorkoutExerciseDialog({
    super.key,
    required this.choices,
    required this.initialExercise,
    required this.initialCatalogId,
    this.existingId,
    required this.sets,
    required this.amount,
    required this.form,
    required this.positive,
  });

  @override
  State<DuoCustomWorkoutExerciseDialog> createState() =>
      _DuoCustomWorkoutExerciseDialogState();
}

class _DuoCustomWorkoutExerciseDialogState
    extends State<DuoCustomWorkoutExerciseDialog> {
  late Exercise _exercise = widget.initialExercise;
  late String _catalogId = widget.initialCatalogId;
  final _query = TextEditingController();
  final _expanded = <String>{};
  final _amountDrafts = <bool, String>{};
  bool _choosing = false;

  void _choose() {
    FocusScope.of(context).unfocus();
    setState(() => _choosing = true);
  }

  void _back() {
    FocusScope.of(context).unfocus();
    setState(() => _choosing = false);
  }

  void _select(String id) {
    FocusScope.of(context).unfocus();
    setState(() {
      final wasTimed = _exercise.secondsPerSet != null;
      _amountDrafts[wasTimed] = widget.amount.text;
      // Reselecting the current identity must keep its saved instructions and
      // prescription, rather than replacing a user snapshot with a default.
      final next = id == _catalogId ? _exercise : widget.choices[id]!;
      final timed = next.secondsPerSet != null;
      if (timed != wasTimed) {
        widget.amount.text =
            _amountDrafts[timed] ?? '${next.secondsPerSet ?? next.repetitions}';
      }
      _exercise = next;
      _catalogId = id;
      _choosing = false;
    });
  }

  void _done() {
    if (!widget.form.currentState!.validate()) return;
    final suffix = _exercise.secondsPerSet != null
        ? ' seconds'
        : _exercise.eachSide
        ? ' each side'
        : '';
    Navigator.pop(
      context,
      CustomWorkoutExercise(
        id: widget.existingId ?? const Uuid().v4(),
        catalogId: _catalogId,
        exercise: Exercise(
          name: _exercise.name,
          description: _exercise.description,
          sets:
              '${int.parse(widget.sets.text)} x ${int.parse(widget.amount.text)}$suffix',
          restSeconds: _exercise.restSeconds,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Widget _fields(BuildContext context) => Form(
    key: widget.form,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: 'Choose Exercise',
          child: InkWell(
            key: const ValueKey('custom-exercise-choice'),
            onTap: _choose,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Exercise',
                suffixIcon: Icon(
                  Icons.search,
                  size: 20,
                  color: DigiGymActionColors.of(context),
                ),
              ),
              child: Text(_exercise.name),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('custom-exercise-sets'),
          controller: widget.sets,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Sets'),
          validator: (v) => widget.positive(v, 20),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('custom-exercise-amount'),
          controller: widget.amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: _exercise.secondsPerSet != null
                ? 'Seconds per set'
                : _exercise.eachSide
                ? 'Repetitions per side'
                : 'Repetitions',
          ),
          validator: (v) =>
              widget.positive(v, _exercise.secondsPerSet != null ? 3600 : 500),
        ),
      ],
    ),
  );

  Widget _chooser(BuildContext context) {
    final theme = Theme.of(context);
    final green = DigiGymActionColors.of(context);
    final words = _query.text.trim().toLowerCase().split(RegExp(r'\s+'));
    final matches = widget.choices.entries.where((entry) {
      final info = workoutExercisePickerInfo(entry.value.name);
      final text =
          '${entry.value.name} ${info?.category ?? ''} ${info?.equipment ?? ''}'
              .toLowerCase();
      return words.every(text.contains);
    }).toList();
    final allExpanded =
        matches.isNotEmpty && matches.every((e) => _expanded.contains(e.key));
    return Column(
      key: const ValueKey('custom-exercise-chooser'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('custom-exercise-search'),
          controller: _query,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            labelText: 'Search exercises',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (_) => setState(() {}),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const ValueKey('custom-exercise-expand-all'),
            onPressed: matches.isEmpty
                ? null
                : () => setState(() {
                    _expanded.clear();
                    if (!allExpanded) {
                      _expanded.addAll(matches.map((e) => e.key));
                    }
                  }),
            icon: Icon(
              allExpanded ? Icons.unfold_less : Icons.unfold_more,
              size: 18,
            ),
            label: Text(allExpanded ? 'Collapse All' : 'Expand All'),
            style: TextButton.styleFrom(
              foregroundColor: green,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
        if (matches.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No exercises match your search.'),
          ),
        for (final entry in matches)
          Builder(
            builder: (context) {
              final expanded = _expanded.contains(entry.key);
              final exercise = entry.key == _catalogId
                  ? _exercise
                  : entry.value;
              final info = workoutExercisePickerInfo(exercise.name);
              void toggle() => setState(
                () => expanded
                    ? _expanded.remove(entry.key)
                    : _expanded.add(entry.key),
              );
              return WorkoutGlassCard(
                key: ValueKey('custom-exercise-option-${entry.key}'),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: toggle,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                exercise.name,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontFamily: DigiGymDashboardTheme.textFont,
                                  fontWeight: FontWeight.w600,
                                  color: expanded
                                      ? green
                                      : DigiGymDashboardTheme.primaryTextOf(
                                          context,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (entry.key == _catalogId)
                          Icon(Icons.check_circle, color: green, size: 20),
                        IconButton(
                          key: ValueKey(
                            'custom-exercise-option-expand-${entry.key}',
                          ),
                          tooltip:
                              '${expanded ? 'Collapse' : 'Expand'} ${exercise.name}',
                          onPressed: toggle,
                          icon: Icon(
                            expanded ? Icons.expand_less : Icons.expand_more,
                            color: expanded
                                ? green
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    if (info != null)
                      Text(
                        '${info.category} · ${info.equipment}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    if (expanded)
                      Padding(
                        key: ValueKey(
                          'custom-exercise-option-instructions-${entry.key}',
                        ),
                        padding: const EdgeInsets.only(top: 12, bottom: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'How to perform',
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(exercise.description),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                key: ValueKey(
                                  'custom-exercise-select-${entry.key}',
                                ),
                                onPressed: () => _select(entry.key),
                                icon: const Icon(Icons.check, size: 18),
                                label: const Text('Select Exercise'),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_choosing,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _choosing) _back();
    },
    child: DigiGymDialog(
      title: _choosing
          ? 'Choose Exercise'
          : widget.existingId == null
          ? 'Add exercise'
          : 'Edit exercise',
      content: _choosing ? _chooser(context) : _fields(context),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (_choosing)
          TextButton.icon(
            key: const ValueKey('custom-exercise-back'),
            onPressed: _back,
            icon: const Icon(Icons.arrow_back),
            label: Text(
              widget.existingId == null
                  ? 'Back to Add Exercise'
                  : 'Back to Edit Exercise',
            ),
          )
        else
          FilledButton(
            key: const ValueKey('confirm-custom-exercise'),
            onPressed: _done,
            child: const Text('Done'),
          ),
      ],
    ),
  );
}
