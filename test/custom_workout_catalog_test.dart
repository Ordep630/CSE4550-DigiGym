import 'dart:convert';

import 'package:digigym/data/custom_workout_catalog.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/exercise.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/local_workout_plans.dart';
import 'package:digigym/utils/workout_calories.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'support/memory_schedule_storage.dart';

// The pre-expansion identity contract, captured independently of the catalog.
const legacyIds = <String, String>{
  'Walking': '66bac5c8-772f-5fd5-81c2-a6cf9180b023',
  'Bodyweight Squats': '588afb4e-6d9e-580c-9773-1e46809464ae',
  'Wall Push Ups': '9f16ab54-ec0e-5cd8-a554-26845148d850',
  'Step Ups': '324de5d0-7788-58fc-a7c8-9910359ad75d',
  'Plank': '31f013c3-e13f-5f40-ac4c-4c4d4c5d7d15',
  'Knee Push Ups': '426b0833-5224-5d15-9828-f85b3f325e87',
  'Glute Bridges': 'a737c908-8b89-51fe-aa98-07faf735c2ae',
  'Bird Dog': 'c99be171-43b0-5bfe-88fd-58aa2e0365ca',
  'Jumping Jacks': 'df76809d-876f-5b97-b413-921f31ef3dcf',
  'Mountain Climbers': '2022a91f-8726-5a1a-a519-120104fddb6e',
  'Reverse Lunges': '109e854f-2c47-5354-a8e3-c544965fe8eb',
  'Burpees': '4a87160b-1439-5ce4-8cc8-e485ae9dfe03',
  'Push Ups': '21e2de47-560b-5f81-8fdc-631ae7b556cf',
  'Walking Lunges': 'd13da72f-0f15-5c53-a13c-e1ac9a93de7f',
  'Pike Push Ups': '17288de1-d45d-5773-8902-28d56aa87104',
  'Single Leg Glute Bridge': '70fce6ab-162b-5cb2-9192-11a6fcdcccb6',
  'Jump Squats': '46a85681-c2ff-5632-b25f-f869fafbe7b4',
  'High Knees': '796999a1-2bf6-518c-ac82-759ee264d0e0',
  'Decline Push Ups': '43cc3be6-7dba-58d5-be48-3dfd34e10999',
  'Bulgarian Split Squats': 'a8eef349-6f19-56fd-8079-0d95592a6af7',
  'Diamond Push Ups': 'befa85fb-3809-55ef-bb25-a5c9397293d9',
  'Single Leg Glute Bridges': '443b0095-be27-5f3b-9bcc-b5f69a8438cb',
  'Plank Shoulder Taps': '945d5aee-7465-5744-8e1a-7031f182d802',
  'Easy Walking': 'cd0a55e0-3f09-59d7-9676-8a4254d248a8',
  'Standing Shoulder Circles': '30e06960-ba3c-57a9-86c5-8aa17eb789ad',
  'Gentle Standing March': '8213db25-c49d-5cec-8bd8-ec618f05421f',
};
const additions = <String>{
  'Goblet Squat',
  'Dumbbell Romanian Deadlift',
  'Standing Calf Raise',
  'Hip Thrust',
  'Lateral Lunge',
  'Leg Press',
  'Hamstring Curl',
  'Wall Sit',
  'Dumbbell Bench Press',
  'Incline Dumbbell Press',
  'Dumbbell Chest Fly',
  'Chest Press Machine',
  'Cable Chest Fly',
  'Assisted Pull-Up',
  'Pull-Up',
  'Lat Pulldown',
  'Seated Cable Row',
  'Single-Arm Dumbbell Row',
  'Resistance Band Row',
  'Straight-Arm Pulldown',
  'Dumbbell Shoulder Press',
  'Lateral Raise',
  'Reverse Dumbbell Fly',
  'Arnold Press',
  'Dumbbell Biceps Curl',
  'Hammer Curl',
  'Preacher Curl',
  'Triceps Pushdown',
  'Overhead Triceps Extension',
  'Dead Bug',
  'Side Plank',
  'Bicycle Crunch',
  'Russian Twist',
  'Hanging Knee Raise',
  'Stationary Cycling',
  'Rowing Machine',
  'Incline Treadmill Walk',
  'Jump Rope',
};

UserProfile user({
  String level = 'Beginner',
  String goal = 'Lose Weight',
  int minutes = 30,
}) => UserProfile(
  accountId: 'isolated-catalog-account',
  name: 'Test',
  email: 'catalog@example.test',
  fitnessLevel: level,
  fitnessGoal: goal,
  workoutTime: minutes,
);

