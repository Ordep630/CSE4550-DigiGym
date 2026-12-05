# Verification and reproducibility status

## Stage 1–2 evidence

| Area | Evidence | Limit |
| --- | --- | --- |
| Stage 1 synchronization | 82 focused tests passed across the eight files below; focused analysis and formatting passed | Fake repositories/widget tests, not a new physical-device or live-database acceptance run |
| SDK/dependency configuration | Reviewed Flutter 3.47.5 / Dart 3.13.4, Serverpod 4.0.2 package/source configuration, relative package paths and lockfiles | A fresh machine must install its own SDKs and restore packages |
| Startup flags and authentication | Checked against cached Serverpod 4.0.2 source: `--no-docker`, `--no-flutter`, automatic startup migrations, required auth keys, development console codes | No backend was started during Stage 2; later isolated checks are described below |
| Database compatibility | Existing immutable unified/account-persistence artifacts and historical isolated upgrade evidence | No database, migration or user-record operations in Stage 2; arbitrary deployed schemas are not certified |
| Docker | Static packaging review and read-only daemon availability check | Daemon unavailable; no build or runtime verification |
| Physical devices | Launch URL shapes and native project requirements documented | Signing, platform networking and a clean-install run were not rehearsed in Stage 2 |

## Focused frontend regression command

From the checkout root, after dependency restoration:

```sh
flutter test --no-pub   test/nutrition_goals_sync_conflict_test.dart   test/meal_plan_refresh_test.dart   test/account_document_storage_test.dart   test/nutrition_goal_preferences_test.dart   test/nutrition_goals_settings_test.dart   test/nutrition_workspace_test.dart   test/duo_plan_meal_inline_editor_test.dart   test/duo_meals_posture_navigation_test.dart
```

These cover explicit goals reconciliation, revision/account races, durable-copy preservation, failures, remote plan/item changes, in-flight editor guards, and Android/Duo navigation. They use fake repositories rather than the developer's database. The Stage 1 correction also updates the obsolete Recommended-tab assertion in the existing workspace test.

Focused analysis and formatting can target the changed synchronization source/tests. Do not reformat unrelated application files as a documentation check.

## Backend tests

Backend unit tests can be selected without starting a development server, for example:

```sh
cd "$DIGIGYM_ROOT/digigym_backend/digigym_backend_server"
dart test test/unit/nutrition_service_test.dart
```

Check the file exists before using a test command with a different checkout. Serverpod integration tests can initialize `.serverpod/test/pgdata`; the HTTP persistence fixture also launches explicitly isolated PostgreSQL/Serverpod processes and has macOS-specific temporary-directory guards. Review those fixtures and use only synthetic disposable targets. They are not read-only checks and must never be repointed at development or presentation account data.

The checked-in generated contracts can be analyzed after workspace dependencies are restored. Regeneration or migration creation is not required merely to run unchanged application source.

## Stage 2 checks

The completion report records dependency restoration, example-configuration validation, local Markdown link/anchor checks, changed-file scans for private values and personal paths, whitespace checks, and before/after fingerprints for Stage 1 source/tests and backend schemas/contracts. No SDK upgrade, app build, simulator launch, database operation or service restart is part of those checks.

For a new deployment, rehearse setup in a separate environment and perform manual acceptance on supported devices. The later local checks below do not establish fresh-machine, physical-device, visual, or production-deployment approval.

## Stage 4–4B acceptance and inherited test debt

The locked dependencies were restored successfully in an isolated checkout without changing versions or lockfiles. Backend verification passed 156 unit/integration tests using only disposable PostgreSQL 16 storage and synthetic accounts. The actual backend entry point initialized a fresh canonical schema and returned healthy API/liveness/readiness/startup responses. No live database was used. The external USDA live-key smoke test was not run; provider fixtures were tested instead.

The initial broader frontend run recorded 1,393 passes, two skips, 336 assertion failures, and one additional stalled lifecycle test; the run was interrupted after reproducing the stall. Two additional real-HTTP UI failures resulted from editing Nutrition Goals before its guarded entry refresh completed. Their readiness wait retains the save and fresh-client retrieval assertions; both Android and Duo cases then passed against the disposable backend.

