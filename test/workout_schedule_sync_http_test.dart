import 'dart:io';

import 'package:digigym/models/user_profile.dart';
import 'package:digigym/services/digigym_api.dart';
import 'package:digigym/services/serverpod_digigym_data_source.dart';
import 'package:digigym/services/workout_schedule_controller.dart';
import 'package:digigym/widgets/workout_week_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_persistence_http_test.dart'
    show DisposablePersistenceBackend, persistenceClient;
import 'account_persistence_ui_acceptance_test.dart' show network, persist, tap;
import 'fit_115_flows_test.dart' show app;
import 'workout_theme_visual_test.dart' show loadWorkoutVisualFonts;

class _LoopbackHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.connectionTimeout = const Duration(seconds: 8);
    return client;
  }
}

class _Source extends ServerpodDigiGymDataSource {
  _Source(DigiGymApi api) : super(api: api);
  bool offline = false, loseReply = false;
  int writes = 0;
  @override
  Future<List<int>?> getMyWorkoutSchedule() {
    if (offline) throw StateError('Synthetic offline connection');
    return super.getMyWorkoutSchedule();
  }

  @override
  Future<List<int>> updateMyWorkoutSchedule(List<int> days) async {
    if (offline) throw StateError('Synthetic offline connection');
    writes++;
    final saved = await super.updateMyWorkoutSchedule(days);
    if (loseReply) {
      loseReply = false;
      throw StateError('Synthetic response loss after commit');
    }
    return saved;
  }
}

