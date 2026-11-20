# Meals 2.0 — Android nutrition workspace

This implementation extends the authenticated production app on
`isaac/team-integration`, starting at `32094667f3297fd54f7b00539d9bf859ed9bb552`.
It is uncommitted review work. The protected development database has not been
migrated or used for validation. Existing real accounts need the matching backend
and approved migrations before these features can persist data.

## Working features

- Food Diary, Discover and My Plans share a tap/swipe tab controller. Section and
  scroll state survive tab changes; the Android bottom navigation is unchanged.
- Food Diary reads persisted entries for a selected device-local date. It supports
  manual/recent/recommended food selection, portion and nutrition editing,
  category/date/time selection, saving, deletion confirmation and daily subtotals.
- Breakfast, Lunch, Dinner and Snacks are explicit categories. Older entries with
  no category appear under Unassigned until the user categorizes them.
- Discover keeps the approved recommendation-card widget and meal-details flow.
  Log Meal and Add to Plan use the same portion editor and calculation rules.
  Recommended meals, recent foods and custom foods are locally searchable.
- My Plans supports named plan creation, rename, duplicate, delete, seven-day
  editing, categorized items, adjustable portions, planned macros/calories and
  comparison with the profile-derived target. Log This Meal creates a separate
  consumed snapshot; Logged today discourages accidental repeats.
- Home and Food Diary observe the same account-scoped controller. Home's existing
  calorie card shows confirmed consumption with its target caption; viewing an
  older diary date does not replace Home's today total. Workout expenditure
  estimates do not increase the food allowance.

The new workspace is injected into standard-device production composition.
Existing Duo and offline-demo composition remain on their approved Meals UI.
No Swift/UIKit, signing, navigation geometry or platform configuration changed.

## Data and calculation contract

`FoodEntry.calories` and the three nullable gram fields describe the **total
logged portion**. `FoodEntry.portion` stores an independent JSON `FoodPortion`
snapshot containing selected quantity/unit, reference quantity/unit, reference
calories/macros, description and optional source ID/type. History does not depend
on a mutable recipe, catalogue item or plan row.

`digigym_nutrition` is a pure Dart workspace package used by both Flutter and the
server. The backend derives all stored totals from the reference snapshot and
rejects a caller's calorie value if it disagrees. Calories are rounded once per
logged entry; macros retain their numeric precision until display. Repeated edits
start from the original reference, avoiding cumulative display-rounding errors.
Label calories remain independent of 4/4/9 macro estimates.

Supported units are servings, pieces, grams, weight ounces, milliliters and
explicitly US cups. Only g/oz and ml/US-cup conversions are automatic. A piece,
serving, mass and volume are not interchangeable without documented food-specific
metadata. Invalid/nonfinite/negative amounts, nonpositive quantities, excessively
large values and missing names are rejected on both sides.

Unknown macros remain null. Daily summaries show known grams plus an unknown
indicator, rather than converting missing information to zero. Empty diaries
correctly total zero. Legacy entries keep their IDs, owners, timestamps and
calories; an unknown original serving is described as a previously logged portion.
Omitted new fields on legacy update requests preserve an existing snapshot.
Changing calories alone cannot silently desynchronize a portion-backed record,
and partially supplied edits cannot erase previously known macros.

The Phase 1A date contract is unchanged: the device constructs the selected local
midnight and **next calendar midnight independently**, then sends UTC instants for
`start <= consumedAt < endExclusive`. It never adds a fixed 24 hours. Legacy calls
without an end retain UTC-day behavior. Current-device timezone grouping also
applies after travel; resume refreshes the selected calendar label and Home's day.

## Authentication, retries and failure handling

Every endpoint requires Serverpod authentication. Food queries and writes are
owner-filtered; all plan/item operations verify the plan's owner. No owner ID
supplied by a Flutter form is trusted. Backend tests reject cross-user access to
every plan/item operation and food CRUD.

An account-scoped controller owns caches, cancels stale searches and ignores old
date/library responses. Logout waits for an in-flight mutation, then disposes the
cache. Account changes immediately hide the previous account's data. Normal
production authentication and Serverpod initialization remain in place.

Food forms retain edits on failed requests and close only after successful writes.
A mutation guard prevents repeated taps. A stable per-form request ID plus the
unique owner/request index makes food-create retries atomic and returns the
original snapshot; key reuse with another payload is rejected. A refresh failure
after a successful write reports that distinction, without presenting a failed
write or encouraging duplicate resubmission. Previous rows retain scroll extent
during refresh, while stale totals are marked unavailable.

## Backend changes and deployment boundary

New migration: **`20261120104325245`**.

- Adds nullable `proteinGrams`, `carbohydrateGrams`, `fatGrams`, `portion`,
  `mealCategory` and `requestId` to `food_entry`, plus owner/date and owner/request
  indexes. Legacy null request IDs remain valid under the unique index.
- Adds user-owned `meal_plan` and its `meal_plan_item` child table, with owner and
  plan/day indexes and cascading foreign keys. Plan items store nutrition
  snapshots separately from consumed food.
- Historical migration files were not edited. Server/client bindings and test
  helpers were regenerated with the existing Serverpod 4.0.2 tooling; a second
  generation produced no drift.

`foodEntry` retains its four original CRUD calls with optional new arguments and
adds `recentFoods`. New `mealPlan` methods are `listPlans`, `createPlan`,
`renamePlan`, `deletePlan`, `duplicatePlan`, `items`, `addItem`, `updateItem`,
`deleteItem` and `logItem`. `foodSearch.search` is authenticated and optional.

