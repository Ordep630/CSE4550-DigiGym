import 'package:digigym/data/custom_workout_catalog.dart';
import 'package:digigym/data/recommended_workout_routines.dart';
import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/user_profile.dart';
import 'package:digigym/models/workout_checklist.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:digigym/utils/workout_calories.dart';
import 'package:flutter_test/flutter_test.dart';

const newRoutineNames = <String>{
  'Push Day',
  'Pull Day',
  'Leg Day',
  'Upper Body Strength',
  'Lower Body Strength & Stability',
  'Full Body Dumbbell Workout',
  'Beginner Low-Impact Conditioning',
};

UserProfile profile(String level, String goal, int minutes) => UserProfile(
  name: 'Isolated routine test',
  email: 'routines@example.test',
  fitnessLevel: level,
  fitnessGoal: goal,
  workoutTime: minutes,
);

void main() {
  test('all standard supported profiles have 11 unique selections with the original four unchanged', () {
    for (final level in ['Beginner', 'Intermediate', 'Advanced']) {
      for (final goal in [
        'Lose Weight',
        'Build Muscle',
        'Gain Weight',
        'Maintain Weight',
      ]) {
        for (final minutes in [15, 30, 45, 60]) {
          final user = profile(level, goal, minutes);
          final originals = [
            ...WorkoutPlan.alternativesForUser(user),
            WorkoutPlan.forUser(user),
          ];
          final selections = recommendedWorkoutSelections(user);
          expect(
            selections,
            hasLength(11),
            reason: '$level / $goal / $minutes',
          );
          expect(selections.map((p) => p.title).toSet(), hasLength(11));
          expect(selections.map(workoutChecklistPlanId).toSet(), hasLength(11));
          for (var i = 0; i < 4; i++) {
            expect(
              workoutChecklistPlanId(selections[i]),
              workoutChecklistPlanId(originals[i]),
            );
            expect(selections[i].description, originals[i].description);
            expect(
              selections[i].estimatedSeconds,
              originals[i].estimatedSeconds,
            );
            expect(selections[i].minimumMinutes, originals[i].minimumMinutes);
            expect(selections[i].caloriesBurned, originals[i].caloriesBurned);
          }
          expect(
            selections.skip(4).map((p) => p.title).toSet(),
            newRoutineNames,
          );
          expect(
            recommendedWorkoutSelections(user).map(workoutChecklistPlanId),
            selections.map(workoutChecklistPlanId),
          );
          expect(() => selections.clear(), throwsUnsupportedError);
        }
      }
    }
  });

  test('new prescriptions reuse catalog identities and valid saved-exercise fields without calorie inventions', () {
    final catalog = {for (final e in customWorkoutCatalog) e.name: e};
    for (final level in ['Beginner', 'Intermediate', 'Advanced']) {
      final user = profile(level, 'Build Muscle', 30);
      for (final plan in additionalRecommendedWorkouts(user)) {
        expect(plan.exercises.length, inInclusiveRange(4, 5));
        expect(
          plan.exercises.map((e) => e.name).toSet(),
          hasLength(plan.exercises.length),
        );
        expect(plan.estimatedSeconds, greaterThan(180));
        expect(plan.durationMinutes, (plan.estimatedSeconds / 60).ceil());
        expect(plan.customPlanId, isNull);
        expect(plan.isRecovery, isFalse);
        for (final e in plan.exercises) {
          expect(e.description, catalog[e.name]!.description);
          expect(
            CustomWorkoutExercise.catalogKey(e),
            CustomWorkoutExercise.catalogKey(catalog[e.name]!),
          );
          expect(e.setCount, inInclusiveRange(1, 3));
          expect(e.restSeconds, inInclusiveRange(30, 75));
          expect(e.secondsPerSet != null || e.repetitions != null, isTrue);
        }
        expect(
          plan.caloriesBurned,
          WorkoutCalories.forExercises(
            level: level,
            goal: user.fitnessGoal,
            exercises: plan.exercises.map((e) => e.name),
            bodyWeightKg: user.weight,
          ),
        );
      }
      final lowImpact = additionalRecommendedWorkouts(user).last;
      expect(lowImpact.exercises.map((e) => e.name), [
        'Bodyweight Squats',
        'Wall Push Ups',
        'Glute Bridges',
        'Dead Bug',
        'Gentle Standing March',
      ]);
      expect(
        lowImpact.exercises
            .take(4)
            .every((e) => e.setCount == 2 && e.restSeconds == 30),
        isTrue,
      );
      expect(lowImpact.exercises.last.secondsPerSet, 60);
      expect(lowImpact.exercises.last.setCount, 1);
    }
  });

  test(
    'discovery never adds routines to the unchanged automatic weekly rotation',
    () {
      for (final level in ['Beginner', 'Intermediate', 'Advanced']) {
        for (final goal in [
          'Lose Weight',
          'Build Muscle',
          'Gain Weight',
          'Maintain Weight',
        ]) {
          final user = profile(level, goal, 30);
          final expected = {
            ...WorkoutPlan.alternativesForUser(user)
                .map(workoutChecklistPlanId),
            workoutChecklistPlanId(WorkoutPlan.forUser(user)),
          };
          for (final days in [
            {0, 2, 4, 6},
            {0, 1, 2, 3, 4, 5, 6},
          ]) {
            final before = WorkoutScheduling.week(
              user: user,
              workoutDays: days,
              date: DateTime(2026, 11, 29),
            );
            recommendedWorkoutSelections(user);
            final after = WorkoutScheduling.week(
              user: user,
              workoutDays: days,
              date: DateTime(2026, 11, 29),
            );
            for (var i = 0; i < 7; i++) {
              expect(after[i].date, before[i].date);
              expect(after[i].isWorkout, before[i].isWorkout);
              expect(
                after[i].plan == null
                    ? null
                    : workoutChecklistPlanId(after[i].plan!),
                before[i].plan == null
                    ? null
                    : workoutChecklistPlanId(before[i].plan!),
              );
              if (after[i].plan case final plan?) {
                expect(expected, contains(workoutChecklistPlanId(plan)));
                expect(newRoutineNames, isNot(contains(plan.title)));
              }
            }
          }
        }
      }
    },
  );

  test('short time preferences do not truncate explicit routines or fabricate legacy time-fit results', () {
    final user = profile('Beginner', 'Lose Weight', 1);
    final extras = additionalRecommendedWorkouts(user);
    expect(extras, hasLength(7));
    expect(extras.every((p) => !p.fitsTimeBudget), isTrue);
    expect(extras.every((p) => p.minimumMinutes == p.durationMinutes), isTrue);
    expect(WorkoutPlan.forUser(user).exercises, isEmpty);
    expect(WorkoutPlan.alternativesForUser(user), isEmpty);
    expect(
      additionalRecommendedWorkouts(profile('Unknown', 'Lose Weight', 30)),
      isEmpty,
    );
  });
}
