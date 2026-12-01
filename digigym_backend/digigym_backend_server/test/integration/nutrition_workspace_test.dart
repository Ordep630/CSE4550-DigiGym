import 'package:serverpod/serverpod.dart';
import 'package:digigym_backend_server/src/generated/protocol.dart';
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

FoodPortion chicken({double quantity = 150}) => FoodPortion(
  quantity: quantity,
  unit: 'g',
  referenceQuantity: 100,
  referenceUnit: 'g',
  referenceCalories: 200,
  referenceProtein: 30,
  referenceCarbs: 0,
  referenceFat: 5,
  sourceType: 'custom',
);

void main() {
  withServerpod('Nutrition workspace', (builder, endpoints) {
    Future<dynamic> account() async {
      final row = await AuthUser.db.insertRow(
        builder.build(),
        AuthUser(scopeNames: {'user'}),
      );
      return builder.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          row.id!.toString(),
          {Scope('user')},
        ),
      );
    }

    final date = DateTime.utc(2026, 11, 20, 12);

    test('new nutrition and plan methods require authentication', () async {
      for (final call in <Future<dynamic> Function()>[
        () => endpoints.foodSearch.search(builder, 'chicken'),
        () => endpoints.foodEntry.recentFoods(builder),
        () => endpoints.mealPlan.listPlans(builder),
        () => endpoints.mealPlan.createPlan(builder, 'Plan'),
        () => endpoints.mealPlan.renamePlan(builder, 1, 'Renamed'),
        () => endpoints.mealPlan.deletePlan(builder, 1),
        () => endpoints.mealPlan.duplicatePlan(builder, 1, 'Copy'),
        () => endpoints.mealPlan.items(builder, 1),
        () => endpoints.mealPlan.addItem(
          builder,
          1,
          1,
          'Lunch',
          'Chicken',
          chicken(),
        ),
        () => endpoints.mealPlan.updateItem(
          builder,
          1,
          1,
          'Lunch',
          'Chicken',
          chicken(),
        ),
        () => endpoints.mealPlan.deleteItem(builder, 1),
        () => endpoints.mealPlan.logItem(builder, 1, date, 'log-test'),
      ]) {
        await expectLater(
          call(),
          throwsA(isA<ServerpodUnauthenticatedException>()),
        );
      }
    });

    test(
      'legacy food remains readable with genuinely unknown macros',
      () async {
        final owner = await account();
        final row = await endpoints.foodEntry.addFoodEntry(
          owner,
          'Legacy meal',
          250,
          date,
        );
        expect(row.portion, isNull);
        expect(row.proteinGrams, isNull);
        expect(row.carbohydrateGrams, isNull);
        expect(row.fatGrams, isNull);
        final edited = await endpoints.foodEntry.updateFoodEntry(
          owner,
          row.id!,
          'Renamed',
          260,
          date,
        );
        expect(edited!.calories, 260);
        expect(edited.portion, isNull);
      },
    );

    test(
      'snapshot totals persist and old partial edits cannot corrupt portions',
      () async {
        final owner = await account();
        final row = await endpoints.foodEntry.addFoodEntry(
          owner,
          'Chicken',
          300,
          date,
          portion: chicken(),
          mealCategory: 'Lunch',
          requestId: 'snapshot',
        );
        expect(row.proteinGrams, 45);
        expect(row.carbohydrateGrams, 0);
        expect(row.fatGrams, 7.5);
        final renamed = await endpoints.foodEntry.updateFoodEntry(
          owner,
          row.id!,
          'Chicken breast',
          300,
          date,
        );
        expect(renamed!.portion!.referenceCalories, 200);
        expect(renamed.mealCategory, 'Lunch');
        expect(renamed.proteinGrams, 45);
        await expectLater(
          endpoints.foodEntry.updateFoodEntry(
            owner,
            row.id!,
            'Incomplete edit',
            300,
            date,
            portion: chicken().copyWith(referenceProtein: null),
          ),
          throwsArgumentError,
        );
        await expectLater(
          endpoints.foodEntry.updateFoodEntry(
            owner,
            row.id!,
            'Bad edit',
            400,
            date,
          ),
          throwsArgumentError,
        );
        final changed = await endpoints.foodEntry.updateFoodEntry(
          owner,
          row.id!,
          'Chicken',
          400,
          date,
          portion: chicken(quantity: 200),
          mealCategory: 'Dinner',
        );
        expect(changed!.proteinGrams, 60);
        expect(changed.mealCategory, 'Dinner');
        expect(changed.portion!.referenceCalories, 200);
      },
    );

    test(
      'retry keys deduplicate by owner without overwriting a snapshot',
      () async {
        final owner = await account();
        final other = await account();
        Future<FoodEntry> save(dynamic user, {String name = 'Chicken'}) =>
            endpoints.foodEntry.addFoodEntry(
              user,
              name,
              300,
              date,
              portion: chicken(),
              mealCategory: 'Lunch',
              requestId: 'same-request',
            );
        final first = await save(owner);
        expect((await save(owner)).id, first.id);
        await expectLater(save(owner, name: 'Different'), throwsArgumentError);
        expect((await save(other)).id, isNot(first.id));
        expect(
          (await endpoints.foodEntry.recentFoods(owner)).single.name,
          'Chicken',
        );
      },
    );

    test(
      'invalid portions, category and calorie mismatches are rejected',
      () async {
        final owner = await account();
        await expectLater(
          endpoints.foodEntry.addFoodEntry(
            owner,
            'Meal',
            300,
            date,
            portion: chicken(quantity: 0),
          ),
          throwsArgumentError,
        );
        await expectLater(
          endpoints.foodEntry.addFoodEntry(
            owner,
            'Meal',
            301,
            date,
            portion: chicken(),
          ),
          throwsArgumentError,
        );
        await expectLater(
          endpoints.foodEntry.addFoodEntry(
            owner,
            'Meal',
            300,
            date,
            portion: chicken().copyWith(referenceProtein: -1),
          ),
          throwsArgumentError,
        );
        await expectLater(
          endpoints.foodEntry.addFoodEntry(
            owner,
            'Meal',
            300,
            date,
            portion: chicken(),
            mealCategory: 'Invalid',
          ),
          throwsArgumentError,
        );
        await expectLater(
          endpoints.foodEntry.addFoodEntry(
            owner,
            'Meal',
            300,
            date,
            portion: chicken().copyWith(unit: 'cup'),
          ),
          throwsArgumentError,
        );
        await expectLater(
          endpoints.foodEntry.addFoodEntry(owner, 'Meal', 100001, date),
          throwsArgumentError,
        );
      },
    );

    test(
      'weekly plan CRUD, duplication and logging remain separate from consumption',
      () async {
        final owner = await account();
        final plan = await endpoints.mealPlan.createPlan(owner, 'My week');
        final item = await endpoints.mealPlan.addItem(
          owner,
          plan.id!,
          1,
          'Lunch',
          'Chicken',
          chicken(),
        );
        expect(await endpoints.foodEntry.recentFoods(owner), isEmpty);
        final edited = await endpoints.mealPlan.updateItem(
          owner,
          item.id!,
          7,
          'Dinner',
          'Chicken dinner',
          chicken(quantity: 200),
        );
        expect(edited.dayOfWeek, 7);
        expect(
          (await endpoints.mealPlan.renamePlan(
            owner,
            plan.id!,
            'Weekly meals',
          )).name,
          'Weekly meals',
        );
        final copy = await endpoints.mealPlan.duplicatePlan(
          owner,
          plan.id!,
          'Weekly meals copy',
        );
        final copied = (await endpoints.mealPlan.items(owner, copy.id!)).single;
        expect(copied.portion.quantity, 200);
        expect(copied.id, isNot(item.id));
        final logged = await endpoints.mealPlan.logItem(
          owner,
          item.id!,
          date,
          'planned-log',
        );
        expect(logged.calories, 400);
        expect(logged.proteinGrams, 60);
        expect(logged.portion!.sourceType, 'plan');
        expect(
          (await endpoints.mealPlan.logItem(
            owner,
            item.id!,
            date,
            'planned-log',
          )).id,
          logged.id,
        );
        await endpoints.mealPlan.deletePlan(owner, plan.id!);
        expect(
          (await endpoints.foodEntry.recentFoods(owner)).single.id,
          logged.id,
        );
        await endpoints.mealPlan.deleteItem(owner, copied.id!);
        expect(await endpoints.mealPlan.items(owner, copy.id!), isEmpty);
      },
    );

    test('every plan and item operation rejects another account', () async {
      final owner = await account();
      final other = await account();
      final plan = await endpoints.mealPlan.createPlan(owner, 'Private');
      final item = await endpoints.mealPlan.addItem(
        owner,
        plan.id!,
        1,
        'Lunch',
        'Chicken',
        chicken(),
      );
      expect(await endpoints.mealPlan.listPlans(other), isEmpty);
      for (final call in <Future<dynamic> Function()>[
        () => endpoints.mealPlan.items(other, plan.id!),
        () => endpoints.mealPlan.renamePlan(other, plan.id!, 'Changed'),
        () => endpoints.mealPlan.deletePlan(other, plan.id!),
        () => endpoints.mealPlan.duplicatePlan(other, plan.id!, 'Copy'),
        () => endpoints.mealPlan.addItem(
          other,
          plan.id!,
          1,
          'Lunch',
          'Chicken',
          chicken(),
        ),
        () => endpoints.mealPlan.updateItem(
          other,
          item.id!,
          2,
          'Dinner',
          'Changed',
          chicken(),
        ),
        () => endpoints.mealPlan.deleteItem(other, item.id!),
        () => endpoints.mealPlan.logItem(other, item.id!, date, 'forbidden'),
      ]) {
        await expectLater(call(), throwsStateError);
      }
      expect(
        (await endpoints.mealPlan.items(owner, plan.id!)).single.name,
        'Chicken',
      );
      expect(await endpoints.foodEntry.recentFoods(other), isEmpty);
    });

    test('plan validation rejects missing names and invalid days', () async {
      final owner = await account();
      await expectLater(
        endpoints.mealPlan.createPlan(owner, ' '),
        throwsArgumentError,
      );
      final plan = await endpoints.mealPlan.createPlan(owner, 'Plan');
      for (final day in [0, 8]) {
        await expectLater(
          endpoints.mealPlan.addItem(
            owner,
            plan.id!,
            day,
            'Lunch',
            'Meal',
            chicken(),
          ),
          throwsArgumentError,
        );
      }
    });
  });
}