Fresh-schema and upgrade rehearsals passed in a newly initialized disposable
PostgreSQL cluster. The upgrade chain was:

`20261111003833247` → pending FIT-108 `20261119193954432` → Meals 2.0
`20261120104325245`.

Synthetic auth users, SDK profiles, fitness profiles, workouts, schedules and
streaks compared identically before/after. Two legacy food rows retained all
original values and gained null fields; legacy insertion still worked. Fresh
installation created the three nutrition tables. The rehearsal tool always
creates and stops its own temporary cluster:

```sh
# From digigym_backend/digigym_backend_server; use the installed PostgreSQL bin dir.
PG_BIN=/path/to/postgresql/bin python3 tool/nutrition_migration_rehearsal.py
```

No live migration/cutover is authorized by this implementation. Deploy matching
server/client code and rehearse the actual environment's outstanding chain before
requesting separate approval to migrate the protected database. Live persistence
for existing real accounts has not been verified.

## Optional external search and groceries

The USDA FoodData Central adapter lives behind the backend. Configure
`usdaFoodDataCentralApiKey` in the server's private password configuration when
separately ready; no key was added or requested here. Missing configuration,
timeouts, malformed responses, rate limits and empty results leave local search
and manual entry usable. The key is sent in a header, never in Flutter or a URL.

The adapter uses Foundation/SR Legacy nutrient snapshots per 100 g, preserves FDC
provenance and nullable macros, and does not invent cup/piece weights or derive
missing calories. It uses frontend debounce, per-user throttling, bounded public
result caching, request/response limits and a process-local hourly budget. Before
multi-process deployment, centralize quota accounting for a shared egress IP.
Provider parsing, header handling and failures passed local HTTP-fixture tests;
live USDA responses remain unverified because no credential is configured.

USDA documents its default per-IP quota, attribution request and CC0 data in the
[FoodData Central API guide](https://fdc.nal.usda.gov/api-guide/). Header-based
credentials are documented by [api.data.gov](https://api.data.gov/docs/developer-manual/).

Grocery generation is deferred behind `MealPlanGroceryAdapter`. Existing grocery
aggregation needs complete ingredient IDs, quantities, units and categories;
nutrition-only plan snapshots cannot supply those honestly. No existing list is
overwritten and unknown ingredients are not invented as Pantry items.

## Visuals and validation

The supplied 1254×1254 RGBA flame already had transparency and was copied exactly
to `assets/images/nutrition_flame.png`. Its source and bundled bytes match. The
reusable progress card uses one watermark, a restrained warm glow, pearl/graphite
glass, Doto consumed calories, an animated capped orange bar and truthful
remaining/over-goal labels. Goal and diet labels come from the signed-in profile.

Actual Pixel 10 Pro Android emulator screenshots cover Food Diary, Discover and
My Plans in Light and Dark, plus the weekly editor. Screenshots were inspected
after waiting for tab transitions to settle. They preserve green recommendation
icons/chips and bottom navigation; the supplied Duo imagery informed the glass
and typography rather than changing Android into a two-column/side-nav layout.
Review captures/logs are kept outside the checkout.

Final validation:

- Android/shared Flutter regression selection: **470 passed, 2 existing skipped**
  across 52 files. Duo/iOS-specific and unrelated golden suites were excluded.
- Complete backend suite: **63 passed** in a separate disposable database,
  including legacy/local-day/DST, account isolation, nutrition, plan and provider
  tests. The test database was stopped afterward.
- Dart formatting verification and Flutter app/test/integration analysis passed.
  Server, generated client and shared nutrition package analysis found no issues.
- Production Android Debug APK built successfully. Existing Gradle/plugin
  future-compatibility warnings did not prevent the build.
- One native end-to-end Android scenario passed against the isolated synthetic
  API with real manual SDK login: diary CRUD, dates, recommendation logging,
  plan creation/portion storage, planning vs consumption, local-search fallback,
  five main tabs and logout/login persistence.
- A normal `lib/main.dart` APK was installed over the emulator app without
  clearing storage, force-stopped and relaunched. Authentication restored and
  Home/Diary both reloaded the persisted 2385 Cal for that synthetic account.
  Balanced Week and its 960 Cal planned portion also reloaded, including the
  Logged today state.

All temporary validation APIs/databases and the emulator started for this work
were stopped after capture. Existing backend processes were left untouched.

No iOS simulator, Duo-specific test, physical-device deployment, offline-demo
sync, live database operation or protected-worktree modification was performed.

## Main source locations

- `lib/screens/nutrition_workspace.dart`, `food_entry_editor.dart`,
  `meal_plan_editor.dart`: Meals UI and workflows.
- `lib/widgets/daily_calorie_progress_card.dart`: reusable progress/macros.
- `lib/models/nutrition.dart`, `lib/services/nutrition_controller.dart`,
  `nutrition_workspace_data_source.dart`: snapshots, shared daily state and
  optional production repository capability.
- Existing `main.dart`, Home, dashboard, Meals/details and Serverpod adapter/API
  contain the limited composition/action wiring.
- `digigym_backend/digigym_nutrition/`: shared pure Dart rules.
- Server `lib/src/nutrition/`: source schemas, endpoints, validation and provider;
  `migrations/20261120104325245/`: additive migration and fresh definition.
- New nutrition controller/math/widget/provider/backend tests and opt-in Android
  integration workflow protect the implementation. Native test-host and schema
  rehearsal tools use explicitly isolated synthetic databases only.
