import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart';

import '../generated/protocol.dart';
import '../nutrition/recipe_snapshot_rules.dart';
import '../workout/workout_schedule_storage.dart';
import '../nutrition/nutrition_rules.dart';

/// Existing controller snapshots with authenticated ownership and CAS writes.
class AccountDataEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  void _namespace(String value) {
    if (!const {
          'workout-plans',
          'workout-schedule',
          'workout-session',
          'activity-capabilities',
          'meal-recipes',
          'meal-active',
          'groceries',
          'nutrition-goals',
          'recommendation-visibility',
        }.contains(value) &&
        !RegExp(r'^workout-checklist/\d{4}-\d{2}-\d{2}$').hasMatch(value) &&
        !RegExp(r'^workout-today/\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      throw ArgumentError('Unsupported account document.');
    }
    if (value.startsWith('workout-today/') ||
        value.startsWith('workout-checklist/')) {
      final day = value.split('/').last;
      if (DateTime.tryParse(day)?.toIso8601String().split('T').first != day) {
        throw ArgumentError('Invalid workout local date.');
      }
    }
  }

  void _payload(String namespace, String payload, String owner) {
    // Leave room for the envelope within the current HTTP request limit.
    if (utf8.encode(payload).length > 200000) {
      throw ArgumentError('Account document exceeds the supported size.');
    }
    if (namespace == 'meal-active') {
      if (payload.isNotEmpty && (int.tryParse(payload) ?? -1) < 0) {
        throw ArgumentError('Invalid active meal-plan selection.');
      }
      return;
    }
    final doc = jsonDecode(payload);
    if (doc is! Map<String, dynamic> || doc['version'] != 1) {
      throw ArgumentError('Unsupported account document version.');
    }
    final account = namespace == 'meal-recipes' ? doc['owner'] : doc['account'];
    if (!const {
          'workout-plans',
          'nutrition-goals',
          'recommendation-visibility',
        }.contains(namespace) &&
        account != owner) {
      throw ArgumentError('Account document ownership mismatch.');
    }
    if (namespace == 'nutrition-goals') {
      for (final key in [
        'calories',
        'proteinGrams',
        'carbohydrateGrams',
        'fatGrams',
      ]) {
        final value = doc[key];
        if (value != null &&
            (value is! num ||
                !value.isFinite ||
                value <= 0 ||
                value > 9007199254740991)) {
          throw ArgumentError('Invalid nutrition target.');
        }
      }
      if (doc['calories'] != null && doc['calories'] is! int) {
        throw ArgumentError('Invalid calorie target.');
      }
    }
    if (namespace == 'recommendation-visibility' &&
        [
          'workouts',
          'meals',
        ].any((key) => doc[key] != null && doc[key] is! bool)) {
      throw ArgumentError('Invalid recommendation visibility.');
    }
    if (namespace == 'workout-schedule') {
      final days = doc['workoutDays'];
      if (days is! List ||
          days.any((v) => v is! int || v < 0 || v > 6) ||
          days.toSet().length != days.length) {
        throw ArgumentError('Invalid weekly workout days.');
      }
    }
    if (namespace == 'workout-session' ||
        namespace.startsWith('workout-checklist/')) {
      final data = doc['data'];
      if (data != null && data is! Map<String, dynamic>) {
        throw ArgumentError('Invalid activity snapshot.');
      }
      if (namespace.startsWith('workout-checklist/') &&
          data != null &&
          (data['account'] != owner ||
              data['day'] != '${namespace.split('/').last}T00:00:00.000' ||
              data['marks'] is! Map)) {
        throw ArgumentError('Invalid daily checklist scope.');
      }
      if (namespace == 'workout-session' &&
          data != null &&
          data['draftVersion'] == 2 &&
          data['ownerId'] != owner) {
        throw ArgumentError('Invalid workout session owner.');
      }
    }
    final collection = switch (namespace) {
      'workout-plans' => 'plans',
      'meal-recipes' => 'recipes',
      'groceries' => 'custom',
      _ => null,
    };
    if (collection != null && doc[collection] is! List) {
      throw ArgumentError('Invalid account document collection.');
    }
    if (namespace == 'workout-plans' && (doc['plans'] as List).length > 50) {
      throw ArgumentError('Saved workout-plan limit exceeded.');
    }
    if (namespace.startsWith('workout-today/') &&
        (doc['day'] != namespace.substring('workout-today/'.length) ||
            doc['workout'] is! Map)) {
      throw ArgumentError('Workout snapshot date mismatch.');
    }
  }

