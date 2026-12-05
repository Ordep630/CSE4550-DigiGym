# Local account persistence — implementation and activation

> Historical implementation/activation-planning record from November 30. Status
> statements, the original feature-scope limits and the verification table below
> describe that checkpoint, not the current delivery candidate. For current
> instructions use [developer setup](../../../../docs/developer_setup.md),
> [database setup](../../../../docs/database_setup.md), and
> [known limitations](../../../../docs/known_limitations.md). The current source
> includes session/checklist persistence and explicit Nutrition Goals resolution.
> The variables in historical commands are operator-provided placeholders, not
> authorization to run them against an existing database.

Prepared 2026-11-30 in `isaac/duo-main-integration-20261127`, based on protected
checkpoint `9eb3cd9724f3b5a014ad1e718b24851da24914c3`.
No commit, active-database migration, production test-data write, service restart,
or Flutter reload has been performed. This document is not activation permission.

## Implemented paths

- Authentication: Genesis's typed invalid-credentials handling, exact approved
  message, existing profile recovery/registration/verification/session handling.
- Nutrition: `fdcId` RPC/JSON fields and regenerated Serverpod 4.0.2 protocols.
  `FoodEntry.fdcId` uses `column=foodId`: the existing nullable bigint column and
  all existing values remain unchanged. USDA portions retain their original
  `sourceType`/`sourceId`; only verified USDA IDs populate `fdcId`. No gram/mL
  conversions, invented nutrients, ranking changes, or old Calorie Tracker UI.
- Meal plans: existing plan/item/log APIs retained. Optional ingredient snapshots,
  retry IDs, and durable creation/copy/insertion receipts added. Receipts survive
  deletion so retries cannot recreate deleted entities. Active selection is now
  an account document. Exact legacy custom-recipe ingredients are frozen into
  owned planned meals during recipe adoption/removal when reference bases match.
- Workout plans: existing version-1 controller documents preserve plan/day names,
  stable exercise/row IDs, seven days, supported rest/timing prescriptions and
  active selection. Do Today is stored under its original account/local date,
  without changing schedules, execution eligibility, completion/history or the
  catalog/recommendations. Prescription weights are not invented where the
  existing model has no weight field; existing detailed execution records remain.
- Groceries: original generated/custom rows, personal library, quantities/units,
  purchases, saved lists, contribution metadata and removals are preserved in
  their existing serialized document. Default library seeding stays additive;
  library defaults never become shopping-list entries automatically.
- Recipes: immutable IDs, names, serving/nutrition/ingredient snapshots and unknown
  nutrients are preserved. Exact duplicate snapshots can be reused; failed saves
  retain their identity. Deleting a reusable recipe does not remove frozen plan
  ingredients. Existing recipe editing remains the existing snapshot/edit flow;
  no new recipe-management screen was introduced.
- Existing nutrition-goal overrides and independent recommendation-visibility
  choices also use account persistence. Profile attributes continue using the
  existing Profile API.

## Storage and synchronization contract

`AccountDataEndpoint.read/write` adds two authenticated operations, reusing the
existing Serverpod auth UUID and PostgreSQL transaction conventions. The caller's
expected account must match the authenticated account; it never chooses another
owner. New `AccountDocument`, server-only `AccountMutation`, and `AccountWriteResult`
models provide owner/namespace uniqueness, monotonically increasing revisions,
compare-and-swap writes, account-row serialization and durable mutation receipts.

`AccountDocumentStorage` is injected by normal authenticated `DigiGymApp` startup
into the existing controllers. It keeps the original secure-storage keys/formats
as cache/fallback and writes an outbox before requests. Grocery snapshots are also
journaled before waiting on earlier network saves. Confirmed server state is
canonical; stale writes, regressed revisions, unexpected missing documents and
conflicting legacy imports never silently replace it or erase local copies.

First adoption imports an existing local document only when that account's server
document is absent, or recognizes an identical already-imported document. Different
legacy versions are preserved and require review rather than automatic merging,
which could resurrect deleted records. Interrupted overlapping edits can likewise
require review. Do not delete these secure-storage recovery keys:

