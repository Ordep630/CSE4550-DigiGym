# Offline demo

The dedicated entry is `lib/main_demo.dart` with the compile-time option
`--dart-define=DIGIGYM_DEMO_BUILD=true`. Normal `lib/main.dart` still uses real
authentication. Separate Android/iOS flavors, application identifiers, signing,
and standalone installation are later work.

`--dart-define=DIGIGYM_DEMO_DATE=yyyy-MM-dd` chooses the presentation date. The
default is 2026-11-17 at local noon. The same advancing presentation clock drives
schedules, calendar activity, streaks, progress dates, and new history timestamps.
Workout elapsed time uses the existing independent monotonic timer.

Profile, history, schedule choices, workout drafts, confirmation preferences,
and groceries are in memory. They survive tab navigation, folding, rotation,
and background/resume while the process remains alive. A terminated and
relaunched application starts from the deterministic baseline. Only appearance
persists, under the `digigym.demo.v1.` namespace, separately from normal settings
and authentication keys.

Profile has a dedicated DEMO CONTROLS section with Reset Demo in place of Log Out.
Confirmation warns when a current workout will be discarded. Reset retires the
old repository and stores before yielding, restores the configured presentation
date, creates a fresh Home/controller subtree, and returns to Home. Profile
edits, history changes, purchases, custom groceries, drafts, and confirmation
preferences are cleared. The baseline is Demo User, 12 historical workouts,
three consecutive completion days ending yesterday, no completion today, and
Sunday/Tuesday/Thursday workout choices. Full reset selects and persists Dark
Mode. It never reads or clears real credentials or changes backend records.

Notifications and Help & Support retain the application's explicit Coming Soon
presentation. Password changes are absent because this is a synthetic local
profile. Demo operations never fall back to Serverpod.

## Verification

The Flutter unit/widget suite covers the complete local interaction sequence,
same-day saves, duplicate finish taps, overtime, discard, running/paused reset,
stale profile callbacks and writes, appearance ordering, cold environment
recreation, and all five Duo poses. Existing production authentication and
visual references remain regression checks.

`integration_test/offline_demo_test.dart` calls the actual guarded demo entry
point with the real device clock and plugins. HTTP client construction is
forbidden throughout the presentation. `test_driver/offline_demo.dart` saves
native screenshots and a verification summary outside the repository, using
the `DIGIGYM_DEMO_ARTIFACTS` environment variable.

Example device run (use an available simulator/emulator ID):

```sh
DIGIGYM_DEMO_ARTIFACTS=/private/tmp/digigym-demo-review \
flutter drive --no-pub --driver test_driver/offline_demo.dart \
  --target integration_test/offline_demo_test.dart \
  --dart-define=DIGIGYM_DEMO_BUILD=true -d DEVICE_ID
```

The presentation sequence passed on the Pixel 10 Pro emulator, iPhone 18 Pro
simulator, and the Duo's outer display in portrait/landscape. Device Hub's
desktop controls were unavailable, so actual unfolding/inner-display rotation
was not verified in this run. Open landscape, open portrait, and all closed
layouts were covered by widget tests. Physical-device Airplane Mode testing
and standalone demo packaging remain later work.

## Phase 3B files

Created:

- `lib/widgets/demo_reset_card.dart`
- `test/demo_interactive_test.dart`
- `test/demo_reset_test.dart`
- `test/support/demo_harness.dart`
- `integration_test/offline_demo_test.dart`
- `test_driver/offline_demo.dart`
- `docs/offline_demo.md`

Extended without discarding the Phase 3A foundation:

- `lib/demo/demo_app.dart`
- `lib/demo/demo_clock.dart`
- `lib/demo/demo_environment.dart`
- `lib/demo/offline_demo_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/profile_screen.dart`
- `lib/services/digigym_data_source.dart`
- `lib/services/serverpod_digigym_data_source.dart`
- `lib/services/workout_schedule_controller.dart`
- `lib/widgets/workout_schedule_editor.dart`
- `lib/widgets/workout_session_controls.dart`
- `pubspec.yaml` and `pubspec.lock` (Flutter SDK integration-test tooling only)
