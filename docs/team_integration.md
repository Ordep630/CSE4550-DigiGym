# Team integration and nutrition compatibility

The integration worktree combines the reviewed team functionality with the
approved shared Android, iOS and Duo interface. The implementation was reviewed
as an uncommitted merge before creating the local integration checkpoint,
preserving both parent histories. No database cutover or physical-device update
is part of this integration.

## Source snapshots and merge resolution

- Branch: `isaac/team-integration`.
- Starting commit: `625937e3ba0249957bf0ae9c02d17a188ab3860b`.
- Reviewed merge parent: `5be08f5e56f78e15177722cfc902b50136de2f52`.
- FIT-117 component reference: `4d4c43742df25e897ed382bc5409345768af378c`.

The starting snapshot contains the full Duo history and the subsequent shared
login, title alignment, Workout controls and Profile background refinements.
It retains separate production and demo compositions. Personal Team settings
are absent from the committed snapshot and were not copied from the installed
demo's worktree.

| Overlapping source | Resolution |
|---|---|
| `dashboard_screen.dart` | Retain the approved Home dashboard; exclude Quick Access replacement. |
| `grocery_screen.dart` | Retain the responsive shopping workspace and existing controller interactions. |
| `profile_screen.dart` | Retain master–detail settings, forms, background corrections and demo reset support. |
| `workouts_screen.dart` | Retain swipe navigation, independent scrolling and responsive controls. |
| `meal_page.dart` | Retain the existing page and details pane; replace only recommendation-card content. |
| `workout_history_screen.dart` | Retain repository injection; incorporate history count and display the optional plan calorie estimate in saved-workout details. |
| `workout_session_controller.dart` | Retain injected repositories and recovery behavior; snapshot the new optional estimate with the session. |

The native Duo bridge, platform project, navigation geometry and four protected
screen layouts above remain identical to the starting snapshot. The team calorie
summary utility and tracker widget are retained for future placement without
inserting another card into the approved Workout layout.

## Recommended meal cards

`MealRecommendationCard` adapts FIT-117's `_MealRecommendationCard` composition:
the four meal icons, stronger name, green calorie value, macro chips, serving
description and chevron. `_MacroPill` is shared through the optional chip mode
of `MealNutritionSummary`; details pages retain their existing summary layout.
The card uses DigiGym's existing glass surfaces, typography and theme accents.
The page owns selection and route handling, including the expanded Duo details
panel. The target card, header and overall Meals layout are preserved.

Local meal recommendations remain authoritative for Meals and Groceries.
`mealFromOption` now requires an explicit ingredient catalogue and rejects
missing metadata or unsupported quantities. It never invents a Pantry category
or zero nutrient density. Server-provided meal totals remain distinct from
ingredient-level nutrient estimates. A future server-catalogue integration must
supply complete ingredient metadata before replacing local recommendations.

## Nutrition capability and date policy

The integrated client retains `MealOption`, `MealIngredientOption`,
`IngredientUnit`, `mealRecommendation.getMyMealOptions()` and all four
authenticated `foodEntry` CRUD methods. `NutritionDataSource` is an optional
injected capability of the existing production adapter. The deferred calorie
tracker requires that capability explicitly and makes no global-client calls.
At the integration checkpoint there was no Food Diary entry point. Subsequent
[Meals 2.0 development](meals_2.md) adds the standard-device production workspace,
persisted portions/plans and shared Home totals. Demo composition still does not
select the production nutrition adapter.

