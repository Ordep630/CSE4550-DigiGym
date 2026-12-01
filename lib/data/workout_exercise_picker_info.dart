/// Display-only information for the existing catalog names. These labels never
/// change catalog IDs, prescriptions, saved snapshots or recording metadata.
typedef WorkoutExercisePickerInfo = ({String category, String equipment});

const _categories = <String, List<String>>{
  'Legs': [
    'Bodyweight Squats',
    'Step Ups',
    'Glute Bridges',
    'Reverse Lunges',
    'Walking Lunges',
    'Single Leg Glute Bridge',
    'Single Leg Glute Bridges',
    'Jump Squats',
    'Bulgarian Split Squats',
    'Goblet Squat',
    'Dumbbell Romanian Deadlift',
    'Standing Calf Raise',
    'Hip Thrust',
    'Lateral Lunge',
    'Leg Press',
    'Hamstring Curl',
    'Wall Sit',
  ],
  'Chest': [
    'Wall Push Ups',
    'Knee Push Ups',
    'Push Ups',
    'Decline Push Ups',
    'Dumbbell Bench Press',
    'Incline Dumbbell Press',
    'Dumbbell Chest Fly',
    'Chest Press Machine',
    'Cable Chest Fly',
  ],
  'Back': [
    'Assisted Pull-Up',
    'Pull-Up',
    'Lat Pulldown',
    'Seated Cable Row',
    'Single-Arm Dumbbell Row',
    'Resistance Band Row',
    'Straight-Arm Pulldown',
  ],
  'Shoulders': [
    'Pike Push Ups',
    'Dumbbell Shoulder Press',
    'Lateral Raise',
    'Reverse Dumbbell Fly',
    'Arnold Press',
  ],
  'Arms': [
    'Diamond Push Ups',
    'Dumbbell Biceps Curl',
    'Hammer Curl',
    'Preacher Curl',
    'Triceps Pushdown',
    'Overhead Triceps Extension',
  ],
  'Core': [
    'Bird Dog',
    'Plank',
    'Plank Shoulder Taps',
    'Dead Bug',
    'Side Plank',
    'Bicycle Crunch',
    'Russian Twist',
    'Hanging Knee Raise',
  ],
  'Cardio': [
    'Walking',
    'Jumping Jacks',
    'Mountain Climbers',
    'Burpees',
    'High Knees',
    'Stationary Cycling',
    'Rowing Machine',
    'Incline Treadmill Walk',
    'Jump Rope',
  ],
  'Recovery': [
    'Easy Walking',
    'Standing Shoulder Circles',
    'Gentle Standing March',
  ],
};

// Equipment follows the catalog instructions without assuming user availability
// or prescribing loads. Known bodyweight entries need no gym equipment.
const _equipment = <String, String>{
  'Wall Push Ups': 'Wall',
  'Step Ups': 'Stable platform',
  'Decline Push Ups': 'Stable elevated surface',
  'Bulgarian Split Squats': 'Stable elevated surface',
  'Gentle Standing March': 'Optional stable support',
  'Goblet Squat': 'Dumbbell or kettlebell',
  'Dumbbell Romanian Deadlift': 'Dumbbells',
  'Standing Calf Raise': 'Optional wall for balance',
  'Hip Thrust': 'Stable bench',
  'Leg Press': 'Leg press machine',
  'Hamstring Curl': 'Hamstring curl machine',
  'Wall Sit': 'Wall',
  'Dumbbell Bench Press': 'Dumbbells and flat bench',
  'Incline Dumbbell Press': 'Dumbbells and incline bench',
  'Dumbbell Chest Fly': 'Dumbbells and flat bench',
  'Chest Press Machine': 'Chest press machine',
  'Cable Chest Fly': 'Cable pulleys',
  'Assisted Pull-Up': 'Assisted pull-up machine',
  'Pull-Up': 'Fixed pull-up bar',
  'Lat Pulldown': 'Lat pulldown machine',
  'Seated Cable Row': 'Cable row station',
  'Single-Arm Dumbbell Row': 'Dumbbell and stable bench',
  'Resistance Band Row': 'Resistance band and fixed anchor',
  'Straight-Arm Pulldown': 'High cable pulley',
  'Dumbbell Shoulder Press': 'Dumbbells',
  'Lateral Raise': 'Dumbbells',
  'Reverse Dumbbell Fly': 'Dumbbells',
  'Arnold Press': 'Dumbbells',
  'Dumbbell Biceps Curl': 'Dumbbells',
  'Hammer Curl': 'Dumbbells',
  'Preacher Curl': 'Preacher bench and dumbbells or EZ bar',
  'Triceps Pushdown': 'High cable pulley',
  'Overhead Triceps Extension': 'Dumbbell',
  'Hanging Knee Raise': 'Secure bar',
  'Stationary Cycling': 'Stationary bike',
  'Rowing Machine': 'Rowing machine',
  'Incline Treadmill Walk': 'Treadmill',
  'Jump Rope': 'Jump rope',
};

final _categoryByName = {
  for (final group in _categories.entries)
    for (final name in group.value) name: group.key,
};

WorkoutExercisePickerInfo? workoutExercisePickerInfo(String name) {
  final category = _categoryByName[name];
  if (category == null) return null;
  return (category: category, equipment: _equipment[name] ?? 'No equipment');
}
