// Disposable Android nutrition test host. Never use existing accounts or data.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_idp_server/providers/email.dart';

import 'package:digigym_backend_server/src/generated/serverpod.dart';
import 'package:digigym_backend_server/src/generated/protocol.dart';
import 'package:digigym_backend_server/src/nutrition/nutrition_rules.dart';

Future<void> main() async {
  final env = Platform.environment;
  final path = env['SERVERPOD_DATABASE_DATA_PATH'] ?? '';
  final output = env['DIGIGYM_NUTRITION_HOST_OUTPUT'];
  if (env['DIGIGYM_NUTRITION_TEST_HOST'] != 'true' ||
      !path.startsWith('/private/tmp/dgm2-android-') ||
      Directory(path).existsSync() ||
      env['SERVERPOD_DATABASE_NAME'] != 'digigym_nutrition_android' ||
      (int.tryParse(env['SERVERPOD_API_SERVER_PORT'] ?? '') ?? 0) <= 0 ||
      output == null) {
    throw StateError(
      'This tool requires an explicitly isolated, new test database and API port.',
    );
  }
  final random = Random.secure();
  String secret() =>
      base64Url.encode(List.generate(64, (_) => random.nextInt(256)));
  final pod = Serverpod(['--mode=test', '--apply-migrations']);
  pod.initializeAuthServices(
    tokenManagerBuilders: [
      JwtConfig(
        algorithm: JwtAlgorithm.hmacSha512(SecretKey(secret())),
        refreshTokenHashPepper: secret(),
      ),
    ],
    identityProviderBuilders: [EmailIdpConfig(secretHashPepper: secret())],
  );
  await pod.start();
  final session = await pod.createSession();
  try {
    final user = await AuthUser.db.insertRow(
      session,
      AuthUser(scopeNames: {'user'}),
    );
    await DigiGymUser.db.insertRow(
      session,
      DigiGymUser(
        authUserId: user.id!,
        name: 'Nutrition Test',
        age: 28,
        height: 178,
        weight: 75,
        fitnessLevel: FitnessLevel.intermediate,
        fitnessGoal: FitnessGoal.buildMuscle,
        workoutTime: 30,
        dietaryPreference: 'No Preference',
        bodyType: 'Average',
      ),
    );
    const email = 'android-nutrition@example.test';
    const password = 'NutritionAndroidTest1!';
    await const UserProfiles().createUserProfile(
      session,
      user.id!,
      UserProfileData(
        email: email,
        fullName: 'Nutrition Test',
        userName: 'nutrition-test',
      ),
    );
    await AuthServices.getIdentityProvider<EmailIdp>().admin
        .createEmailAuthentication(
          session,
          authUserId: user.id!,
          email: email,
          password: password,
        );
    for (final (name, category, calories, protein, carbs, fat) in [
      ('Oatmeal & yogurt', 'Breakfast', 345.0, 21.0, 45.0, 9.0),
      ('Chicken Rice Bowl', 'Lunch', 590.0, 56.0, 63.0, 15.0),
      ('Afternoon snack', 'Snacks', 490.0, 17.0, 60.0, 18.0),
    ]) {
      final portion = FoodPortion(
        quantity: 1,
        unit: 'serving',
        referenceQuantity: 1,
        referenceUnit: 'serving',
        referenceCalories: calories,
        referenceProtein: protein,
        referenceCarbs: carbs,
        referenceFat: fat,
        sourceType: 'test-fixture',
      );
      final totals = NutritionRules.totals(portion);
      await FoodEntry.db.insertRow(
        session,
        FoodEntry(
          authUserId: user.id!,
          name: name,
          calories: totals.calories,
          consumedAt: DateTime.now().toUtc(),
          mealCategory: category,
          portion: portion,
          proteinGrams: totals.protein,
          carbohydrateGrams: totals.carbs,
          fatGrams: totals.fat,
        ),
      );
    }
    await File(output).writeAsString(
      jsonEncode({
        'syntheticOnly': true,
        'apiPort': pod.config.apiServer.port,
        'email': email,
        'password': password,
        'account': user.id.toString(),
      }),
    );
    stdout.writeln(
      'NUTRITION_ANDROID_HOST_READY port=${pod.config.apiServer.port}',
    );
  } finally {
    await session.close();
  }
  // The test runner owns this exact process. Stop-file cleanup is deterministic
  // and never searches for or stops any existing local backend.
  final stop = File('$output.stop');
  final deadline = DateTime.now().add(const Duration(hours: 2));
  while (!stop.existsSync() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(seconds: 2));
  }
  await pod.shutdown(exitProcess: false);
}
