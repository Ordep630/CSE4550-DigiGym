/// Content for the Exercise Tutorials tab on the Workout page.
///
/// This file is deliberately standalone: nothing in the workout plans,
/// schedule or sessions reads from it, and it reads from none of them. Editing
/// it only changes what the Exercise Tutorials tab shows.
///
/// To edit: change the text or video URL inside an entry below.
/// To add an exercise: copy one `ExerciseTutorial(...)` block and paste it in.
/// To reorder or remove: move or delete the block. The tab shows this list, in
/// this order.
class ExerciseTutorial {
  final String name;

  /// Shown when the exercise is expanded.
  final String description;

  /// YouTube tutorial URL for this exercise. Some videos start at a relevant timestamp.
  /// External video availability can change over time.
  final String videoUrl;

  const ExerciseTutorial({
    required this.name,
    required this.description,
    required this.videoUrl,
  });
}

const exerciseTutorials = <ExerciseTutorial>[
  ExerciseTutorial(
    name: 'Walking',
    description:
        'Walk at a comfortable but consistent pace. Keep your posture upright.',
    videoUrl: 'https://www.youtube.com/shorts/UD3DJtuZDUM',
  ),
  ExerciseTutorial(
    name: 'Bodyweight Squats',
    description: 'Stand with your feet shoulder-width apart. Lower your hips slowly and return to standing.',
    videoUrl: 'https://www.youtube.com/watch?v=l83R5PblSMA',
  ),
  ExerciseTutorial(
    name: 'Wall Push Ups',
    description: 'Place your hands against a wall and slowly bend your elbows. Push yourself back.',
    videoUrl: 'https://www.youtube.com/watch?v=wIPJvBQs7RA',
  ),
  ExerciseTutorial(
    name: 'Step Ups',
    description:
        'Step onto a stable platform and return to the starting position.',
    videoUrl: 'https://www.youtube.com/watch?v=wmQX_XQLnXo',
  ),
  ExerciseTutorial(
    name: 'Plank',
    description:
        'Keep your body straight while supporting yourself on your forearms.',
    videoUrl: 'https://www.youtube.com/watch?v=3QZlgJ40LfU',
  ),
  ExerciseTutorial(
    name: 'Knee Push Ups',
    description:
        'Keep your knees on the floor and lower your chest toward the ground.',
    videoUrl: 'https://www.youtube.com/watch?v=yVy4L0CGbyQ',
  ),
  ExerciseTutorial(
    name: 'Glute Bridges',
    description: 'Lie on your back and drive your hips upward while squeezing your glutes.',
    videoUrl: 'https://www.youtube.com/watch?v=tqp5XQPpTxY',
  ),
  ExerciseTutorial(
    name: 'Bird Dog',
    description: 'From your hands and knees, extend the opposite arm and leg while keeping your core stable.',
    videoUrl: 'https://www.youtube.com/watch?v=EHCqELGz3wo',
  ),
  ExerciseTutorial(
    name: 'Jumping Jacks',
    description: 'Perform jumping jacks at a steady pace. Keep your movements controlled.',
    videoUrl: 'https://www.youtube.com/watch?v=ni4HkRlYc3I',
  ),
  ExerciseTutorial(
    name: 'Mountain Climbers',
    description: 'Start in a plank position and alternate driving your knees toward your chest.',
    videoUrl: 'https://www.youtube.com/watch?v=Q1t6R7oLvT0',
  ),
  ExerciseTutorial(
    name: 'Reverse Lunges',
    description: 'Step backward and lower your body until your front leg is comfortably bent.',
    videoUrl: 'https://www.youtube.com/watch?v=BuUsQJeucmk',
  ),
  ExerciseTutorial(
    name: 'Burpees',
    description: 'Perform a squat, move into a plank, return to a squat and stand or jump.',
    videoUrl: 'https://www.youtube.com/watch?v=TU8QYVW0gDU',
  ),
  ExerciseTutorial(
    name: 'Push Ups',
    description: 'Keep your body straight and lower your chest under control.',
    videoUrl: 'https://www.youtube.com/watch?v=WDIpL0pjun0',
  ),
  ExerciseTutorial(
    name: 'Walking Lunges',
    description: 'Take controlled steps forward while lowering your back knee.',
    videoUrl: 'https://www.youtube.com/watch?v=vni4lElTvsY',
  ),
  ExerciseTutorial(
    name: 'Pike Push Ups',
    description:
        'Position your body in an inverted V and perform a controlled push-up.',
    videoUrl: 'https://www.youtube.com/watch?v=XckEEwa1BPI',
  ),
  ExerciseTutorial(
    name: 'Single Leg Glute Bridge',
    description: 'Lift your hips using one leg while keeping your core stable.',
    videoUrl: 'https://www.youtube.com/watch?v=tpIttHH1rHw',
  ),
  ExerciseTutorial(
    name: 'Decline Push Ups',
    description: 'Place your feet on a stable elevated surface and perform controlled push-ups.',
    videoUrl: 'https://www.youtube.com/watch?v=QBlYp-EwHlo',
  ),
  ExerciseTutorial(
    name: 'Bulgarian Split Squats',
    description: 'Place your rear foot on a stable surface and lower your body under control.',
    videoUrl: 'https://www.youtube.com/watch?v=Fmjj7wFJWRE',
  ),
  ExerciseTutorial(
    name: 'Diamond Push Ups',
    description:
        'Place your hands close together and perform controlled push-ups.',
    videoUrl: 'https://www.youtube.com/watch?v=J0DnG1_S92I',
  ),
  ExerciseTutorial(
    name: 'Jump Squats',
    description:
        'Perform a squat and explosively jump upward. Land softly and repeat.',
    videoUrl: 'https://www.youtube.com/watch?v=BRfxI2Es2lE',
  ),
  ExerciseTutorial(
    name: 'High Knees',
    description:
        'Drive your knees upward while maintaining a fast but controlled pace.',
    videoUrl: 'https://www.youtube.com/watch?v=ymdS7tM0zws',
  ),
  ExerciseTutorial(
    name: 'Plank Shoulder Taps',
    description: 'From a plank position, alternate tapping each shoulder while minimizing hip movement.',
    videoUrl: 'https://www.youtube.com/watch?v=wcKyqAMqueQ',
  ),
];