Food Diary Phase 1A uses the **device's current local calendar date**, matching
workout summaries and calendars. `DigiGymApi.findFoodEntries(day)` converts the
instant to local time, constructs that date's start and the next calendar date's
start independently, then sends both as UTC instants. The endpoint queries
`start <= consumedAt < endExclusive`. A meal at `2026-11-19T23:30:00-08:00` is
therefore included in November 19. Both repeated fall-back hours are included;
spring/fall days can span 23/25 hours, or 23.5/24.5 with half-hour DST changes.
Adding a fixed 24 hours or applying today's offset to another date would be
incorrect ([Dart DateTime guidance](https://api.dart.dev/dart-core/DateTime/add.html)).

`consumedAt` remains a UTC instant. Viewing existing entries after changing the
device timezone groups them in the new device timezone, just like workouts;
the original entry timezone is not persisted. No schema migration, data rewrite
or timezone package is required. Authentication, ownership and CRUD are unchanged.
The endpoint's new optional `endExclusive` parameter preserves the old UTC-day
behavior when omitted, because legacy clients supply no device-day boundaries.
The current Flutter adapter always supplies both bounds. Deploy the updated
server bindings with the updated client; an older server cannot honor the new
range. Meals 2.0 shares confirmed daily food totals with Home; workout estimates
remain separate and never alter food consumption.

Workout calorie values are estimates for the planned exercises, frozen when a
session is prepared. They are not measured expenditure or a time-proportional
estimate for a partially completed workout. Legacy workout JSON remains
readable; older records may have no estimate.

## Migration rehearsal and live data protection

Migration `20261119193954432` adds only `food_entry`, its authentication-user
foreign key and migration metadata. Generated bindings and migration files are
kept exactly as supplied by the reviewed team snapshot. Existing authentication,
profile, schedule, workout-history and streak schema definitions are unchanged.

A synthetic rehearsal created a new temporary PostgreSQL cluster on a free
loopback port, loaded definition `20261111003833247`, and seeded an auth user,
profile, completed workout, schedule and streak. Applying the new migration
preserved all five tables' seeded rows byte-for-byte at the query-result level.
An owned food entry could then be inserted. The temporary cluster was stopped.
The backend test suite also uses new temporary data directories and free ports
through `SERVERPOD_DATABASE_DATA_PATH` and `SERVERPOD_DATABASE_PORT` overrides.
Existing Serverpod configuration, PostgreSQL directories and backups are not
used or modified.

Before any separately authorized live cutover:

1. Verify the target instance and actual migration version through read-only checks.
2. Take a private logical backup outside Git and retain older backups.
3. Restore it to an isolated database and compare account UUIDs, profile links,
   schedules, history, streaks, sequences and indexes before migration.
4. Rehearse the registered migration sequence on that restored copy. Use only
   disposable accounts for login, password and food-entry tests.
5. Compare preserved rows and authentication behavior after migration.
6. Obtain approval before changing the live schema or restarting its backend.

The synthetic rehearsal does not establish the live database's current version
or replace a backup-restoration rehearsal. The live backend remains untouched.

## Validation results

| Check | Result |
|---|---|
| Complete Flutter suite | 686 passed, two existing skips. |
| Flutter app, tests, integration tests and tooling analysis | No issues (`flutter analyze lib test integration_test test_driver tool`). |
| Server and generated-client analysis | No issues. |
| Server compilation | Dart kernel compilation succeeded without starting the application server. |
| Backend suite | 40 passed in isolated synthetic databases, including authentication rejection, ownership, validation and UTC-day behavior. |
| Pixel 10 Pro emulator | Demo Debug build and presentation sequence passed; production Debug startup passed. |
| Standard iPhone 18 Pro simulator | Production Debug startup passed on a fresh simulator. |
| iPhone Duo simulator | Demo Debug build, presentation sequence and all five live native poses passed. |

Both native demo presentation runs required manual credentials, rejected an
incorrect password, opened the five tabs, saved a workout to reach 13 sessions
and a four-day streak, retained data across logout/login, then reset to 12
sessions and a three-day streak. Both recorded zero HTTP-client constructions
and left the real Serverpod client uninitialized.

The live Duo check observed closed portrait, both closed landscapes, expanded
portrait and expanded landscape using Device Hub's real fold/rotate controls.
For each pose it checked current native geometry, vertical/bottom navigation
selection, meal details and all five tabs. The opt-in
`--dart-define=DEMO_VERIFY_DUO_POSES=true` step in the existing native demo test
waits for these Device Hub changes. It releases the earlier orientation probe's
temporary lock first; this does not change application orientation policy.
Responsive widget/golden tests additionally cover independent scrolling,
selection retention, Light/Dark appearance and enlarged text. Only Meals-card
and History-count baselines changed; unrelated visual references are preserved.

Production startup checks initialized the real client, displayed the real Login
screen and confirmed the demo root was absent. Their build-only `SERVER_URL`
override points at an unavailable loopback port, preventing contact with the
existing backend. Live-account end-to-end login was not performed. Authentication
and issued-session behavior were tested with synthetic backend accounts instead.
Physical-device installation, signing and the installed demo were not changed.

Workspace-wide `flutter analyze` also visits the unchanged backend workspace
manifest. It reports one existing informational `package_names` lint because
`digigym_backend/pubspec.yaml` uses `name: _`. This integration leaves that
unrelated manifest unchanged.

## Reviewed file inventory

The following 70 reviewed project files are included in the local integration
checkpoint. Runtime screenshots, build outputs, temporary databases and test
failure images are outside the repository.

- `digigym_backend/digigym_backend_client/lib/src/protocol/client.dart`
- `digigym_backend/digigym_backend_client/lib/src/protocol/meal/ingredient_unit.dart`
- `digigym_backend/digigym_backend_client/lib/src/protocol/meal/meal_ingredient_opt.dart`
- `digigym_backend/digigym_backend_client/lib/src/protocol/meal/meal_options.dart`
- `digigym_backend/digigym_backend_client/lib/src/protocol/nutrition/food_entry.dart`
- `digigym_backend/digigym_backend_client/lib/src/protocol/protocol.dart`
- `digigym_backend/digigym_backend_server/lib/src/generated/endpoints.dart`
- `digigym_backend/digigym_backend_server/lib/src/generated/meal/ingredient_unit.dart`
- `digigym_backend/digigym_backend_server/lib/src/generated/meal/meal_ingredient_opt.dart`
- `digigym_backend/digigym_backend_server/lib/src/generated/meal/meal_options.dart`
- `digigym_backend/digigym_backend_server/lib/src/generated/nutrition/food_entry.dart`
- `digigym_backend/digigym_backend_server/lib/src/generated/protocol.dart`
- `digigym_backend/digigym_backend_server/lib/src/generated/protocol.yaml`
- `digigym_backend/digigym_backend_server/lib/src/meal/ingredient_unit.spy.yaml`
- `digigym_backend/digigym_backend_server/lib/src/meal/meal_ingredient_opt.spy.yaml`
- `digigym_backend/digigym_backend_server/lib/src/meal/meal_option_data.dart`
- `digigym_backend/digigym_backend_server/lib/src/meal/meal_options.spy.yaml`
- `digigym_backend/digigym_backend_server/lib/src/meal/meal_recommendation_endpoint.dart`
- `digigym_backend/digigym_backend_server/lib/src/meal/meal_recommendation_service.dart`
- `digigym_backend/digigym_backend_server/lib/src/nutrition/food_entry.spy.yaml`
- `digigym_backend/digigym_backend_server/lib/src/nutrition/food_entry_endpoint.dart`
- `digigym_backend/digigym_backend_server/migrations/20261119193954432/definition.json`
- `digigym_backend/digigym_backend_server/migrations/20261119193954432/definition.sql`
- `digigym_backend/digigym_backend_server/migrations/20261119193954432/definition_project.json`
- `digigym_backend/digigym_backend_server/migrations/20261119193954432/migration.json`
- `digigym_backend/digigym_backend_server/migrations/20261119193954432/migration.sql`
- `digigym_backend/digigym_backend_server/migrations/migration_registry.txt`
- `digigym_backend/digigym_backend_server/test/integration/food_entry_test.dart`
- `digigym_backend/digigym_backend_server/test/integration/test_tools/serverpod_test_tools.dart`
- `digigym_backend/digigym_backend_server/test/unit/meal_recommendation_service_test.dart`
- `docs/team_integration.md`
- `integration_test/offline_demo_test.dart`
- `lib/models/meal.dart`
- `lib/models/meal_option_mapping.dart`
- `lib/models/workout_plan.dart`
- `lib/models/workout_record_details.dart`
- `lib/screens/calorie_tracker_screen.dart`
- `lib/screens/meal_page.dart`
- `lib/screens/workout_history_screen.dart`
- `lib/services/digigym_api.dart`
- `lib/services/nutrition_data_source.dart`
- `lib/services/serverpod_digigym_data_source.dart`
- `lib/services/workout_calorie_summary.dart`
- `lib/services/workout_session_controller.dart`
- `lib/utils/workout_calories.dart`
- `lib/widgets/meal_nutrition_summary.dart`
- `lib/widgets/meal_recommendation_card.dart`
- `lib/widgets/workout_calorie_tracker.dart`
- `test/dashboard_information_dialogs_test.dart`
- `test/duo_landscape_test.dart`
- `test/goldens/duo_meals_inner_landscape_dark.png`
- `test/goldens/duo_meals_inner_landscape_light.png`
- `test/goldens/fit115_workout_history_dark_android.png`
- `test/goldens/fit115_workout_history_dark_iOS.png`
- `test/goldens/fit115_workout_history_light_android.png`
- `test/goldens/fit115_workout_history_light_iOS.png`
- `test/goldens/meal_cards_dark_android.png`
- `test/goldens/meal_cards_dark_iOS.png`
- `test/goldens/meal_cards_light_android.png`
- `test/goldens/meal_cards_light_iOS.png`
- `test/goldens/remaining_dark_baseline_meals_android.png`
- `test/goldens/remaining_dark_baseline_meals_iOS.png`
- `test/goldens/remaining_light_meals_android.png`
- `test/goldens/remaining_light_meals_iOS.png`
- `test/meal_option_mapping_test.dart`
- `test/meal_recommendation_card_test.dart`
- `test/meals_groceries_screen_test.dart`
- `test/nutrition_injection_test.dart`
- `test/remaining_theme_visual_test.dart`
- `test/workout_calories_test.dart`