- `<original-key>.pending.v1.<namespace>` — unconfirmed operation/receipt identity.
- `<original-key>.draft.v1.<namespace>` — latest queued/unconfirmed complete snapshot.
- `<original-key>.legacy.v1` and numbered legacy/conflict copies — preserved versions.
- `<original-key>.server.v1.<namespace>` — confirmed revision metadata.

No conflict-resolution UI or last-writer-wins merge was added. Resolve actual
conflicts through an explicit reviewed choice, not by clearing keys or restarting
with empty data. Account documents currently accept up to 200,000 UTF-8 bytes to
fit the existing request envelope. Larger documents remain local/outboxed and are
not silently trimmed; review transport/configuration needs before adopting them.

## Forward-only migration chain

Keep every historical migration and the unified/guarded repair artifacts intact.
The only registry changes are these appended migrations:

1. `20261130160515930-account-persistence`: creates `account_document` and
   `account_mutation` with ownership FKs/indexes; adds nullable
   `meal_plan_item.recipeSnapshot`.
2. `20261130162711923-plan-request-identities`: adds nullable request IDs and
   unique `(authUserId, requestId)` / `(planId, requestId)` indexes.

The generator's generic unique-index warnings were reviewed: these request-ID
columns are newly added and nullable, so existing rows initially contain NULL;
PostgreSQL permits multiple NULL entries in these indexes. No DROP, TRUNCATE,
column rename, nutrition backfill, or rewrite of existing user values is included.
The unified full schema grows from 44 to 46 public tables. Yoni's replacement
`20261128201211673` migration is neither imported nor applied. The physical
`foodId` column is intentionally retained through a supported model mapping.

## Focused isolated verification

All testing uses marked disposable `/private/tmp/digigym-persistence-*` or existing
isolated test-fixture directories and synthetic accounts, never the presentation
runtime/passwords/database. The HTTP fixture refuses arbitrary storage paths.

- `test/integration/account_persistence_test.dart`: ownership/account switching,
  concurrent imports, CRUD snapshots, durable retries/deletion protection,
  original units/unknown macros, legacy ingredient freezing and FDC identity.
- `test/account_document_storage_test.dart`: original-key adoption, fresh empty
  caches, stale writes, lost responses, offline recovery, queued-edit durability,
  conflicts/deletion protection, recipes, groceries and account preferences.
- `test/account_persistence_http_test.dart`: actual generated HTTP client and
  production Flutter API/controller adapters; registration/verification/login,
  duplicate-account protection, a canonical-baseline database upgrade with
  existing food/plan/item/history records preserved, new data, second fresh
  clients/caches, and two disposable backend/PostgreSQL restarts with the same
  persistent PGDATA. Postmaster start times change while records remain.
- Focused login widget, food API/DST boundaries, plan-item logging, Edit Food
  folded/unfolded, USDA parser and search-provider regression tests.

Result: 60 distinct focused tests passed across the nine listed test files;
focused analysis of all changed non-generated Dart files found no issues.
Generated protocols were regenerated reproducibly with Serverpod 4.0.2.

Existing models/endpoints are reused rather than replacing the UI/data paths.
No live USDA request was made with the real key; provider contract tests use
synthetic responses. No active UI/backend success is inferred from these tests.

| Feature | Implemented | Isolated verified | Active-backend verified |
| --- | --- | --- | --- |
| Genesis login handling / normal auth | Yes | Yes | Pending rollout/UI check |
| fdcId and existing food logging/history | Yes | Yes | Pending matching runtime |
| Meal plans, active selection, ingredients | Yes | Yes | Pending schema/adoption |
| Custom workouts, active selection, Do Today | Yes | Yes | Pending schema/adoption |
| Groceries, purchases and saved lists | Yes | Yes | Pending schema/adoption |
| Custom recipes and original units | Yes | Yes | Pending schema/adoption |
| Nutrition targets / recommendation visibility | Yes | Yes | Pending schema/adoption |

## Approval-gated presentation activation

Do not run the following steps until the user explicitly authorizes the active
migration and coordinated presentation-backend activation.

Verified non-secret runtime coordinates:

- Configuration directory:
  `$DIGIGYM_RUNTIME`.