  Future<AccountDocument?> read(
    Session session,
    String namespace,
    UuidValue expectedOwner,
  ) async {
    _namespace(namespace);
    final owner = session.authenticated?.authUserId;
    if (owner == null || owner != expectedOwner) {
      throw StateError('The signed-in account changed.');
    }
    if (namespace == 'activity-capabilities') {
      return AccountDocument(
        authUserId: owner,
        namespace: namespace,
        revision: 1,
        updatedAt: DateTime.utc(2026),
        payload: jsonEncode({
          'version': 1,
          'account': owner.toString(),
          'activitySync': true,
        }),
      );
    }
    if (namespace == 'workout-schedule') {
      return session.db.transaction((transaction) async {
        await AuthUser.db.findById(
          session,
          owner,
          transaction: transaction,
          lockMode: LockMode.forUpdate,
        );
        return scheduleDocument(session, owner, transaction);
      });
    }
    return AccountDocument.db.findFirstRow(
      session,
      where: (t) => t.authUserId.equals(owner) & t.namespace.equals(namespace),
    );
  }

  Future<AccountWriteResult> write(
    Session session,
    String namespace,
    String payload,
    int expectedRevision,
    UuidValue operationId,
    UuidValue expectedOwner,
  ) async {
    _namespace(namespace);
    final owner = session.authenticated?.authUserId;
    if (owner == null || owner != expectedOwner) {
      throw StateError('The signed-in account changed.');
    }
    if (namespace == 'activity-capabilities') {
      throw ArgumentError('Read-only capability.');
    }
    if (expectedRevision < 0) throw ArgumentError('Invalid revision.');
    _payload(namespace, payload, owner.toString());
    final digest = sha256.convert(utf8.encode(payload)).toString();
    return session.db.transaction((transaction) async {
      // Existing-row lock also serializes concurrent first-time imports.
      final account = await AuthUser.db.findById(
        session,
        owner,
        transaction: transaction,
        lockMode: LockMode.forUpdate,
      );
      if (account == null) throw StateError('Account no longer exists.');
      final current = namespace == 'workout-schedule'
          ? await scheduleDocument(session, owner, transaction)
          : await AccountDocument.db.findFirstRow(
              session,
              where: (t) =>
                  t.authUserId.equals(owner) & t.namespace.equals(namespace),
              transaction: transaction,
            );
      final previous = await AccountMutation.db.findFirstRow(
        session,
        where: (t) =>
            t.authUserId.equals(owner) & t.operationId.equals(operationId),
        transaction: transaction,
      );
      if (previous != null) {
        if (previous.namespace != namespace ||
            previous.digest != digest ||
            previous.expectedRevision != expectedRevision) {
          throw ArgumentError(
            'Mutation identifier already used for different data.',
          );
        }
        return AccountWriteResult(
          accepted: true,
          replayed: true,
          mutationRevision: previous.revision,
          document: current,
        );
      }
      if ((current?.revision ?? 0) != expectedRevision) {
        return AccountWriteResult(
          accepted: false,
          replayed: false,
          document: current,
        );
      }
      if (namespace == 'meal-recipes') {
        await _preservePlannedIngredients(
          session,
          owner,
          current?.payload,
          payload,
          transaction,
        );
      }
      final next = AccountDocument(
        id: current?.id,
        authUserId: owner,
        namespace: namespace,
        payload: payload,
        revision: expectedRevision + 1,
        updatedAt: DateTime.now().toUtc(),
      );
      final saved = current == null
          ? await AccountDocument.db.insertRow(
              session,
              next,
              transaction: transaction,
            )
          : await AccountDocument.db.updateRow(
              session,
              next,
              transaction: transaction,
            );
      if (namespace == 'workout-schedule') {
        final days = (jsonDecode(payload)['workoutDays'] as List).cast<int>()
          ..sort();
        await saveScheduleRows(session, owner, days, transaction);
      }
      await AccountMutation.db.insertRow(
        session,
        AccountMutation(
          authUserId: owner,
          namespace: namespace,
          operationId: operationId,
          expectedRevision: expectedRevision,
          digest: digest,
          revision: saved.revision,
        ),
        transaction: transaction,
      );
      return AccountWriteResult(
        accepted: true,
        replayed: false,
        mutationRevision: saved.revision,
        document: saved,
      );
    });
  }

