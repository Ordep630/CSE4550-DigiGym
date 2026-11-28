import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';
import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod(
    'Nutrition endpoint provider test',
    (sessionBuilder, endpoints) {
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

      test('retrieves nutrition information from provider', () async {
        final session = await authenticatedSession();

        final results = await endpoints.nutrition.searchFoods(
          session,
          'banana',
        );

        expect(results, isNotEmpty);

        final result = results.first;

        expect(result.foodId, greaterThan(0));
        expect(result.name, isNotEmpty);

        expect(
          result.calories != null ||
              result.proteinGrams != null ||
              result.carbohydrateGrams != null ||
              result.fatGrams != null,
          isTrue,
        );
      });
    },
    runMode: 'development',
  );
}
