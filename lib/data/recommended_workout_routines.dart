import '../models/exercise.dart';
import '../models/user_profile.dart';
import '../models/workout_plan.dart';
import '../models/workout_schedule_day.dart';
import 'custom_workout_catalog.dart';

/// Discovery-only choices. Preserve the three existing alternative indices and
/// include the unchanged primary plan as the fourth original choice. Automatic
/// scheduling continues calling WorkoutPlan.alternativesForUser directly.
List<WorkoutPlan> recommendedWorkoutSelections(UserProfile user) {
  final primary = WorkoutPlan.forUser(user);
  return List.unmodifiable([
    ...WorkoutPlan.alternativesForUser(user),
    if (primary.exercises.isNotEmpty) primary,
    ...additionalRecommendedWorkouts(user),
  ]);
}

/// Fixed, explicitly chosen prescriptions: show their real estimated duration
/// even when it exceeds the saved time preference. Do not truncate compositions,
/// assign them to a date, activate a plan or attach recording/checklist state.
List<WorkoutPlan> additionalRecommendedWorkouts(UserProfile user) {
  if (!{'Beginner', 'Intermediate', 'Advanced'}.contains(user.fitnessLevel) ||
      !{
        'Lose Weight',
        'Maintain Weight',
        'Gain Weight',
        'Build Muscle',
      }.contains(user.fitnessGoal)) {
    return const [];
  }
  final sets = user.fitnessLevel == 'Beginner' ? 2 : 3;
  final rest = switch (user.fitnessLevel) {
    'Beginner' => 45,
    'Intermediate' => 60,
    _ => 75,
  };
  Exercise prescription(String name, {int? count, int? restSeconds}) {
    final source = customWorkoutCatalog.singleWhere((e) => e.name == name);
    final volume = source.withVolume(count: count ?? sets);
    return Exercise(
      name: source.name,
      description: source.description,
      sets: volume.sets,
      restSeconds: restSeconds ?? rest,
    );
  }

  WorkoutPlan routine(
    String title,
    String description,
    ScheduledWorkoutType type,
    List<String> names,
  ) => WorkoutPlan.catalogRoutine(
    user: user,
    title: title,
    description: description,
    workoutType: type,
    exercises: names.map(prescription).toList(),
  );

  return List.unmodifiable([
    routine(
      'Push Day',
      'Chest, shoulders and triceps using dumbbells, a flat bench and a cable station.',
      ScheduledWorkoutType.push,
      [
        'Dumbbell Bench Press',
        'Dumbbell Shoulder Press',
        'Lateral Raise',
        'Triceps Pushdown',
      ],
    ),
    routine(
      'Pull Day',
      'Back and biceps using a lat-pulldown machine, seated cable row and dumbbells.',
      ScheduledWorkoutType.pull,
      [
        'Lat Pulldown',
        'Seated Cable Row',
        'Reverse Dumbbell Fly',
        'Dumbbell Biceps Curl',
      ],
    ),
    routine(
      'Leg Day',
      'Quads, hamstrings and glutes with dumbbells or a kettlebell and a stable bench.',
      ScheduledWorkoutType.lowerBody,
      [
        'Goblet Squat',
        'Dumbbell Romanian Deadlift',
        'Hip Thrust',
        'Standing Calf Raise',
      ],
    ),
    routine(
      'Upper Body Strength',
      'Balanced pushing and pulling with dumbbells, a bench and a lat-pulldown machine.',
      ScheduledWorkoutType.upperBody,
      [
        'Dumbbell Bench Press',
        'Single-Arm Dumbbell Row',
        'Dumbbell Shoulder Press',
        'Lat Pulldown',
        'Hammer Curl',
      ],
    ),
    routine(
      'Lower Body Strength & Stability',
      'Bodyweight leg and glute work with lateral movement and single-leg control. No weights required.',
      ScheduledWorkoutType.lowerBody,
      [
        'Bodyweight Squats',
        'Lateral Lunge',
        'Single Leg Glute Bridge',
        'Standing Calf Raise',
      ],
    ),
    routine(
      'Full Body Dumbbell Workout',
      'Full-body resistance training with dumbbells and a flat bench, combining squatting, hinging, pushing and rowing.',
      ScheduledWorkoutType.fullBody,
      [
        'Goblet Squat',
        'Dumbbell Romanian Deadlift',
        'Dumbbell Bench Press',
        'Single-Arm Dumbbell Row',
        'Dumbbell Shoulder Press',
      ],
    ),
    WorkoutPlan.catalogRoutine(
      user: user,
      title: 'Beginner Low-Impact Conditioning',
      description: 'Gentle standing and floor-based strength and cardio, with a wall for push-ups. No jumping or gym equipment; two sets with short rests at every level.',
      workoutType: ScheduledWorkoutType.cardio,
      exercises: [
        for (final name in [
          'Bodyweight Squats',
          'Wall Push Ups',
          'Glute Bridges',
          'Dead Bug',
        ])
          prescription(name, count: 2, restSeconds: 30),
        prescription('Gentle Standing March', count: 1, restSeconds: 30),
      ],
    ),
  ]);
}