The other 334 failures reproduced on published baseline `d8ce734789877c9a5aac73ceedbc6876de05c4c6`. Stage 4B grouped their first recorded causes as follows:

| Recorded cause | Tests | Interpretation |
| --- | ---: | --- |
| Earlier UI, behavior, or theme expectations | 268 | Includes retired labels/cards, earlier Android-only exclusions, button types, colors, and superseded recovery expectations. Reconcile each with the approved current behavior. |
| Catalogue and persisted-fixture assumptions | 18 | Older fixtures expect an empty library, 90 catalogue entries, or no upgrade from catalogue versions 1/2. Current defaults contain 113 entries and retain the version-3 migration behavior. |
| Golden or protected-region pixel comparisons | 30 | Historical image/region references need individual visual review; do not regenerate them automatically. |
| Geometry/viewport assertions | 8 | Numeric font, placement, or bounds comparisons. No runtime overflow exception was recorded in this run; this does not establish visual approval. |
| Synchronous schedule lifecycle notifications | 10 | A real `setState during build` path when a shared controller has a missing/unavailable account. Stage 4C corrects this trigger, as described below. |

These are historical run counts, not a claim that exactly 334 tests still fail after the focused corrections. A failed early assertion can mask later checks. The full suite has not been rerun to green, and an inherited failure is not automatically harmless. Preserve the tests and goldens until their expectations can be reconciled individually; do not weaken assertions or restore retired UI to make the suite pass.

Stage 4B also compiled an Android production-flavor debug APK and an unsigned production-flavor iOS simulator app from the exact candidate in a disposable checkout. Neither was installed or launched, and no checked-in source or dependency lock required alteration. Android used Gradle 9.3.1/AGP 9.1.0 with Android Studio JBR 25.0.3 and Java/Kotlin target 17; a standalone registered JDK 17 was not found. iOS used Xcode 27.2 and Swift Package Manager. The future Kotlin-plugin migration warning is not a failure of this current build. These results do not certify a signed physical/release build, release networking, Docker, or fresh-machine setup.

## Stage 4C lifecycle corrections

The shared Workout schedule's mount refresh now runs after the mounting frame. It checks the widget remains mounted, the account key is unchanged, and the same account-bound controller is still injected. Owned controllers use their existing initialization rather than starting a second mount refresh; an in-flight shared load retains the controller's existing coalescing behavior. Schedule persistence and authentication are unchanged.

The inherited logout/login test stalled before logout, while its first schedule save awaited an unmocked native secure-storage read. It now uses the existing test-only, in-memory storage helper scoped to that test and removed at teardown. All original logout, login, restoration, and account-isolation assertions are retained.

| Focused Stage 4C verification | Passed |
| --- | ---: |
| Workout initialization: missing/unavailable account, authenticated refresh, rebuilds, owned initialization, coalesced loading, account guards, and disposal | 8 |
| Original logout/login/account-restoration lifecycle test | 1 |
| Original ancestor-build/navigation-clearance regression | 1 |
| Existing shared schedule synchronization, including Android and three Duo postures | 9 |
| Stage 1 synchronization command above | 82 |
| **Total** | **101** |

All 101 focused tests passed. Targeted Dart analysis, changed-file formatting, and Git whitespace checks passed. No backend, database, dependency, generated-contract, or layout changes were required.

To repeat the lifecycle checks in addition to the 82-test command above:

```sh
flutter test --no-pub test/workout_initialization_test.dart test/workout_schedule_sync_test.dart
flutter test --no-pub test/workouts_screen_test.dart --plain-name 'real shell lifecycle isolates account schedules across logout login and app restoration'
flutter test --no-pub test/main_screen_theme_test.dart --plain-name 'workout glass is not cut off at the navigation safe-area boundary'
```

The verified lifecycle blockers are addressed for source-checkpoint and curated-packaging review. The historical assertion/golden debt remains documented; this is not an all-green frontend-suite claim. The focused correction does not replace supported-device visual acceptance or the separately documented release/deployment checks. The Stage 4B native compilations preceded this small Dart lifecycle correction and were not repeated in Stage 4C.