void main() {
  late DisposablePersistenceBackend backend;
  setUpAll(() async {
    await loadWorkoutVisualFonts();
    backend = DisposablePersistenceBackend();
    await backend.start();
  });
  tearDownAll(() async => backend.stop());

  testWidgets(
    'Android and Duo schedule popup round trips, offline retry, fresh clients and isolated restart',
    (t) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final url = backend.ready['url'] as String;
        expectSync(Uri.parse(url).host, '127.0.0.1');
        expectSync(Uri.parse(url).port, isNot(8180));
        const email = 'synthetic-schedule-sync@example.test';
        const password = 'SyntheticSchedule123!';
        final ca = (await t.runAsync(() => persistenceClient(url)))!;
        final a = DigiGymApi(client: ca);
        late UserProfile user;
        await t.runAsync(() async {
          final request = await a.startRegistration(email);
          final code = File('${backend.root.path}/registration-$request')
              .readAsStringSync();
          await a.finishRegistration(
            requestId: request,
            verificationCode: code,
            password: password,
          );
          user = UserProfile(
            accountId: a.authenticatedAccountId,
            name: 'Synthetic schedule',
            email: email,
            fitnessGoal: 'Build Muscle',
          );
          await a.updateProfile(user);
          await a.updateMyWorkoutSchedule([1, 3, 5]);
        });
        final cb = (await t.runAsync(() => persistenceClient(url)))!;
        final b = DigiGymApi(client: cb);
        await t.runAsync(() => b.login(email: email, password: password));
        final sa = _Source(a), sb = _Source(b);
        final android = WorkoutScheduleController(
          accountId: user.accountId,
          dataSource: sa,
        );
        final duo = WorkoutScheduleController(
          accountId: user.accountId,
          dataSource: sb,
        );
        addTearDown(android.dispose);
        addTearDown(duo.dispose);
        await persist(t, () async {
          await android.initialize();
          await duo.initialize();
        });
        Future<void> mount(
          WorkoutScheduleController c,
          TargetPlatform platform,
        ) async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = const Size(430, 900);
          await t.pumpWidget(
            app(
              Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: WorkoutWeekView(
                    user: user,
                    controller: c,
                    clock: () => DateTime(2026, 12, 1),
                  ),
                ),
              ),
              platform: platform,
            ),
          );
          await t.pumpAndSettle();
        }

        Future<void> open() async {
          await tap(t, find.byKey(const ValueKey('workout-edit-schedule')));
          await network(
            t,
            () => find.text('Your workout days').evaluate().isNotEmpty,
          );
        }

        Future<void> save() async {
          await tap(t, find.byKey(const ValueKey('schedule-save')));
          await network(
            t,
            () => find.text('Your workout days').evaluate().isEmpty,
          );
        }

        Future<void> toggle(int day) =>
            tap(t, find.byKey(ValueKey('schedule-edit-day-$day')));
        Future<void> fresh(List<int> expected) async {
          await persist(t, () async {
            final c = await persistenceClient(url);
            try {
              final api = DigiGymApi(client: c);
              await api.login(email: email, password: password);
              expectSync(api.authenticatedAccountId, user.accountId);
              expectSync(await api.getMyWorkoutSchedule(), expected);
              expectSync(await api.getWorkoutHistory(), isEmpty);
            } finally {
              c.close();
            }
          });
        }

        await mount(android, TargetPlatform.android);
        await open();
        await toggle(0);
        await save();
        await persist(t, android.reload);
        await fresh([0, 1, 3, 5]);
        expectSync(duo.workoutDays, {1, 3, 5});
        await persist(t, duo.reload);
        expectSync(duo.workoutDays, {0, 1, 3, 5});
        await mount(duo, TargetPlatform.iOS);
        await open();
        await toggle(6);
        await save();
        await persist(t, duo.reload);
        await fresh([0, 1, 3, 5, 6]);
        await persist(t, android.reload);
        expectSync(android.workoutDays, {0, 1, 3, 5, 6});

        // The open form keeps its draft through a failed save; no false success.
        await open();
        await toggle(2);
        sb.offline = true;
        await tap(t, find.byKey(const ValueKey('schedule-save')));
        await network(t, () => duo.error != null && !duo.saving);
        expectSync(find.text('Your workout days'), findsOneWidget);
        expectSync(
          t
              .widget<CheckboxListTile>(
                find.byKey(const ValueKey('schedule-edit-day-2')),
              )
              .value,
          isTrue,
        );
        expectSync(duo.workoutDays, {0, 1, 3, 5, 6});
        sb.offline = false;
        await save();
        await persist(t, duo.reload);
        await fresh([0, 1, 2, 3, 5, 6]);

        // A committed request with a lost response is acknowledged without replay.
        await open();
        await toggle(4);
        sb.loseReply = true;
        final beforeWrites = sb.writes;
        await tap(t, find.byKey(const ValueKey('schedule-save')));
        await network(t, () => duo.error != null && !duo.saving);
        expectSync(find.text('Your workout days'), findsOneWidget);
        await save();
        await persist(t, duo.reload);
        expectSync(sb.writes, beforeWrites + 1);
        await fresh([0, 1, 2, 3, 4, 5, 6]);

        // A second device changes an already open form; the draft must not win.
        await open();
        await toggle(0);
        await persist(t, () => a.updateMyWorkoutSchedule([2, 4]));
        await tap(t, find.byKey(const ValueKey('schedule-save')));
        await network(
          t,
          () => duo.error?.contains('changed on another device') == true,
        );
        expectSync(find.text('Your workout days'), findsOneWidget);
        await fresh([2, 4]);
        await tap(t, find.byKey(const ValueKey('schedule-cancel')));
        await persist(t, duo.reload);
        expectSync(duo.workoutDays, {2, 4});
        await t.pumpWidget(const SizedBox());
        ca.close();
        cb.close();

        // Restart only the disposable services and use an empty auth/cache context.
        await t.runAsync(backend.stop);
        await t.runAsync(backend.start);
        final restartedUrl = backend.ready['url'] as String;
        await persist(t, () async {
          final client = await persistenceClient(restartedUrl);
          try {
            final api = DigiGymApi(client: client);
            await api.login(email: email, password: password);
            final restored = WorkoutScheduleController(
              accountId: api.authenticatedAccountId,
              api: api,
            );
            await restored.initialize();
            expectSync(restored.workoutDays, {2, 4});
            expectSync(await api.getWorkoutHistory(), isEmpty);
            restored.dispose();
          } finally {
            client.close();
          }
        });
        expectSync(t.takeException(), isNull);
        t.view.resetDevicePixelRatio();
        t.view.resetPhysicalSize();
      }, _LoopbackHttp());
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
