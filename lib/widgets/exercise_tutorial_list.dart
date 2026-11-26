import 'package:flutter/material.dart';

import '../models/exercise_tutorials.dart';
import 'workout_glass_card.dart';

/// One expandable box per entry in [exerciseTutorials]. Purely for reading:
/// it shows no sets or rest times and is not tied to any workout plan.
class ExerciseTutorialList extends StatelessWidget {
  /// Defaults to the shared list; tests can pass their own.
  final List<ExerciseTutorial> tutorials;

  const ExerciseTutorialList({super.key, this.tutorials = exerciseTutorials});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      key: const PageStorageKey('exercise-tutorial-list'),
      children: [
        for (var i = 0; i < tutorials.length; i++)
          WorkoutGlassCard(
            key: ValueKey('exercise-tutorial-$i'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: ExpansionTile(
                key: PageStorageKey('exercise-tutorial-tile-$i'),
                title: Text(
                  tutorials[i].name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'How to perform',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(tutorials[i].description),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
