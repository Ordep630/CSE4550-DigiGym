import 'dart:async';
import 'dart:convert';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/screens/nutrition_goals_screen.dart';
import 'package:digigym/services/account_document_storage.dart';
import 'package:digigym/services/nutrition_goal_preferences.dart';
import 'package:digigym_backend_client/digigym_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_document_storage_test.dart' show MemoryRemote, owner;
import 'support/memory_schedule_storage.dart';

String goals(double protein, {double carbs = 200, double fat = 67}) =>
    jsonEncode(
      NutritionGoalValues(
        proteinGrams: protein,
        carbohydrateGrams: carbs,
        fatGrams: fat,
      ).toJson(),
    );

class Remote extends MemoryRemote {
  int attempts = 0, reads = 0;
  Future<void>? readWait;
  @override
  Future<AccountDocument?> readAccountDocument(
    String account,
    String scope,
  ) async {
    reads++;
    await readWait;
    return super.readAccountDocument(account, scope);
  }

  @override
  Future<AccountWriteResult> writeAccountDocument(
    String account,
    String scope,
    String payload,
    int revision,
    String operation,
  ) {
    attempts++;
    return super.writeAccountDocument(
      account,
      scope,
      payload,
      revision,
      operation,
    );
  }
}

class Cache extends MemoryScheduleStorage {
  String? failKey;
  @override
  Future<void> set(String key, String? value) async {
    if (key == failKey) throw StateError('Interrupted local write');
    return super.set(key, value);
  }
}

class Fixture {
  final cache = Cache();
  final remote = Remote();
  late final storage = AccountDocumentStorage(
    accountId: owner,
    remote: remote,
    cache: cache,
  );
  late final preference = NutritionGoalPreferences(
    accountId: owner,
    storage: storage,
  );
  String get key => preference.storageKey;
  String get meta => '$key.server.v1.nutrition-goals';
  String get pending => '$key.pending.v1.nutrition-goals';
  String get draft => '$key.draft.v1.nutrition-goals';
  static const unrelated = 'other-account-document.pending.v1.groceries';

  Fixture({bool conflict = true, double attemptedProtein = 150}) {
    cache.values[key] = goals(222, carbs: 222, fat: 222);
    cache.values[meta] = conflict ? '3' : '4';
    if (conflict) {
      cache.values[pending] = outbox(goals(attemptedProtein));
    } else {
      cache.values[key] = goals(150);
    }
    cache.values[unrelated] = 'Preserve this unrelated operation';
    server(4, goals(150));
  }

  String outbox(String payload, {String operation = 'original-operation'}) =>
      jsonEncode({
        'account': owner,
        'namespace': 'nutrition-goals',
        'payload': payload,
        'revision': 3,
        'operation': operation,
      });
  void server(int revision, String payload) {
    remote.docs['$owner:nutrition-goals'] = AccountDocument(
      authUserId: UuidValue.fromString(owner),
      namespace: 'nutrition-goals',
      payload: payload,
      revision: revision,
      updatedAt: DateTime.utc(2026, 12, 2),
    );
  }

  List<Map<String, dynamic>> get backups => cache.values.entries
      .where((e) => e.key.startsWith('$key.reconciliation.v1.'))
      .map((e) => jsonDecode(e.value) as Map<String, dynamic>)
      .toList();
  void dispose() => preference.dispose();
}

