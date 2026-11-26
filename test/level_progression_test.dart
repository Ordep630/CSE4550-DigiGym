import 'package:digigym/models/user_profile.dart';
import 'package:digigym/utils/measurement_units.dart';
import 'package:digigym/widgets/level_up_recommendation_card.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_schedule_storage.dart';

UserProfile user({
  String level = 'Beginner',
  String goal = 'Lose Weight',
  double pounds = 150,
}) => UserProfile(
  name: 'Test User',
  email: 'test@example.com',
  weight: pounds * MeasurementUnits.kilogramsPerPound,
  fitnessLevel: level,
  fitnessGoal: goal,
);

void main() {
  group('LevelProgression.requiredWorkoutDays', () {
    // goal, level -> (min weeks, max weeks)
    final table = {
      ('Lose Weight', 'Beginner'): (8, 12),
      ('Lose Weight', 'Intermediate'): (10, 14),
      ('Maintain Weight', 'Beginner'): (8, 12),
      ('Maintain Weight', 'Intermediate'): (10, 14),
      ('Build Muscle', 'Beginner'): (8, 12),
      ('Build Muscle', 'Intermediate'): (12, 16),
      ('Gain Weight', 'Beginner'): (8, 12),
      ('Gain Weight', 'Intermediate'): (12, 16),
    };

    for (final entry in table.entries) {
      final (goal, level) = entry.key;
      final (min, max) = entry.value;

      test('$goal at $level: weeks x 7 days, scaled by weight', () {
        int? days(double pounds) => LevelProgression.requiredWorkoutDays(
          user(level: level, goal: goal, pounds: pounds),
        );
        expect(days(150), min * 7);
        expect(days(100), min * 7, reason: 'below 150 lb uses the minimum');
        expect(days(225), ((min + max) / 2 * 7).round());
        expect(days(300), max * 7);
        expect(days(400), max * 7, reason: '300 lb or more uses the maximum');
      });
    }

    test('longer for heavier users, never shorter', () {
      final days = [
        for (final pounds in [120, 150, 180, 210, 240, 270, 300, 350, 400])
          LevelProgression.requiredWorkoutDays(user(pounds: pounds.toDouble()))!,
      ];
      for (var i = 1; i < days.length; i++) {
        expect(days[i], greaterThanOrEqualTo(days[i - 1]));
      }
    });

    test('Advanced users and unknown goals get no recommendation', () {
      expect(
        LevelProgression.requiredWorkoutDays(user(level: 'Advanced')),
        isNull,
      );
      expect(
        LevelProgression.requiredWorkoutDays(user(goal: 'Something Else')),
        isNull,
      );
    });

    test('next level moves up one step at a time', () {
      expect(LevelProgression.nextLevel('Beginner'), 'Intermediate');
      expect(LevelProgression.nextLevel('Intermediate'), 'Advanced');
      expect(LevelProgression.nextLevel('Advanced'), isNull);
    });
  });

  group('LevelProgressController', () {
    late MemoryScheduleStorage storage;

    setUp(() => storage = MemoryScheduleStorage());

    Future<LevelProgressController> open(String level) async {
      final controller = LevelProgressController(
        accountKey: 'account',
        storage: storage,
      );
      addTearDown(controller.dispose);
      await controller.initialize(level);
      return controller;
    }

    test('counts at most one completion per calendar day', () async {
      final controller = await open('Beginner');

      await controller.recordCompletion(DateTime(2026, 1, 1, 9));
      await controller.recordCompletion(DateTime(2026, 1, 1, 21));
      expect(controller.record!.count, 1);

      await controller.recordCompletion(DateTime(2026, 1, 2, 8));
      expect(controller.record!.count, 2);
    });

    test('appears only once the required number of days is reached', () async {
      final controller = await open('Beginner');
      final profile = user(); // Lose Weight, Beginner, 150 lb -> 8 x 7 = 56

      for (var i = 0; i < 55; i++) {
        await controller.recordCompletion(DateTime(2026, 1, 1 + i, 12));
      }
      expect(controller.record!.count, 55);
      expect(controller.isDue(profile), isFalse);

      await controller.recordCompletion(DateTime(2026, 1, 1 + 55, 12));
      expect(controller.isDue(profile), isTrue);
    });

    test('a heavier user needs more days than a lighter one', () async {
      final controller = await open('Beginner');
      for (var i = 0; i < 56; i++) {
        await controller.recordCompletion(DateTime(2026, 1, 1 + i, 12));
      }
      expect(controller.isDue(user(pounds: 150)), isTrue);
      expect(controller.isDue(user(pounds: 300)), isFalse); // needs 84
    });

    test('progress survives closing the app', () async {
      final first = await open('Beginner');
      await first.recordCompletion(DateTime(2026, 1, 1, 12));
      await first.recordCompletion(DateTime(2026, 1, 2, 12));

      final second = await open('Beginner');
      expect(second.record!.count, 2);
      // The same day cannot be counted again after a restart.
      await second.recordCompletion(DateTime(2026, 1, 2, 18));
      expect(second.record!.count, 2);
    });

    test('Dismiss hides it for this session only', () async {
      final controller = await open('Beginner');
      for (var i = 0; i < 56; i++) {
        await controller.recordCompletion(DateTime(2026, 1, 1 + i, 12));
      }
      expect(controller.isDue(user()), isTrue);

      controller.dismissForSession();
      expect(controller.isDue(user()), isFalse);

      final nextLogin = await open('Beginner');
      expect(nextLogin.isDue(user()), isTrue);
    });

    test("Don't show again lasts until the level changes", () async {
      final controller = await open('Beginner');
      for (var i = 0; i < 56; i++) {
        await controller.recordCompletion(DateTime(2026, 1, 1 + i, 12));
      }
      await controller.hideUntilLevelChanges();
      expect(controller.isDue(user()), isFalse);

      final nextLogin = await open('Beginner');
      expect(nextLogin.isDue(user()), isFalse);
      expect(nextLogin.record!.hidden, isTrue);

      // The user changes their level in preferences.
      await nextLogin.syncLevel('Intermediate');
      expect(nextLogin.record!.level, 'Intermediate');
      expect(nextLogin.record!.hidden, isFalse);
      expect(nextLogin.record!.count, 0);
    });

    test('a level changed while the app was closed starts a new count', () async {
      final before = await open('Beginner');
      await before.recordCompletion(DateTime(2026, 1, 1, 12));
      await before.recordCompletion(DateTime(2026, 1, 2, 12));

      final after = await open('Intermediate');
      expect(after.record!.level, 'Intermediate');
      expect(after.record!.count, 0);
    });

    test('level up resets the count and brings back dismissed offers', () async {
      final controller = await open('Beginner');
      await controller.recordCompletion(DateTime(2026, 1, 1, 12));
      controller.dismissForSession();

      await controller.resetForLevel('Intermediate');
      expect(controller.record!.level, 'Intermediate');
      expect(controller.record!.count, 0);

      for (var i = 0; i < 70; i++) {
        await controller.recordCompletion(DateTime(2026, 2, 1 + i, 12));
      }
      // Lose Weight, Intermediate, 150 lb -> 10 x 7 = 70.
      expect(controller.isDue(user(level: 'Intermediate')), isTrue);
    });

    test('syncLevel with an unchanged level keeps the count', () async {
      final controller = await open('Beginner');
      await controller.recordCompletion(DateTime(2026, 1, 1, 12));
      await controller.syncLevel('Beginner');
      expect(controller.record!.count, 1);
    });

    test('unavailable storage hides the offer and never throws', () async {
      storage.readError = StateError('storage unavailable');
      final controller = await open('Beginner');

      expect(controller.record, isNull);
      await controller.recordCompletion(DateTime(2026, 1, 1, 12));
      expect(controller.isDue(user()), isFalse);
    });

    test('Advanced users are never offered a level up', () async {
      final controller = await open('Advanced');
      for (var i = 0; i < 200; i++) {
        await controller.recordCompletion(DateTime(2026, 1, 1 + i, 12));
      }
      expect(controller.isDue(user(level: 'Advanced')), isFalse);
    });
  });
}
