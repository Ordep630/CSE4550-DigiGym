import 'dart:convert';
import 'package:serverpod/serverpod.dart';

import 'package:digigym_backend_server/src/generated/protocol.dart';
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';
import 'package:test/test.dart';

import '../support/disposable_workout_server.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  final isolated = DisposableWorkoutServer();
  withServerpod(
    'Account document persistence',
    (builder, endpoints) {
      Future<TestSessionBuilder> account() async {
        final session = builder.build();
        addTearDown(session.close);
        final user = await AuthUser.db.insertRow(
          session,
          AuthUser(scopeNames: {}),
        );
        return builder.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            user.id!.toString(),
            {},
          ),
        );
      }

      UuidValue owner(TestSessionBuilder user) =>
          UuidValue.fromString(user.build().authenticated!.userIdentifier);
      String workouts(String name) => jsonEncode({
        'version': 1,
        'activePlanId': 'stable-plan',
        'plans': [
          {'id': 'stable-plan', 'name': name, 'days': []},
        ],
      });

      test(
        'authentication and account-switch assertions protect every document',
        () async {
          final a = await account(), b = await account();
          await expectLater(
            endpoints.accountData.read(builder, 'groceries', owner(a)),
            throwsA(isA<ServerpodUnauthenticatedException>()),
          );
          final saved = await endpoints.accountData.write(
            a,
            'workout-plans',
            workouts('Owner plan'),
            0,
            UuidValue.fromString(const Uuid().v4()),
            owner(a),
          );
          expect(saved.document!.authUserId, owner(a));
          expect(
            await endpoints.accountData.read(b, 'workout-plans', owner(b)),
            isNull,
          );
          await expectLater(
            endpoints.accountData.write(
              b,
              'workout-plans',
              workouts('Attack'),
              1,
              UuidValue.fromString(const Uuid().v4()),
              owner(a),
            ),
            throwsStateError,
          );
          expect(
            (await endpoints.accountData.read(
              a,
              'workout-plans',
              owner(a),
            ))!.payload,
            workouts('Owner plan'),
          );
        },
      );

      test(
        'durable retries, edits, deletion snapshots and stale revisions',
        () async {
          final a = await account(), id = owner(a);
          final op = UuidValue.fromString(const Uuid().v4());
          final first = await endpoints.accountData.write(
            a,
            'workout-plans',
            workouts('First'),
            0,
            op,
            id,
          );
          final replay = await endpoints.accountData.write(
            a,
            'workout-plans',
            workouts('First'),
            0,
            op,
            id,
          );
          expect(replay.replayed, isTrue);
          expect(replay.mutationRevision, first.mutationRevision);
          final changed = await endpoints.accountData.write(
            a,
            'workout-plans',
            workouts('Edited'),
            1,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          expect(changed.document!.revision, 2);
          final stale = await endpoints.accountData.write(
            a,
            'workout-plans',
            workouts('Stale'),
            1,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          expect(stale.accepted, isFalse);
          expect(stale.document!.payload, workouts('Edited'));
          await expectLater(
            endpoints.accountData.write(
              a,
              'workout-plans',
              workouts('Different'),
              0,
              op,
              id,
            ),
            throwsArgumentError,
          );
          final empty = jsonEncode({
            'version': 1,
            'activePlanId': null,
            'plans': [],
          });
          await endpoints.accountData.write(
            a,
            'workout-plans',
            empty,
            2,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          expect(
            (await endpoints.accountData.read(a, 'workout-plans', id))!.payload,
            empty,
          );
        },
      );

      test('concurrent first adoption accepts only one writer', () async {
        final a = await account(), id = owner(a);
        final results = await Future.wait([
          for (var i = 0; i < 4; i++)
            endpoints.accountData.write(
              a,
              'workout-plans',
              workouts('Device $i'),
              0,
              UuidValue.fromString(const Uuid().v4()),
              id,
            ),
        ]);
        expect(results.where((r) => r.accepted).length, 1);
        expect(
          (await endpoints.accountData.read(a, 'workout-plans', id))!.revision,
          1,
        );
      });

      test(
        'recipe units, unknown nutrition, active selection and dated overrides survive fresh sessions',
        () async {
          final a = await account(), id = owner(a);
          final recipe = jsonEncode({
            'version': 1,
            'owner': id.toString(),
            'recipes': [
              {
                'id': 'recipe-1',
                'name': 'Exact units',
                'portion': FoodPortion(
                  quantity: 1,
                  unit: 'serving',
                  referenceQuantity: 1,
                  referenceUnit: 'serving',
                  referenceCalories: 420,
                  referenceProtein: null,
                  sourceType: 'custom-recipe',
                  sourceId: 'recipe-1',
                ).toJson(),
                'ingredients': [
                  {
                    'ingredientId': 'rice-cooked',
                    'name': 'Cooked rice',
                    'category': 'pantry',
                    'amount': {'micros': 80000000, 'unit': 'gram'},
                  },
                  {
                    'ingredientId': 'sauce',
                    'name': 'Sauce',
                    'category': 'pantry',
                    'amount': {'micros': 15000000, 'unit': 'milliliter'},
                  },
                ],
              },
            ],
          });
          await endpoints.accountData.write(
            a,
            'meal-recipes',
            recipe,
            0,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          await endpoints.accountData.write(
            a,
            'meal-active',
            '0',
            0,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          final date = '2026-11-30';
          final today = jsonEncode({
            'version': 1,
            'account': id.toString(),
            'day': date,
            'workout': {'title': 'Push Day'},
          });
          await endpoints.accountData.write(
            a,
            'workout-today/$date',
            today,
            0,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          final fresh = builder.copyWith(
            authentication: AuthenticationOverride.authenticationInfo(
              id.toString(),
              {},
            ),
          );
          expect(
            (await endpoints.accountData.read(
              fresh,
              'meal-recipes',
              id,
            ))!.payload,
            recipe,
          );
          expect(
            (await endpoints.accountData.read(
              fresh,
              'meal-active',
              id,
            ))!.payload,
            '0',
          );
          expect(
            (await endpoints.accountData.read(
              fresh,
              'workout-today/$date',
              id,
            ))!.payload,
            today,
          );
          expect(
            await endpoints.accountData.read(
              fresh,
              'workout-today/2026-12-01',
              id,
            ),
            isNull,
          );
        },
      );

      test(
        'meal-plan ingredient snapshots persist, duplicate and retain old-call compatibility',
        () async {
          final a = await account();
          final plan = await endpoints.mealPlan.createPlan(
            a,
            'Cross-device meals',
          );
          final portion = FoodPortion(
            quantity: 2,
            unit: 'serving',
            referenceQuantity: 1,
            referenceUnit: 'serving',
            referenceCalories: 420,
            referenceProtein: null,
            sourceType: 'custom-recipe',
            sourceId: 'original-recipe',
          );
          final snapshot = jsonEncode({
            'version': 1,
            'ingredients': [
              {
                'name': 'Cooked rice',
                'category': 'pantry',
                'amount': {'micros': 80000000, 'unit': 'gram'},
              },
              {
                'name': 'Sauce',
                'category': 'pantry',
                'amount': {'micros': 15000000, 'unit': 'milliliter'},
              },
            ],
          });
          final item = await endpoints.mealPlan.addItem(
            a,
            plan.id!,
            1,
            'Lunch',
            'Recipe',
            portion,
            recipeSnapshot: snapshot,
          );
          final oldEdit = await endpoints.mealPlan.updateItem(
            a,
            item.id!,
            2,
            'Dinner',
            'Renamed',
            portion.copyWith(quantity: 3),
          );
          expect(oldEdit.recipeSnapshot, snapshot);
          final copy = await endpoints.mealPlan.duplicatePlan(
            a,
            plan.id!,
            'Copy',
          );
          expect(
            (await endpoints.mealPlan.items(a, copy.id!)).single.recipeSnapshot,
            snapshot,
          );
          final log = await endpoints.mealPlan.logItem(
            a,
            item.id!,
            DateTime.utc(2026, 11, 30),
            'preserved-plan-log',
          );
          expect(log.calories, 1260);
          expect(log.proteinGrams, isNull);
          expect(
            (await endpoints.mealPlan.logItem(
              a,
              item.id!,
              DateTime.utc(2026, 11, 30),
              'preserved-plan-log',
            )).id,
            log.id,
          );
        },
      );

      test(
        'plan creation, copying and item insertion retry without duplicates',
        () async {
          final a = await account();
          final plan = await endpoints.mealPlan.createPlan(
            a,
            'Retry plan',
            requestId: 'create-once',
          );
          expect(
            (await endpoints.mealPlan.createPlan(
              a,
              'Retry plan',
              requestId: 'create-once',
            )).id,
            plan.id,
          );
          final portion = FoodPortion(
            quantity: 1,
            unit: 'serving',
            referenceQuantity: 1,
            referenceUnit: 'serving',
            referenceCalories: 100,
            sourceType: 'custom',
          );
          final item = await endpoints.mealPlan.addItem(
            a,
            plan.id!,
            1,
            'Lunch',
            'Meal',
            portion,
            requestId: 'item-once',
          );
          expect(
            (await endpoints.mealPlan.addItem(
              a,
              plan.id!,
              1,
              'Lunch',
              'Meal',
              portion,
              requestId: 'item-once',
            )).id,
            item.id,
          );
          expect(await endpoints.mealPlan.items(a, plan.id!), hasLength(1));
          final copy = await endpoints.mealPlan.duplicatePlan(
            a,
            plan.id!,
            'Retry copy',
            requestId: 'copy-once',
          );
          expect(
            (await endpoints.mealPlan.duplicatePlan(
              a,
              plan.id!,
              'Retry copy',
              requestId: 'copy-once',
            )).id,
            copy.id,
          );
          expect(await endpoints.mealPlan.items(a, copy.id!), hasLength(1));
          await expectLater(
            endpoints.mealPlan.addItem(
              a,
              plan.id!,
              1,
              'Lunch',
              'Changed',
              portion,
              requestId: 'item-once',
            ),
            throwsArgumentError,
          );
          await endpoints.mealPlan.deleteItem(a, item.id!);
          await expectLater(
            endpoints.mealPlan.addItem(
              a,
              plan.id!,
              1,
              'Lunch',
              'Meal',
              portion,
              requestId: 'item-once',
            ),
            throwsStateError,
          );
          await endpoints.mealPlan.deletePlan(a, copy.id!);
          await expectLater(
            endpoints.mealPlan.duplicatePlan(
              a,
              plan.id!,
              'Retry copy',
              requestId: 'copy-once',
            ),
            throwsStateError,
          );
          await endpoints.mealPlan.deletePlan(a, plan.id!);
          await expectLater(
            endpoints.mealPlan.createPlan(
              a,
              'Retry plan',
              requestId: 'create-once',
            ),
            throwsStateError,
          );
        },
      );

      test(
        'legacy planned ingredients are frozen during adoption before recipe deletion',
        () async {
          final a = await account(), id = owner(a);
          final plan = await endpoints.mealPlan.createPlan(
            a,
            'Legacy recipe references',
          );
          final portion = FoodPortion(
            quantity: 2,
            unit: 'serving',
            referenceQuantity: 1,
            referenceUnit: 'serving',
            referenceCalories: 200,
            sourceType: 'custom-recipe',
            sourceId: 'stable-recipe',
          );
          final item = await endpoints.mealPlan.addItem(
            a,
            plan.id!,
            1,
            'Lunch',
            'Legacy recipe',
            portion,
          );
          expect(item.recipeSnapshot, isNull);
          final ingredients = [
            {
              'name': 'Sauce',
              'category': 'pantry',
              'ingredientId': 'sauce-original',
              'amount': {'micros': 15000000, 'unit': 'milliliter'},
            },
          ];
          final payload = jsonEncode({
            'version': 1,
            'owner': id.toString(),
            'recipes': [
              {
                'id': 'stable-recipe',
                'name': 'Legacy recipe',
                'portion': portion.copyWith(quantity: 1).toJson(),
                'ingredients': ingredients,
              },
            ],
          });
          await endpoints.accountData.write(
            a,
            'meal-recipes',
            payload,
            0,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          final snapshot = (await endpoints.mealPlan.items(
            a,
            plan.id!,
          )).single.recipeSnapshot!;
          expect((jsonDecode(snapshot) as Map)['ingredients'], ingredients);
          await endpoints.accountData.write(
            a,
            'meal-recipes',
            jsonEncode({'version': 1, 'owner': id.toString(), 'recipes': []}),
            1,
            UuidValue.fromString(const Uuid().v4()),
            id,
          );
          final preserved = (await endpoints.mealPlan.items(
            a,
            plan.id!,
          )).single;
          expect(preserved.recipeSnapshot, snapshot);
          expect(preserved.portion.quantity, 2);
          expect(preserved.portion.referenceCalories, 200);
        },
      );

      test(
        'FDC identity derives only from USDA and survives the legacy physical column',
        () async {
          final a = await account();
          final portion = FoodPortion(
            quantity: 100,
            unit: 'g',
            referenceQuantity: 100,
            referenceUnit: 'g',
            referenceCalories: 52,
            sourceType: 'USDA',
            sourceId: '171688',
          );
          final row = await endpoints.foodEntry.addFoodEntry(
            a,
            'Apple',
            52,
            DateTime.utc(2026, 11, 30),
            portion: portion,
            requestId: 'apple-fdc',
          );
          expect(row.fdcId, 171688);
          expect(FoodEntry.fromJson(row.toJson()).fdcId, 171688);
          final edited = await endpoints.foodEntry.updateFoodEntry(
            a,
            row.id!,
            'Apple',
            52,
            DateTime.utc(2026, 11, 30),
          );
          expect(edited!.fdcId, row.fdcId);
          await expectLater(
            endpoints.foodEntry.addFoodEntry(
              a,
              'Recipe',
              52,
              DateTime.utc(2026, 11, 30),
              portion: portion.copyWith(sourceType: 'custom-recipe'),
              fdcId: 171688,
            ),
            throwsArgumentError,
          );
          final custom = await endpoints.foodEntry.addFoodEntry(
            a,
            'Recipe',
            52,
            DateTime.utc(2026, 11, 30),
            portion: portion.copyWith(
              sourceType: 'custom-recipe',
              sourceId: '171688',
            ),
          );
          expect(custom.fdcId, isNull);
        },
      );
    },
    serverDirectory: isolated.server,
    configOverride: isolated.configure,
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
