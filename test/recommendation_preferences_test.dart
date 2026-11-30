import 'dart:convert';

import 'package:digigym/services/recommendation_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_schedule_storage.dart';

const accountA = '11111111-1111-4111-8111-111111111111';
const accountB = '22222222-2222-4222-8222-222222222222';

void main() {
  test(
    'defaults, independent switches, reopening and account isolation',
    () async {
      final storage = MemoryScheduleStorage()
        ..values['other-settings'] = 'kept';
      final a = RecommendationPreferences(
        accountId: accountA,
        storage: storage,
      );
      await a.initialize();
      expect(a.ready, isTrue);
      expect(a.showWorkouts, isTrue);
      expect(a.showMeals, isTrue);
      expect(storage.writes, 0);
      expect(await a.setShowWorkouts(false), isTrue);
      expect(a.showMeals, isTrue);
      final key = a.storageKey;
      a.dispose();
      final reopened = RecommendationPreferences(
        accountId: accountA,
        storage: storage,
      );
      addTearDown(reopened.dispose);
      await reopened.initialize();
      expect(reopened.showWorkouts, isFalse);
      expect(reopened.showMeals, isTrue);
      expect(await reopened.setShowMeals(false), isTrue);
      expect(reopened.showWorkouts, isFalse);
      final b = RecommendationPreferences(
        accountId: accountB,
        storage: storage,
      );
      addTearDown(b.dispose);
      await b.initialize();
      expect(b.showWorkouts, isTrue);
      expect(b.showMeals, isTrue);
      expect(b.storageKey, isNot(key));
      expect(jsonDecode(storage.values[key]!), {
        'version': 1,
        'workouts': false,
        'meals': false,
      });
      expect(storage.values['other-settings'], 'kept');
      storage.values[b.storageKey] = jsonEncode({
        'version': 1,
        'workouts': false,
      });
      await b.retryLoading();
      expect(b.showWorkouts, isFalse);
      expect(b.showMeals, isTrue);
    },
  );

  test('serialized changes retain both independent values', () async {
    final storage = MemoryScheduleStorage();
    final p = RecommendationPreferences(accountId: accountA, storage: storage);
    addTearDown(p.dispose);
    await p.initialize();
    expect(
      await Future.wait([p.setShowWorkouts(false), p.setShowMeals(false)]),
      [true, true],
    );
    expect(p.showWorkouts, isFalse);
    expect(p.showMeals, isFalse);
    expect(jsonDecode(storage.values[p.storageKey]!), {
      'version': 1,
      'workouts': false,
      'meals': false,
    });
  });

  test('failed writes preserve visible settings and permit retry', () async {
    final storage = MemoryScheduleStorage();
    final p = RecommendationPreferences(accountId: accountA, storage: storage);
    addTearDown(p.dispose);
    await p.initialize();
    storage.writeError = StateError('test write failure');
    expect(await p.setShowMeals(false), isFalse);
    expect(p.showMeals, isTrue);
    expect(p.showWorkouts, isTrue);
    expect(p.busy, isFalse);
    expect(p.error, isNotNull);
    storage.writeError = null;
    expect(await p.setShowMeals(false), isTrue);
    expect(p.showMeals, isFalse);
    expect(p.showWorkouts, isTrue);
    expect(p.error, isNull);
  });

  test(
    'unreadable settings cannot overwrite saved values and can recover',
    () async {
      final storage = MemoryScheduleStorage();
      final p = RecommendationPreferences(
        accountId: accountA,
        storage: storage,
      );
      addTearDown(p.dispose);
      storage.values[p.storageKey] = 'unreadable';
      await p.initialize();
      expect(p.ready, isFalse);
      expect(await p.setShowWorkouts(false), isFalse);
      expect(storage.writes, 0);
      expect(storage.values[p.storageKey], 'unreadable');
      storage.values[p.storageKey] = jsonEncode({
        'version': 1,
        'workouts': false,
        'meals': true,
      });
      await p.retryLoading();
      expect(p.ready, isTrue);
      expect(p.showWorkouts, isFalse);
      expect(p.showMeals, isTrue);
      expect(p.error, isNull);
    },
  );
}
