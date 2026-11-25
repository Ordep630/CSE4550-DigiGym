import 'dart:convert';

import 'package:digigym/models/custom_workout_plan.dart';
import 'package:digigym/models/workout_plan.dart';
import 'package:digigym/services/workout_checklist_controller.dart';
import 'package:digigym/services/workout_scheduling.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fit_115_flows_test.dart' as fit;
import 'local_workout_plans_test.dart' show sample;
import 'support/memory_schedule_storage.dart';

void main() {
  final user = fit.account();
  final recommended = WorkoutPlan.forUser(user);
  var now = DateTime(2026, 11, 23, 12);
  late MemoryScheduleStorage memory;
  WorkoutPlan prescription(CustomWorkoutPlan p, [DateTime? date]) =>
      WorkoutScheduling.customWeek(
        user: user,
        custom: p,
        date: date ?? now,
      ).firstWhere((d) => d.date.weekday == (date ?? now).weekday).plan!;
  WorkoutChecklistController open(
    WorkoutPlan plan, [
    String owner = fit.accountId,
  ]) => WorkoutChecklistController(
    accountId: owner,
    plans: [recommended],
    storage: memory,
    clock: () => now,
  )..registerCustomPlans(owner, [plan]);
  Future<bool> complete(
    WorkoutChecklistController c,
    WorkoutPlan p, {
    bool allowed = true,
    DateTime? date,
  }) => c.completeCustom(p, date: date ?? c.today, canComplete: () => allowed);
  setUp(() {
    memory = MemoryScheduleStorage();
    now = DateTime(2026, 11, 23, 12);
  });

  test('one-tap completion marks remaining sets and survives restart and duplicate taps', () async {
    final p = prescription(sample());
    var c = open(p);
    await c.refreshDate();
    await c.toggle(p, 0, 0);
    expect(await complete(c, p), true);
    final writes = memory.writes;
    expect(await Future.wait([complete(c, p), complete(c, p)]), [true, true]);
    expect(memory.writes, writes);
    expect(c.progressFor(p).checked, 3);
    expect(c.progressFor(p).fraction, 1);
    await c.toggle(p, 0, 1);
    expect(c.isLocallyCompleted(p), true);
    c.dispose();
    c = open(p);
    await c.refreshDate();
    expect(c.isLocallyCompleted(p), true);
    expect(c.progressFor(p).checked, 2);
    expect(
      (jsonDecode(memory.values.values.single) as Map)['completions'].length,
      1,
    );
    c.dispose();
  });

  test('completion is isolated by account date custom ID weekday and edited prescription; switching retains it', () async {
    final custom = sample();
    final a = prescription(custom);
    final b = prescription(sample(name: custom.name));
    final edited = prescription(
      CustomWorkoutPlan(
        id: custom.id,
        name: 'Edited routine',
        days: custom.days,
      ),
    );
    final tuesday = prescription(custom, DateTime(2026, 11, 24));
    final c = open(a);
    await c.refreshDate();
    await complete(c, a);
    c.registerCustomPlans(c.accountId, [b, edited, tuesday]);
    for (final p in [a, b, edited, tuesday, recommended]) {
      expect(c.isLocallyCompleted(p), false);
    }
    expect(
      await complete(c, a),
      false,
    ); // retired/deleted plan cannot complete.
    c.registerCustomPlans(c.accountId, [a]);
    expect(c.isLocallyCompleted(a), true);
    final other = open(a, fit.secondAccountId);
    await other.refreshDate();
    expect(other.isLocallyCompleted(a), false);
    now = DateTime(2026, 11, 24, 12);
    await c.refreshDate();
    expect(c.isLocallyCompleted(a), false);
    expect(await complete(c, a, date: DateTime(2026, 11, 23)), false);
    now = DateTime(2026, 11, 23, 12);
    await c.refreshDate();
    expect(c.isLocallyCompleted(a), true);
    c.dispose();
    other.dispose();
  });

  test('authorization, recommended recovery and invalid days cannot create local completions', () async {
    final a = prescription(sample());
    final c = open(a);
    await c.refreshDate();
    expect(await complete(c, a, allowed: false), false);
    expect(await complete(c, a, date: DateTime(2026, 11, 24)), false);
    expect(await complete(c, recommended), false);
    final recovery = WorkoutPlan.alternativesForUser(user)
        .firstWhere((p) => p.isRecovery);
    expect(await complete(c, recovery), false);
    expect(memory.writes, 0);
    expect(c.progressFor(a).checked, 0);
    c.dispose();
  });

  test('legacy daily documents remain readable; failed completion writes preserve marks and can retry', () async {
    final a = prescription(sample());
    var c = open(a);
    await c.refreshDate();
    await c.toggle(a, 0, 0);
    c.dispose();
    final key = memory.values.keys.single;
    final legacy = jsonDecode(memory.values[key]!) as Map<String, dynamic>;
    legacy.remove('completions');
    memory.values[key] = jsonEncode(legacy);
    c = open(a);
    await c.refreshDate();
    expect(c.progressFor(a).checked, 1);
    final before = memory.values[key];
    memory.writeError = StateError('unavailable');
    expect(await complete(c, a), false);
    expect(c.isLocallyCompleted(a), false);
    expect(memory.values[key], before);
    expect(c.error, contains('retry'));
    memory.writeError = null;
    expect(await complete(c, a), true);
    expect(c.progressFor(a).checked, 3);
    c.dispose();
  });
}