  Future<void> _preservePlannedIngredients(
    Session session,
    UuidValue owner,
    String? previous,
    String next,
    Transaction transaction,
  ) async {
    // Adopt exact legacy ingredient snapshots before a source recipe can be
    // removed. No nutrient calculation, quantity conversion or ID matching by name.
    final recipes = <String, Map<String, dynamic>>{};
    for (final raw in <String>[?previous, next]) {
      final doc = jsonDecode(raw) as Map<String, dynamic>;
      for (final row in doc['recipes'] as List) {
        final recipe = Map<String, dynamic>.from(row as Map);
        final id = recipe['id'];
        if (id is! String || recipe['portion'] is! Map) {
          throw ArgumentError('Invalid recipe identity.');
        }
        // Recipe identities are immutable snapshots. An edit must use a new ID.
        final existing = recipes[id];
        if (existing != null &&
            jsonEncode(_ordered(existing)) != jsonEncode(_ordered(recipe))) {
          throw ArgumentError(
            'An existing recipe identity cannot be overwritten.',
          );
        }
        final portion = FoodPortion.fromJson(
          Map<String, dynamic>.from(recipe['portion'] as Map),
        );
        if (portion.sourceType != 'custom-recipe' || portion.sourceId != id) {
          throw ArgumentError('Recipe snapshot identity mismatch.');
        }
        NutritionRules.totals(portion);
        RecipeSnapshotRules.encode(recipe['ingredients']);
        recipes[id] = recipe;
      }
    }
    final plans = await MealPlan.db.find(
      session,
      where: (t) => t.authUserId.equals(owner),
      transaction: transaction,
    );
    for (final plan in plans) {
      final items = await MealPlanItem.db.find(
        session,
        where: (t) => t.planId.equals(plan.id!),
        transaction: transaction,
      );
      for (final item in items) {
        if (item.recipeSnapshot != null ||
            item.portion.sourceType != 'custom-recipe') {
          continue;
        }
        final recipe = recipes[item.portion.sourceId];
        if (recipe == null) continue;
        final portion = FoodPortion.fromJson(
          Map<String, dynamic>.from(recipe['portion'] as Map),
        );
        if (portion.sourceType != 'custom-recipe' ||
            portion.sourceId != recipe['id'] ||
            portion.referenceUnit != item.portion.referenceUnit ||
            portion.referenceQuantity != item.portion.referenceQuantity) {
          throw ArgumentError(
            'An existing planned meal has a different recipe reference basis. Both versions have been kept.',
          );
        }
        await MealPlanItem.db.updateRow(
          session,
          item.copyWith(
            recipeSnapshot: RecipeSnapshotRules.encode(recipe['ingredients']),
          ),
          transaction: transaction,
        );
      }
    }
  }

  Object? _ordered(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return {for (final key in keys) key: _ordered(value[key])};
    }
    if (value is List) return value.map(_ordered).toList();
    return value;
  }
}