Finder field(String id) => find.byKey(ValueKey('nutrition-goal-$id'));
String text(WidgetTester t, String id) =>
    t.widget<TextFormField>(field(id)).controller!.text;
Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> mount(WidgetTester t, Fixture f, {bool dark = false}) async {
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        platform: TargetPlatform.android,
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      home: NutritionGoalsScreen(
        user: UserProfile(
          accountId: owner,
          name: 'Test',
          email: 'test@example.test',
        ),
        preference: f.preference,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('explicit adoption archives all copies, adopts revision 4, retires only goals, and future saves work', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    final before = Map.of(f.cache.values);
    await f.preference.initialize();
    expect(f.preference.ready, isFalse);
    expect(f.preference.hasValues, isTrue);
    expect(f.preference.values.proteinGrams, 150);
    expect(f.preference.serverRevision, 4);
    expect(f.cache.values, before); // No automatic resolution.
    final attempts = f.remote.attempts;
    await f.preference.retryLoading();
    expect(
      f.remote.attempts,
      attempts,
    ); // Refresh never replays a known conflict.
    expect(await f.preference.useServerGoals(), isTrue);
    expect(f.remote.writes, 0); // Resolution is local-only.
    expect(f.cache.values[f.meta], '4');
    expect(f.cache.values[f.pending], isNull);
    expect(f.cache.values[Fixture.unrelated], before[Fixture.unrelated]);
    expect(f.backups.single['local'], before[f.key]);
    expect(f.backups.single['pending'], before[f.pending]);
    expect((f.backups.single['server'] as Map)['revision'], 4);
    expect(f.preference.values.toJson(), jsonDecode(goals(150)));
    expect(f.preference.values.effectiveCalories(2400), 2400);
    await f.preference.refresh();
    expect(f.preference.hasConflict, isFalse);
    final reopened = NutritionGoalPreferences(
      accountId: owner,
      storage: f.storage,
    );
    await reopened.initialize();
    expect(reopened.ready, isTrue);
    expect(reopened.values.proteinGrams, 150);
    reopened.dispose();
    expect(
      await f.preference.save(const NutritionGoalValues(proteinGrams: 175)),
      isTrue,
    );
    expect(f.remote.docs['$owner:nutrition-goals']!.revision, 5);
    expect(f.remote.writes, 1); // Fake backend only.
  });

  test('genuine conflicting pending values and newer draft are preserved before explicit choice', () async {
    final f = Fixture(attemptedProtein: 222);
    addTearDown(f.dispose);
    f.cache.values[f.draft] = goals(250);
    await f.preference.initialize();
    expect(f.preference.values.proteinGrams, 250);
    expect(f.preference.serverValues!.proteinGrams, 150);
    expect(
      await f.preference.useServerGoals(formDraft: '{"proteinGrams":"275"}'),
      isTrue,
    );
    expect(f.backups.single['draft'], goals(250));
    expect(f.backups.single['formDraft'], '{"proteinGrams":"275"}');
    expect(jsonDecode(f.backups.single['pending'])['payload'], goals(222));
    expect(f.cache.values[f.draft], isNull);
    expect(f.remote.writes, 0);
  });

  test(
    'newer local pending update cannot be retired by a stale review',
    () async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.preference.initialize();
      final newer = f.outbox(goals(275), operation: 'newer-operation');
      f.cache.values[f.pending] = newer;
      expect(await f.preference.useServerGoals(), isFalse);
      expect(f.cache.values[f.pending], newer);
      expect(f.cache.values[f.meta], '3');
      expect(f.preference.values.proteinGrams, 275);
      expect(f.remote.writes, 0);
    },
  );

  test(
    'changed server revision requires review and a second explicit choice',
    () async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.preference.initialize();
      f.server(5, goals(190));
      expect(await f.preference.useServerGoals(), isFalse);
      expect(f.cache.values[f.meta], '3');
      expect(f.cache.values[f.pending], isNotNull);
      expect(f.preference.serverValues!.proteinGrams, 190);
      expect(f.preference.serverRevision, 5);
      expect(await f.preference.useServerGoals(), isTrue);
      expect(f.cache.values[f.meta], '5');
      expect(f.preference.values.proteinGrams, 190);
      expect(f.remote.writes, 0);
    },
  );

  test('account change during latest-server check leaves local copies and outbox intact', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.preference.initialize();
    final before = Map.of(f.cache.values);
    final hold = Completer<void>();
    f.remote.readWait = hold.future;
    final adoption = f.preference.useServerGoals();
    await Future<void>.delayed(Duration.zero);
    f.remote.documentOwnerId = 'another-account';
    hold.complete();
    expect(await adoption, isFalse);
    expect(f.cache.values, before);
    expect(f.remote.writes, 0);
  });

  test(
    'failed backup and unavailable server never clear pending data',
    () async {
      final f = Fixture();
      addTearDown(f.dispose);
      await f.preference.initialize();
      final before = Map.of(f.cache.values);
      f.cache.writeError = StateError('Backup unavailable');
      expect(await f.preference.useServerGoals(), isFalse);
      expect(f.cache.values, before);
      f.cache.writeError = null;
      f.remote.offline = true;
      expect(await f.preference.useServerGoals(), isFalse);
      expect(f.cache.values, before);
      expect(f.remote.writes, 0);
    },
  );

  test('interrupted cache adoption preserves journal and pending; reviewed retry succeeds', () async {
    final f = Fixture();
    addTearDown(f.dispose);
    await f.preference.initialize();
    final original = f.cache.values[f.key];
    f.cache.failKey = f.meta;
    expect(await f.preference.useServerGoals(), isFalse);
    expect(f.backups.first['local'], original);
    expect(f.cache.values[f.pending], isNotNull);
    f.cache.failKey = null;
    expect(await f.preference.useServerGoals(), isTrue);
    expect(f.cache.values[f.meta], '4');
    expect(f.cache.values[f.pending], isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'conflict form is populated and only explicit Use Server Goals enables saving dark=$dark',
      (t) async {
        final f = Fixture();
        addTearDown(f.dispose);
        await mount(t, f, dark: dark);
        expect(text(t, 'protein'), '150');
        expect(text(t, 'carbohydrates'), '200');
        expect(text(t, 'fat'), '67');
        expect(text(t, 'calories'), isEmpty);
        expect(t.widget<TextFormField>(field('protein')).enabled, isFalse);
        expect(
          find.textContaining('Server goals: Suggested calories'),
          findsOneWidget,
        );
        expect(f.cache.values[f.pending], isNotNull);
        await tap(t, find.byKey(const ValueKey('use-server-nutrition-goals')));
        expect(t.widget<TextFormField>(field('protein')).enabled, isTrue);
        expect(text(t, 'protein'), '150');
        expect(find.text('Use Server Goals'), findsNothing);
        expect(f.cache.values[f.pending], isNull);
        expect(f.remote.writes, 0);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'foreground refresh protects unsaved text; reopening loads latest goals',
    (t) async {
      final f = Fixture(conflict: false);
      addTearDown(f.dispose);
      await mount(t, f);
      await t.enterText(field('protein'), '175');
      final reads = f.remote.reads;
      f.server(5, goals(190));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(text(t, 'protein'), '175');
      expect(f.remote.reads, reads);
      await t.pumpWidget(const SizedBox());
      await mount(t, f);
      expect(text(t, 'protein'), '190');
      expect(f.remote.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'clean form refreshes on foreground; hot reload preserves unsaved edits',
    (t) async {
      final f = Fixture(conflict: false);
      addTearDown(f.dispose);
      await mount(t, f);
      f.server(5, goals(190));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(text(t, 'protein'), '190');
      expect(f.cache.values[f.meta], '5');
      await t.enterText(field('protein'), '175');
      final reads = f.remote.reads;
      t.binding.buildOwner!.reassemble(t.binding.rootElement!);
      await t.pumpAndSettle();
      expect(text(t, 'protein'), '175');
      expect(f.remote.reads, reads);
      expect(f.remote.writes, 0);
      await tap(t, find.byKey(const ValueKey('restore-nutrition-goals')));
      f.server(7, goals(195));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(text(t, 'protein'), '195');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'opening after hot reload refreshes an already-ready older controller',
    (t) async {
      final f = Fixture(conflict: false);
      addTearDown(f.dispose);
      await f.preference.initialize();
      // Hot reload adds this field without rerunning the older controller load.
      f.preference.hasValues = false;
      f.server(5, goals(150));
      await mount(t, f);
      expect(text(t, 'protein'), '150');
      expect(text(t, 'carbohydrates'), '200');
      expect(text(t, 'fat'), '67');
      expect(f.preference.ready, isTrue);
      expect(f.cache.values[f.meta], '5');
      expect(f.remote.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'unsaved conflicting form requires confirmation and keeps the exact text in the journal',
    (t) async {
      final f = Fixture(conflict: false);
      addTearDown(f.dispose);
      await mount(t, f);
      await t.enterText(field('protein'), '175');
      f.server(5, goals(190));
      await tap(t, find.byKey(const ValueKey('save-nutrition-goals')));
      expect(text(t, 'protein'), '175');
      expect(f.preference.hasConflict, isTrue);
      final action = find.byKey(const ValueKey('use-server-nutrition-goals'));
      await tap(t, action);
      expect(find.text('Use Server Goals?'), findsOneWidget);
      await tap(t, find.text('Cancel'));
      expect(text(t, 'protein'), '175');
      expect(f.backups, isEmpty);
      await tap(t, action);
      await tap(t, find.widgetWithText(TextButton, 'Use Server Goals'));
      expect(text(t, 'protein'), '190');
      expect(jsonDecode(f.backups.single['formDraft'])['proteinGrams'], '175');
      expect(f.remote.writes, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
