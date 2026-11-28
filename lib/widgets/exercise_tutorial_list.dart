import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/exercise_tutorials.dart';
import 'workout_glass_card.dart';

/// One expandable box per entry in [exerciseTutorials].
/// Not tied to any workout plan.
class ExerciseTutorialList extends StatelessWidget {
  final List<ExerciseTutorial> tutorials;

  const ExerciseTutorialList({super.key, this.tutorials = exerciseTutorials});

  Future<void> _openVideo(BuildContext context, String videoUrl) async {
    try {
      final opened = await launchUrl(
        Uri.parse(videoUrl),
        mode: LaunchMode.externalApplication,
      );

      if (opened) return;
    } catch (_) {
      // Handle errors when opening YouTube.
    }

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to open YouTube video.')),
    );
  }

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
                          const SizedBox(height: 16),

                          // Watch on YouTube button
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: () =>
                                  _openVideo(context, tutorials[i].videoUrl),
                              icon: const Icon(Icons.play_circle_fill),
                              label: const Text('Watch on YouTube'),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFF0000),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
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
