import '../models/exercise.dart';

/// Independent defaults for the custom-plan picker only. Recommendations and
/// automatic scheduling continue using WorkoutPlan unchanged. Names preserve
/// the existing UUID-v5 catalog identities; saved plans retain their snapshots.
/// Equipment belongs in the existing description field, not new stored data.
final List<Exercise> customWorkoutCatalog = List.unmodifiable([
  // The original 26 identities, including both single-leg bridge variants.
  Exercise(
    name: 'Walking',
    sets: '10-15 minutes',
    description:
        'Walk at a comfortable but consistent pace. Keep your posture upright.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Bodyweight Squats',
    sets: '2 x 10',
    description: 'Stand with your feet shoulder-width apart. Lower your hips slowly and return to standing.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Wall Push Ups',
    sets: '2 x 10',
    description: 'Place your hands against a wall and slowly bend your elbows. Push yourself back.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Step Ups',
    sets: '2 x 10 each leg',
    description:
        'Step onto a stable platform and return to the starting position.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Plank',
    sets: '2 x 20 seconds',
    description:
        'Keep your body straight while supporting yourself on your forearms.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Knee Push Ups',
    sets: '3 x 8',
    description:
        'Keep your knees on the floor and lower your chest toward the ground.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Glute Bridges',
    sets: '3 x 12',
    description: 'Lie on your back and drive your hips upward while squeezing your glutes.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Bird Dog',
    sets: '3 x 8 each side',
    description: 'From your hands and knees, extend the opposite arm and leg while keeping your core stable.',
    restSeconds: 45,
  ),
  Exercise(
    name: 'Jumping Jacks',
    sets: '3 x 30 seconds',
    description: 'Perform jumping jacks at a steady pace. Keep your movements controlled.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Mountain Climbers',
    sets: '3 x 20',
    description: 'Start in a plank position and alternate driving your knees toward your chest.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Reverse Lunges',
    sets: '3 x 10 each leg',
    description: 'Step backward and lower your body until your front leg is comfortably bent.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Burpees',
    sets: '3 x 8',
    description: 'Perform a squat, move into a plank, return to a squat and stand or jump.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Push Ups',
    sets: '4 x 12',
    description: 'Keep your body straight and lower your chest under control.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Walking Lunges',
    sets: '3 x 12 each leg',
    description: 'Take controlled steps forward while lowering your back knee.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Pike Push Ups',
    sets: '3 x 8',
    description:
        'Position your body in an inverted V and perform a controlled push-up.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Single Leg Glute Bridge',
    sets: '3 x 10 each leg',
    description: 'Lift your hips using one leg while keeping your core stable.',
    restSeconds: 60,
  ),
  Exercise(
    name: 'Jump Squats',
    sets: '4 x 15',
    description:
        'Perform a squat and explosively jump upward. Land softly and repeat.',
    restSeconds: 75,
  ),
  Exercise(
    name: 'High Knees',
    sets: '4 x 45 seconds',
    description:
        'Drive your knees upward while maintaining a fast but controlled pace.',
    restSeconds: 75,
  ),
  Exercise(
    name: 'Decline Push Ups',
    sets: '4 x 12',
    description: 'Place your feet on a stable elevated surface and perform controlled push-ups.',
    restSeconds: 75,
  ),
  Exercise(
    name: 'Bulgarian Split Squats',
    sets: '4 x 10 each leg',
    description: 'Place your rear foot on a stable surface and lower your body under control.',
    restSeconds: 75,
  ),
  Exercise(
    name: 'Diamond Push Ups',
    sets: '4 x 10',
    description:
        'Place your hands close together and perform controlled push-ups.',
    restSeconds: 75,
  ),
  Exercise(
    name: 'Single Leg Glute Bridges',
    sets: '4 x 15 each leg',
    description: 'Drive your hips upward while using one leg.',
    restSeconds: 75,
  ),
  Exercise(
    name: 'Plank Shoulder Taps',
    sets: '4 x 20',
    description: 'From a plank position, alternate tapping each shoulder while minimizing hip movement.',
    restSeconds: 75,
  ),
  Exercise(
    name: 'Easy Walking',
    sets: '5 minutes',
    description: 'Walk at an easy conversational pace. Keep your posture upright and shoulders relaxed.',
    restSeconds: 20,
  ),
  Exercise(
    name: 'Standing Shoulder Circles',
    sets: '1 x 30 seconds',
    description: 'Stand tall with arms relaxed. Slowly roll your shoulders forward, then backward, without forcing the movement.',
    restSeconds: 20,
  ),
  Exercise(
    name: 'Gentle Standing March',
    sets: '1 x 60 seconds',
    description: 'March slowly in place with comfortable knee lifts. Use a stable support if needed and keep breathing evenly.',
    restSeconds: 20,
  ),

  // Legs.
  Exercise(
    name: 'Goblet Squat',
    sets: '3 x 10',
    description: 'Hold a dumbbell or kettlebell at your chest. Sit down between your hips with knees following your toes, then stand with control.',
  ),
  Exercise(
    name: 'Dumbbell Romanian Deadlift',
    sets: '3 x 10',
    description: 'Hold dumbbells close to your legs with knees slightly bent. Push your hips back while keeping your back neutral, then stand by extending your hips.',
  ),
  Exercise(
    name: 'Standing Calf Raise',
    sets: '3 x 15',
    description: 'Stand tall with feet hip-width apart; use a wall for balance if needed. Rise onto the balls of your feet, pause, and lower your heels slowly.',
  ),
  Exercise(
    name: 'Hip Thrust',
    sets: '3 x 12',
    description: 'Support your upper back on a stable bench with feet flat. Lift your hips by pressing through your feet, keeping your ribs down and avoiding an arched lower back.',
  ),
  Exercise(
    name: 'Lateral Lunge',
    sets: '3 x 10 each side',
    description: 'From standing, step sideways and bend the stepping knee while sitting your hips back. Keep the other leg long, then push back to standing.',
  ),
  Exercise(
    name: 'Leg Press',
    sets: '3 x 10',
    description: 'Use a leg press machine with your back supported and feet flat on the platform. Bend your knees through a comfortable range without lifting your hips, then press without locking your knees.',
  ),
  Exercise(
    name: 'Hamstring Curl',
    sets: '3 x 12',
    description: 'Adjust a hamstring curl machine so its pivot aligns with your knees. Keep your hips supported, bend your knees to move the pad, and return slowly.',
  ),
  Exercise(
    name: 'Wall Sit',
    sets: '2 x 30 seconds',
    description: 'Rest your back against a wall with feet forward. Slide into a comfortable squat position with knees aligned over your feet, and hold while breathing steadily.',
  ),

  // Chest.
  Exercise(
    name: 'Dumbbell Bench Press',
    sets: '3 x 10',
    description: 'Lie on a flat bench with feet planted and a dumbbell in each hand. Lower the weights beside your chest with elbows comfortably angled, then press upward with control.',
  ),
  Exercise(
    name: 'Incline Dumbbell Press',
    sets: '3 x 10',
    description: 'Lie on a slightly inclined bench with feet planted. Lower dumbbells beside your upper chest, then press upward without shrugging or arching your lower back.',
  ),
  Exercise(
    name: 'Dumbbell Chest Fly',
    sets: '3 x 12',
    description: 'Lie on a flat bench holding dumbbells over your chest with elbows slightly bent. Open your arms through a comfortable range, then bring the weights together without changing the elbow bend.',
  ),
  Exercise(
    name: 'Chest Press Machine',
    sets: '3 x 10',
    description: 'Adjust the chest press seat so the handles sit near mid-chest. Keep your back supported, press forward, and return slowly without locking your elbows.',
  ),
  Exercise(
    name: 'Cable Chest Fly',
    sets: '3 x 12',
    description: 'Stand between cable pulleys around chest height with a staggered stance. Keep a slight elbow bend as you bring your hands together in front of your chest, then return with control.',
  ),

  // Back.
  Exercise(
    name: 'Assisted Pull-Up',
    sets: '3 x 8',
    description: 'Use an assisted pull-up machine adjusted for support. Pull your elbows down to raise your chest toward the bar, then lower slowly without swinging.',
  ),
  Exercise(
    name: 'Pull-Up',
    sets: '3 x 6',
    description: 'Grip a fixed pull-up bar and keep your trunk controlled. Pull your elbows down until your chin clears the bar, then lower through a comfortable range without swinging.',
  ),
  Exercise(
    name: 'Lat Pulldown',
    sets: '3 x 10',
    description: 'Sit at a lat pulldown machine with your thighs secured. Pull the bar toward your upper chest while keeping your torso steady, then return slowly; keep the bar in front of your head.',
  ),
  Exercise(
    name: 'Seated Cable Row',
    sets: '3 x 10',
    description: 'Sit at a cable row station with feet supported and your spine neutral. Pull the handle toward your lower ribs without rocking your torso, then extend your arms with control.',
  ),
  Exercise(
    name: 'Single-Arm Dumbbell Row',
    sets: '3 x 10 each side',
    description: 'Support one hand on a stable bench and keep your back neutral. Pull a dumbbell toward your hip without twisting your torso, then lower it slowly.',
  ),
  Exercise(
    name: 'Resistance Band Row',
    sets: '3 x 12',
    description: 'Secure a resistance band to a fixed anchor around torso height. Keep your trunk steady as you pull your elbows back, then return slowly while maintaining control of the band.',
  ),
  Exercise(
    name: 'Straight-Arm Pulldown',
    sets: '3 x 12',
    description: 'Face a high cable pulley holding its bar with a slight elbow bend. Keep your trunk steady as you pull the bar toward your thighs, then return without turning the movement into an elbow curl.',
  ),

  // Shoulders.
  Exercise(
    name: 'Dumbbell Shoulder Press',
    sets: '3 x 10',
    description: 'Hold dumbbells near shoulder height while sitting or standing tall. Press overhead through a comfortable range without arching your back, then lower with control.',
  ),
  Exercise(
    name: 'Lateral Raise',
    sets: '3 x 12',
    description: 'Stand holding dumbbells at your sides with elbows slightly bent. Raise your arms out to about shoulder height without shrugging or swinging, then lower slowly.',
  ),
  Exercise(
    name: 'Reverse Dumbbell Fly',
    sets: '3 x 12',
    description: 'Hold dumbbells and hinge forward at your hips with a neutral back. Keeping elbows softly bent, open your arms out to the sides, then lower without swinging.',
  ),
  Exercise(
    name: 'Arnold Press',
    sets: '3 x 10',
    description: 'Hold dumbbells in front of your shoulders with palms facing you. As you press overhead, rotate your palms forward through a comfortable range; reverse the movement slowly.',
  ),

  // Arms.
  Exercise(
    name: 'Dumbbell Biceps Curl',
    sets: '3 x 12',
    description: 'Stand holding dumbbells with palms forward and elbows near your sides. Bend your elbows without swinging your torso, then lower the weights slowly.',
  ),
  Exercise(
    name: 'Hammer Curl',
    sets: '3 x 12',
    description: 'Hold dumbbells with palms facing inward. Keep your elbows near your sides as you curl the weights, then lower without swinging.',
  ),
  Exercise(
    name: 'Preacher Curl',
    sets: '3 x 10',
    description: 'Support your upper arms on a preacher bench while holding dumbbells or an EZ bar. Curl with controlled elbows, then lower without forcefully locking your arms.',
  ),
  Exercise(
    name: 'Triceps Pushdown',
    sets: '3 x 12',
    description: 'Face a high cable pulley with a bar or rope attachment. Keep your upper arms near your sides, straighten your elbows, then return slowly without moving your shoulders.',
  ),
  Exercise(
    name: 'Overhead Triceps Extension',
    sets: '3 x 12',
    description: 'Hold one dumbbell securely with both hands overhead. Keeping your ribs down and elbows comfortably forward, bend your elbows to lower the weight behind your head, then extend with control.',
  ),

  // Core.
  Exercise(
    name: 'Dead Bug',
    sets: '2 x 10 each side',
    description: 'Lie on your back with arms up and hips and knees bent. Keep your lower back gently supported as you extend the opposite arm and leg, then return and alternate sides.',
  ),
  Exercise(
    name: 'Side Plank',
    sets: '4 x 20 seconds',
    description: 'Support yourself on one forearm with your elbow under your shoulder and legs stacked. Lift your hips into a straight line and breathe steadily. Alternate sides between timed sets.',
  ),
  Exercise(
    name: 'Bicycle Crunch',
    sets: '2 x 12 each side',
    description: 'Lie on your back with hands lightly supporting your head. Rotate your trunk toward the opposite bent knee while extending the other leg, alternating sides without pulling your neck.',
  ),
  Exercise(
    name: 'Russian Twist',
    sets: '2 x 12 each side',
    description: 'Sit with knees bent and feet supported, leaning back slightly while keeping your back long. Rotate your rib cage gently from side to side without rounding your lower back.',
  ),
  Exercise(
    name: 'Hanging Knee Raise',
    sets: '3 x 10',
    description: 'Hang from a secure bar with shoulders controlled. Raise your knees toward your torso without swinging, then lower slowly.',
  ),

  // Cardio.
  Exercise(
    name: 'Stationary Cycling',
    sets: '5 minutes',
    description: 'Adjust a stationary bike so your knee stays slightly bent at the bottom of the pedal stroke. Pedal smoothly at a comfortable, controlled pace.',
  ),
  Exercise(
    name: 'Rowing Machine',
    sets: '5 minutes',
    description: 'Secure your feet on a rowing machine. Drive with your legs, hinge back slightly, then pull the handle toward your lower ribs; return arms first, then hinge forward and bend your knees.',
  ),
  Exercise(
    name: 'Incline Treadmill Walk',
    sets: '5 minutes',
    description: 'Walk on a treadmill at a comfortable speed and incline. Stay upright with natural steps, avoid leaning on the rails, and use the safety clip.',
  ),
  Exercise(
    name: 'Jump Rope',
    sets: '3 x 30 seconds',
    description: 'Use a jump rope in a clear space. Turn the rope mainly with your wrists and make small jumps, landing softly with relaxed knees.',
  ),
]);