void main() {
  test('64 unique picker entries preserve all 26 legacy IDs and add exactly 38 names', () {
    final catalog = CustomWorkoutExercise.catalog(user());
    expect(catalog, hasLength(64));
    expect(catalog.map((e) => e.name).toSet(), {
      ...legacyIds.keys,
      ...additions,
    });
    expect(
      catalog.map((e) => e.name.trim().toLowerCase()).toSet(),
      hasLength(64),
    );
    expect(
      catalog.map(CustomWorkoutExercise.catalogKey).toSet(),
      hasLength(64),
    );
    for (final item in catalog.where((e) => legacyIds.containsKey(e.name))) {
      expect(CustomWorkoutExercise.catalogKey(item), legacyIds[item.name]);
    }
    expect(
      legacyIds['Single Leg Glute Bridge'],
      isNot(legacyIds['Single Leg Glute Bridges']),
    );
    expect(
      catalog.map((e) => e.name).toList(),
      orderedEquals(catalog.map((e) => e.name).toList()..sort()),
    );
    catalog.clear();
    expect(CustomWorkoutExercise.catalog(user()), hasLength(64));
    expect(() => customWorkoutCatalog.clear(), throwsUnsupportedError);
  });

  test(
    'all entries remain available independently of level, goal and time budget',
    () {
      final expected = CustomWorkoutExercise.catalog(user())
          .map(CustomWorkoutExercise.catalogKey)
          .toList();
      for (final level in ['Beginner', 'Intermediate', 'Advanced']) {
        for (final goal in [
          'Lose Weight',
          'Build Muscle',
          'Gain Weight',
          'Maintain Weight',
        ]) {
          for (final minutes in [0, 1, 5, 30, 75]) {
            final profile = user(level: level, goal: goal, minutes: minutes);
            expect(
              CustomWorkoutExercise.catalog(profile)
                  .map(CustomWorkoutExercise.catalogKey)
                  .toList(),
              expected,
              reason: '$level / $goal / $minutes minutes',
            );
          }
        }
      }
    },
  );

  test('new repetition, per-side and timed prescriptions round-trip through saved-plan validation', () {
    for (final exercise in customWorkoutCatalog.where(
      (e) => additions.contains(e.name),
    )) {
      final original = CustomWorkoutExercise(
        id: const Uuid().v4(),
        catalogId: CustomWorkoutExercise.catalogKey(exercise),
        exercise: exercise,
      );
      expect(
        CustomWorkoutExercise.fromJson(original.toJson()).toJson(),
        original.toJson(),
        reason: exercise.name,
      );
      expect(exercise.description.trim(), isNotEmpty);
    }
    Exercise named(String name) =>
        customWorkoutCatalog.singleWhere((e) => e.name == name);
    expect(named('Single-Arm Dumbbell Row').eachSide, isTrue);
    expect(named('Dead Bug').eachSide, isTrue);
    expect(named('Wall Sit').secondsPerSet, 30);
    expect(named('Side Plank').secondsPerSet, 20);
    expect(named('Side Plank').description, contains('Alternate sides'));
    for (final name in [
      'Stationary Cycling',
      'Rowing Machine',
      'Incline Treadmill Walk',
    ]) {
      expect(named(name).secondsPerSet, 300);
    }
    expect(named('Jump Rope').secondsPerSet, 30);
  });

  test('loading existing saved plans keeps snapshots, IDs, active selection and storage unchanged', () async {
    final storage = MemoryScheduleStorage();
    final store = LocalWorkoutPlans(accountId: 'existing', storage: storage);
    addTearDown(store.dispose);
    final planId = const Uuid().v4();
    final plan = CustomWorkoutPlan(
      id: planId,
      name: 'Existing plan',
      days: [
        CustomWorkoutDay(
          rest: false,
          exercises: [
            for (final entry in legacyIds.entries)
              CustomWorkoutExercise(
                id: const Uuid().v4(),
                catalogId: entry.value,
                exercise: Exercise(
                  name: entry.key,
                  description: 'My saved instruction snapshot',
                  sets: '5 x 7',
                ),
              ),
          ],
        ),
        for (var day = 1; day < 7; day++) CustomWorkoutDay(),
      ],
    );
    final raw = jsonEncode({
      'version': 1,
      'activePlanId': planId,
      'plans': [plan.toJson()],
    });
    storage.values[store.storageKey] = raw;
    await store.initialize();
    CustomWorkoutExercise.catalog(user(level: 'Advanced', minutes: 1));
    expect(store.ready, isTrue);
    expect(store.activePlanId, planId);
    expect(store.plans.single.toJson(), plan.toJson());
    expect(storage.values, {store.storageKey: raw});
    expect(storage.writes, 0);
  });

  test(
    'new exercise calorie estimates remain unsupported instead of fabricated',
    () {
      for (final level in ['Beginner', 'Intermediate', 'Advanced']) {
        for (final goal in [
          'Lose Weight',
          'Build Muscle',
          'Gain Weight',
          'Maintain Weight',
        ]) {
          for (final name in additions) {
            expect(
              WorkoutCalories.baseCalories(
                level: level,
                goal: goal,
                exercise: name,
              ),
              isNull,
            );
          }
          expect(
            WorkoutCalories.forExercises(
              level: level,
              goal: goal,
              exercises: additions,
              bodyWeightKg: 70,
            ),
            0,
          );
        }
      }
    },
  );
}
