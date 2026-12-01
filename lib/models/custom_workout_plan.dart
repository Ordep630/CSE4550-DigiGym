import 'package:uuid/uuid.dart';

import '../data/custom_workout_catalog.dart';
import 'exercise.dart';
import 'user_profile.dart';

/// A local planning prescription, deliberately separate from execution/history.
class CustomWorkoutExercise {
  final String id;
  final String catalogId;
  final Exercise exercise;
  const CustomWorkoutExercise({
    required this.id,
    required this.catalogId,
    required this.exercise,
  });
  static String catalogKey(Exercise exercise) => const Uuid().v5(
    Namespace.url.value,
    'digigym.exercise:${exercise.name.trim().toLowerCase()}',
  );
  // Keep the caller API while making availability independent of this profile
  // and recommendation fitting. A fresh sorted list cannot mutate defaults.
  static List<Exercise> catalog(UserProfile user) =>
      List<Exercise>.of(customWorkoutCatalog)
        ..sort((a, b) => a.name.compareTo(b.name));

  Map<String, Object?> toJson() => {
    'id': id,
    'catalogId': catalogId,
    'name': exercise.name,
    'description': exercise.description,
    'sets': exercise.setCount,
    'reps': exercise.repetitions,
    'seconds': exercise.secondsPerSet,
    'eachSide': exercise.eachSide,
    if (exercise.restSeconds != 60) 'restSeconds': exercise.restSeconds,
    if (exercise.sets != _canonicalPrescription(exercise))
      'prescription': exercise.sets,
  };
  static CustomWorkoutExercise fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid exercise');
    }
    final id = localPlanId(raw['id']);
    final catalogId = localPlanId(raw['catalogId']);
    final name = localPlanText(raw['name'], 120);
    final description = localPlanText(raw['description'], 2000);
    final sets = localPlanInt(raw['sets'], 1, 20);
    final seconds = raw['seconds'] == null
        ? null
        : localPlanInt(raw['seconds'], 1, 3600);
    final reps = raw['reps'] == null ? null : localPlanInt(raw['reps'], 1, 500);
    if ((seconds == null) == (reps == null) || raw['eachSide'] is! bool) {
      throw const FormatException('Invalid prescription');
    }
    final suffix = seconds != null
        ? ' seconds'
        : raw['eachSide'] == true
        ? ' each side'
        : '';
    final rest = raw['restSeconds'] == null
        ? 60
        : localPlanInt(raw['restSeconds'], 0, 3600);
    final prescription = raw['prescription'] == null
        ? '$sets x ${seconds ?? reps}$suffix'
        : localPlanText(raw['prescription'], 120);
    final Exercise exercise;
    try {
      exercise = Exercise(
        name: name,
        description: description,
        sets: prescription,
        restSeconds: rest,
      );
    } on ArgumentError {
      throw const FormatException('Invalid exercise timing');
    }
    if (exercise.setCount != sets ||
        exercise.secondsPerSet != seconds ||
        exercise.repetitions != reps ||
        exercise.eachSide != raw['eachSide']) {
      throw const FormatException('Inconsistent exercise timing');
    }
    return CustomWorkoutExercise(
      id: id,
      catalogId: catalogId,
      exercise: exercise,
    );
  }
}

String _canonicalPrescription(Exercise exercise) {
  final suffix = exercise.secondsPerSet != null
      ? ' seconds'
      : exercise.eachSide
      ? ' each side'
      : '';
  return '${exercise.setCount} x ${exercise.secondsPerSet ?? exercise.repetitions}$suffix';
}

class CustomWorkoutDay {
  final bool rest;
  final String? workoutTitle;
  final List<CustomWorkoutExercise> exercises;
  CustomWorkoutDay({
    this.rest = true,
    String? workoutTitle,
    List<CustomWorkoutExercise> exercises = const [],
  }) : workoutTitle = workoutTitle?.trim().isEmpty == true
           ? null
           : workoutTitle?.trim(),
       exercises = List.unmodifiable(exercises);
  Map<String, Object?> toJson() => {
    'rest': rest,
    if (workoutTitle != null) 'workoutTitle': workoutTitle,
    'exercises': exercises.map((e) => e.toJson()).toList(),
  };
  static CustomWorkoutDay fromJson(Object? raw) {
    if (raw is! Map<String, dynamic> ||
        raw['rest'] is! bool ||
        raw['exercises'] is! List) {
      throw const FormatException('Invalid day');
    }
    final rows = raw['exercises'] as List;
    if (rows.length > 30) throw const FormatException('Too many exercises');
    final exercises = rows.map(CustomWorkoutExercise.fromJson).toList();
    if ((raw['rest'] == true && exercises.isNotEmpty) ||
        (raw['rest'] == false && exercises.isEmpty) ||
        exercises.map((e) => e.id).toSet().length != exercises.length) {
      throw const FormatException('Invalid day assignment');
    }
    return CustomWorkoutDay(
      rest: raw['rest'] as bool,
      workoutTitle: raw['workoutTitle'] == null
          ? null
          : localPlanText(raw['workoutTitle'], 120),
      exercises: exercises,
    );
  }
}

class CustomWorkoutPlan {
  final String id;
  final String name;
  final List<CustomWorkoutDay> days;
  CustomWorkoutPlan({
    required this.id,
    required this.name,
    required List<CustomWorkoutDay> days,
  }) : days = List.unmodifiable(days);
  factory CustomWorkoutPlan.empty() => CustomWorkoutPlan(
    id: const Uuid().v4(),
    name: '',
    days: List.generate(7, (_) => CustomWorkoutDay()),
  );
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'days': days.map((d) => d.toJson()).toList(),
  };
  static CustomWorkoutPlan fromJson(Object? raw) {
    if (raw is! Map<String, dynamic> ||
        raw['days'] is! List ||
        (raw['days'] as List).length != 7) {
      throw const FormatException('Invalid plan');
    }
    return CustomWorkoutPlan(
      id: localPlanId(raw['id']),
      name: localPlanText(raw['name'], 100),
      days: (raw['days'] as List).map(CustomWorkoutDay.fromJson).toList(),
    );
  }
}

String localPlanText(Object? value, int max) {
  if (value is! String || value.trim().isEmpty || value.length > max) {
    throw const FormatException('Invalid text');
  }
  return value.trim();
}

String localPlanId(Object? value) {
  final text = localPlanText(value, 36);
  if (!RegExp(r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$')
      .hasMatch(text)) {
    throw const FormatException('Invalid identity');
  }
  return text;
}

int localPlanInt(Object? value, int min, int max) {
  if (value is! int || value < min || value > max) {
    throw const FormatException('Invalid number');
  }
  return value;
}
