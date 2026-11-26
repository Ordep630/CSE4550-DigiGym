/// Content for the Exercise Tutorials tab on the Workout page.
///
/// This file is deliberately standalone: nothing in the workout plans,
/// schedule or sessions reads from it, and it reads from none of them. Editing
/// it only changes what the Exercise Tutorials tab shows.
///
/// To edit: change the text inside an entry below.
/// To add an exercise: copy one `ExerciseTutorial(...)` block and paste it in.
/// To reorder or remove: move or delete the block. The tab shows this list, in
/// this order.
class ExerciseTutorial {
  final String name;

  /// Shown when the exercise is expanded.
  final String description;

  const ExerciseTutorial({required this.name, required this.description});
}

const exerciseTutorials = <ExerciseTutorial>[
  ExerciseTutorial(
    name: 'Walking',
    description:
        'Walk at a comfortable but consistent pace. Keep your posture upright.',
  ),
  ExerciseTutorial(
    name: 'Bodyweight Squats',
    description:
        'Stand with your feet shoulder-width apart. Lower your hips slowly and return to standing.',
  ),
  ExerciseTutorial(
    name: 'Wall Push Ups',
    description:
        'Place your hands against a wall and slowly bend your elbows. Push yourself back.',
  ),
  ExerciseTutorial(
    name: 'Step Ups',
    description:
        'Step onto a stable platform and return to the starting position.',
  ),
  ExerciseTutorial(
    name: 'Plank',
    description:
        'Keep your body straight while supporting yourself on your forearms.',
  ),
  ExerciseTutorial(
    name: 'Knee Push Ups',
    description:
        'Keep your knees on the floor and lower your chest toward the ground.',
  ),
  ExerciseTutorial(
    name: 'Glute Bridges',
    description:
        'Lie on your back and drive your hips upward while squeezing your glutes.',
  ),
  ExerciseTutorial(
    name: 'Bird Dog',
    description:
        'From your hands and knees, extend the opposite arm and leg while keeping your core stable.',
  ),
  ExerciseTutorial(
    name: 'Jumping Jacks',
    description:
        'Perform jumping jacks at a steady pace. Keep your movements controlled.',
  ),
  ExerciseTutorial(
    name: 'Mountain Climbers',
    description:
        'Start in a plank position and alternate driving your knees toward your chest.',
  ),
  ExerciseTutorial(
    name: 'Reverse Lunges',
    description:
        'Step backward and lower your body until your front leg is comfortably bent.',
  ),
  ExerciseTutorial(
    name: 'Burpees',
    description:
        'Perform a squat, move into a plank, return to a squat and stand or jump.',
  ),
  ExerciseTutorial(
    name: 'Push Ups',
    description:
        'Keep your body straight and lower your chest under control.',
  ),
  ExerciseTutorial(
    name: 'Walking Lunges',
    description:
        'Take controlled steps forward while lowering your back knee.',
  ),
  ExerciseTutorial(
    name: 'Pike Push Ups',
    description:
        'Position your body in an inverted V and perform a controlled push-up.',
  ),
  ExerciseTutorial(
    name: 'Single Leg Glute Bridge',
    description:
        'Lift your hips using one leg while keeping your core stable.',
  ),
  ExerciseTutorial(
    name: 'Decline Push Ups',
    description:
        'Place your feet on a stable elevated surface and perform controlled push-ups.',
  ),
  ExerciseTutorial(
    name: 'Bulgarian Split Squats',
    description:
        'Place your rear foot on a stable surface and lower your body under control.',
  ),
  ExerciseTutorial(
    name: 'Diamond Push Ups',
    description:
        'Place your hands close together and perform controlled push-ups.',
  ),
  ExerciseTutorial(
    name: 'Jump Squats',
    description:
        'Perform a squat and explosively jump upward. Land softly and repeat.',
  ),
  ExerciseTutorial(
    name: 'High Knees',
    description:
        'Drive your knees upward while maintaining a fast but controlled pace.',
  ),
  ExerciseTutorial(
    name: 'Plank Shoulder Taps',
    description:
        'From a plank position, alternate tapping each shoulder while minimizing hip movement.',
  ),
];