- API port 8180; database `digigym_development`, existing PostgreSQL port 55433
  and its configured Unix socket. PostgreSQL must not be restarted/reset.
- This runtime's `migrations` link already points to this integration worktree.
- Running backend source is this worktree's server `bin/main.dart`, using the
  backend workspace package configuration, development mode and server ID
  `integrated-duo-main-20261128`. Existing startup has no apply-migrations flag.
- Keep `config/passwords.yaml`, USDA `nutritionApiKey` and every other runtime
  setting exactly where they are; never print them or copy them into Git.

Procedure after authorization:

1. Follow the read-only preflight in `../unified-schema/README.md`: confirm target
   identity, PostgreSQL/Serverpod versions, recorded module versions and exact
   columns/indexes/constraints. Expect the canonical unified baseline and the
   existing nullable bigint `food_entry.foodId`. If the actual schema/history is
   different, stop and prepare a separate plan; do not guess, replay upstream
   migrations, or manually edit `serverpod_migrations`.
2. Create a fresh protected backup outside Git, record non-secret provenance and
   original-column record fingerprints, and verify restoration in another
   disposable database. Existing cutover/mobile backups and fingerprint manifests
   under `cutover/20261128-060924-PST` were found and left unchanged; they do not
   replace this fresh backup. Do not log account data or credentials.
3. Coordinate a brief pause of application writes. Stop only the port-8180
   Serverpod through its existing Terminal; preserve PostgreSQL and Flutter
   sessions. Keep the checkpoint/release and backups for a separately authorized
   rollback. Do not execute a down migration or reset data.
4. In the existing runtime directory, use Serverpod's normal maintenance migration
   manager, with the same source/package/configuration identity:

   ```sh
   cd "$DIGIGYM_RUNTIME"
   dart \
     --packages="$DIGIGYM_ROOT/digigym_backend/.dart_tool/package_config.json" \
     $DIGIGYM_ROOT/digigym_backend/digigym_backend_server/bin/main.dart \
     --mode=development --server-id="$DIGIGYM_SERVER_ID" \
     --role=maintenance --apply-migrations
   ```

   Require exit 0. Verify final DigiGym version
   `20261130162711923-plan-request-identities`, all expected objects/indexes and
   unchanged original-column fingerprints/counts (exclude newly added nullable
   fields from the fingerprint projection). Do not apply raw SQL with psql.
5. Relaunch only Serverpod with its original command/configuration and no extra
   flags. Confirm port 8180 and the private USDA configuration without revealing
   the key. Do not restart PostgreSQL or other services.
6. Roll out matching Flutter protocol code only after the server is ready. Hot
   reload alone does not recreate existing final controller storage dependencies;
   a deliberate sign-out/sign-in or hot restart is needed for those controllers.
   Do not hot restart automatically. Start adoption on the original Duo device
   containing the approved local data, before a fresh device initializes defaults.
   Never clear secure storage, reinstall apps, or overwrite app containers.
7. Confirm normal UI saves/reloads and read-only retrieval from a second client
   against the actual presentation account/backend. This is still pending. Do not
   create test records in real accounts or claim active verification from the
   isolated results. Review any retained conflict/oversize/reference-basis error
   without discarding either version.

If activation fails, preserve logs and both versions. Prefer an assessed forward
fix. A restore/rollback requires separate authorization and protection of any
post-activation writes; do not change migration versions to force old code to run.

## Remaining scope and limitations

- Android visuals have not been synchronized. Shared persistence/contracts remain
  Android-compatible; approved Duo layouts/styles/navigation were not redesigned.
- Avatar image files, Show Email/device appearance/start-confirmation choices,
  live workout-session/checklist state, and editor drafts remain device-local.
  Completed workout/food history stays on the existing backend. Cross-device
  live-session coordination and binary photo storage need separate scoped work.
- Detailed-workout feature-flag behavior and ordinary custom-workout completion
  restrictions remain unchanged. No new calorie estimates were fabricated.
- Historical calorie-goal snapshots are not stored; the calendar continues using
  the existing current-effective-goal behavior.
- Other target histories (including a deployed team database with a physical
  `fdcId` column) were not validated or altered. The verified upgrade is from our
  preserved canonical unified baseline, not an unreviewed cloud schema.
