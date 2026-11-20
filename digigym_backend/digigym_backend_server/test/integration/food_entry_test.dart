import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Food entry data test', (sessionBuilder, endpoints) {
    Future<dynamic> authenticatedSession() async {
      final session = sessionBuilder.build();

      final authUser = await AuthUser.db.insertRow(
        session,
        AuthUser(scopeNames: {'user'}),
      );

      return sessionBuilder.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          authUser.id!.toString(),
          {Scope('user')},
        ),
      );
    }

    test('all food operations require authentication', () async {
      final day = DateTime.utc(2026, 11, 19);
      final rejected = throwsA(isA<ServerpodUnauthenticatedException>());
      await expectLater(
        endpoints.foodEntry.addFoodEntry(sessionBuilder, 'Meal', 100, day),
        rejected,
      );
      await expectLater(
        endpoints.foodEntry.findFoodEntries(sessionBuilder, day),
        rejected,
      );
      await expectLater(
        endpoints.foodEntry.findFoodEntries(
          sessionBuilder,
          day,
          endExclusive: day.add(const Duration(days: 1)),
        ),
        rejected,
      );
      await expectLater(
        endpoints.foodEntry.updateFoodEntry(
          sessionBuilder,
          1,
          'Meal',
          100,
          day,
        ),
        rejected,
      );
      await expectLater(
        endpoints.foodEntry.deleteFoodEntry(sessionBuilder, 1),
        rejected,
      );
    });

    test('adds a food entry', () async {
      final session = await authenticatedSession();

      final entry = await endpoints.foodEntry.addFoodEntry(
        session,
        'Breakfast',
        400,
        DateTime.utc(2026, 11, 19, 8),
      );

      expect(entry.name, 'Breakfast');
      expect(entry.calories, 400);
    });

    test('finds food entries for a day', () async {
      final session = await authenticatedSession();
      final day = DateTime.utc(2026, 11, 19, 8);

      await endpoints.foodEntry.addFoodEntry(
        session,
        'Breakfast',
        400,
        day,
      );

      final entries = await endpoints.foodEntry.findFoodEntries(
        session,
        day,
      );

      expect(entries, hasLength(1));
      expect(entries.first.calories, 400);
    });

    test('updates a food entry', () async {
      final session = await authenticatedSession();

      final entry = await endpoints.foodEntry.addFoodEntry(
        session,
        'Breakfast',
        200,
        DateTime.utc(2026, 11, 19, 8, 30),
      );

      final updated = await endpoints.foodEntry.updateFoodEntry(
        session,
        entry.id!,
        'Breakfast',
        200,
        entry.consumedAt,
      );

      expect(updated?.calories, 200);
    });

    test(
      'legacy requests without an end retain their UTC-day behavior',
      () async {
        final session = await authenticatedSession();
        final lateLocal = DateTime.parse('2026-11-19T23:30:00-08:00');
        await endpoints.foodEntry.addFoodEntry(
          session,
          'Late meal',
          300,
          lateLocal,
        );
        expect(
          await endpoints.foodEntry.findFoodEntries(
            session,
            DateTime.utc(2026, 11, 19),
          ),
          isEmpty,
        );
        expect(
          await endpoints.foodEntry.findFoodEntries(
            session,
            DateTime.utc(2026, 11, 20),
          ),
          hasLength(1),
        );
      },
    );

    for (final (name, startText, endText) in [
      (
        'negative offset includes a late meal after UTC midnight',
        '2026-11-19T00:00:00-08:00',
        '2026-11-20T00:00:00-08:00',
      ),
      (
        'positive fractional offset includes the preceding UTC evening',
        '2026-11-20T00:00:00+05:45',
        '2026-11-21T00:00:00+05:45',
      ),
      (
        'UTC plus fourteen has the correct local date',
        '2026-11-20T00:00:00+14:00',
        '2026-11-21T00:00:00+14:00',
      ),
      (
        'spring-forward day is 23 hours',
        '2026-03-08T00:00:00-08:00',
        '2026-03-09T00:00:00-07:00',
      ),
      (
        'fall-back day is 25 hours',
        '2026-11-01T00:00:00-07:00',
        '2026-11-02T00:00:00-08:00',
      ),
      (
        'half-hour spring-forward day is 23.5 hours',
        '2026-10-04T00:00:00+10:30',
        '2026-10-05T00:00:00+11:00',
      ),
      (
        'half-hour fall-back day is 24.5 hours',
        '2026-04-05T00:00:00+11:00',
        '2026-04-06T00:00:00+10:30',
      ),
    ]) {
      test('local-day range: $name', () async {
        final session = await authenticatedSession();
        final start = DateTime.parse(startText);
        final end = DateTime.parse(endText);
        // Insert out of order to verify ordering as well as both exact edges.
        for (final (label, at) in [
          ('Next day', end),
          ('Last instant', end.subtract(const Duration(microseconds: 1))),
          ('Previous day', start.subtract(const Duration(microseconds: 1))),
          ('First instant', start),
        ]) {
          await endpoints.foodEntry.addFoodEntry(session, label, 100, at);
        }
        final entries = await endpoints.foodEntry.findFoodEntries(
          session,
          start,
          endExclusive: end,
        );
        expect(entries.map((row) => row.name), [
          'First instant',
          'Last instant',
        ]);
      });
    }

    test(
      'both repeated fall-back hours appear on the same local day',
      () async {
        final session = await authenticatedSession();
        for (final offset in ['-07:00', '-08:00']) {
          await endpoints.foodEntry.addFoodEntry(
            session,
            'Repeated hour $offset',
            100,
            DateTime.parse('2026-11-01T01:30:00$offset'),
          );
        }
        final entries = await endpoints.foodEntry.findFoodEntries(
          session,
          DateTime.parse('2026-11-01T00:00:00-07:00'),
          endExclusive: DateTime.parse('2026-11-02T00:00:00-08:00'),
        );
        expect(entries.map((row) => row.name), [
          'Repeated hour -07:00',
          'Repeated hour -08:00',
        ]);
      },
    );

    test('adjacent local days do not duplicate a midnight entry', () async {
      final session = await authenticatedSession();
      final start = DateTime.parse('2026-03-08T00:00:00-08:00');
      final midnight = DateTime.parse('2026-03-09T00:00:00-07:00');
      final nextEnd = DateTime.parse('2026-03-10T00:00:00-07:00');
      await endpoints.foodEntry.addFoodEntry(
        session,
        'Midnight',
        100,
        midnight,
      );
      expect(
        await endpoints.foodEntry.findFoodEntries(
          session,
          start,
          endExclusive: midnight,
        ),
        isEmpty,
      );
      expect(
        await endpoints.foodEntry.findFoodEntries(
          session,
          midnight,
          endExclusive: nextEnd,
        ),
        hasLength(1),
      );
    });

    test('editing consumedAt moves a meal to the correct local day', () async {
      final session = await authenticatedSession();
      final start = DateTime.parse('2026-11-19T00:00:00-08:00');
      final midnight = DateTime.parse('2026-11-20T00:00:00-08:00');
      final entry = await endpoints.foodEntry.addFoodEntry(
        session,
        'Late meal',
        300,
        midnight.subtract(const Duration(minutes: 1)),
      );
      expect(
        await endpoints.foodEntry.findFoodEntries(
          session,
          start,
          endExclusive: midnight,
        ),
        hasLength(1),
      );
      final updated = await endpoints.foodEntry.updateFoodEntry(
        session,
        entry.id!,
        'Corrected meal',
        350,
        midnight,
      );
      expect(updated?.consumedAt, midnight);
      expect(updated?.calories, 350);
      expect(
        await endpoints.foodEntry.findFoodEntries(
          session,
          start,
          endExclusive: midnight,
        ),
        isEmpty,
      );
      expect(
        (await endpoints.foodEntry.findFoodEntries(
          session,
          midnight,
          endExclusive: DateTime.parse('2026-11-21T00:00:00-08:00'),
        )).single.id,
        entry.id,
      );
    });

    test('empty and reversed explicit ranges are rejected', () async {
      final session = await authenticatedSession();
      final start = DateTime.utc(2026, 11, 19, 8);
      for (final end in [start, start.subtract(const Duration(seconds: 1))]) {
        await expectLater(
          endpoints.foodEntry.findFoodEntries(
            session,
            start,
            endExclusive: end,
          ),
          throwsArgumentError,
        );
      }
    });

    test('another account cannot read, update or delete an entry', () async {
      final owner = await authenticatedSession();
      final other = await authenticatedSession();
      final day = DateTime.utc(2026, 11, 19);
      final entry = await endpoints.foodEntry.addFoodEntry(
        owner,
        'Private meal',
        400,
        day,
      );
      expect(await endpoints.foodEntry.findFoodEntries(other, day), isEmpty);
      expect(
        await endpoints.foodEntry.findFoodEntries(
          other,
          day,
          endExclusive: day.add(const Duration(days: 1)),
        ),
        isEmpty,
      );
      expect(
        await endpoints.foodEntry.updateFoodEntry(
          other,
          entry.id!,
          'Changed',
          1,
          day,
        ),
        isNull,
      );
      expect(
        await endpoints.foodEntry.deleteFoodEntry(other, entry.id!),
        isFalse,
      );
      expect(
        await endpoints.foodEntry.findFoodEntries(owner, day),
        hasLength(1),
      );
      expect(
        (await endpoints.foodEntry.findFoodEntries(
          owner,
          day,
          endExclusive: day.add(const Duration(days: 1)),
        )).single.name,
        'Private meal',
      );
    });

    test('invalid names and negative calories are rejected', () async {
      final session = await authenticatedSession();
      final day = DateTime.utc(2026, 11, 19);
      await expectLater(
        endpoints.foodEntry.addFoodEntry(session, ' ', 100, day),
        throwsArgumentError,
      );
      await expectLater(
        endpoints.foodEntry.addFoodEntry(session, 'Meal', -1, day),
        throwsArgumentError,
      );
    });

    test('deletes a food entry', () async {
      final session = await authenticatedSession();

      final entry = await endpoints.foodEntry.addFoodEntry(
        session,
        'Breakfast',
        400,
        DateTime.utc(2026, 11, 19, 8, 30),
      );

      await endpoints.foodEntry.deleteFoodEntry(
        session,
        entry.id!,
      );

      final entries = await endpoints.foodEntry.findFoodEntries(
        session,
        DateTime.utc(2026, 11, 19, 8, 30),
      );

      expect(entries, isEmpty);
    });
  });
}
