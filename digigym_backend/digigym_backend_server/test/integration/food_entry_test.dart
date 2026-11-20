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
      'UTC day grouping remains explicit across a local midnight boundary',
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
