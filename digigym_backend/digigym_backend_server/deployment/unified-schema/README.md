# Unified schema deployment — Serverpod 4.0.2

> Historical schema-transition record. This describes the unified-schema step;
> the delivery also retains both later account-persistence migrations. Start
> with the current [database guide](../../../../docs/database_setup.md).
> The specific guarded repair below applies only to exactly matching older
> histories and is not a generic setup or recovery command.

Canonical migration: `20261128120000000-unified-schema`.
Guarded Duo repair: `20261128120000001-duo-to-unified`.

These are deployment instructions, not authorization to run migrations. Do not
apply them from an unresolved integration checkout or against the protected
running development database. Finish review and obtain deployment authorization
first. Never start a competing backend or change the running Flutter session.

## Schema and immutable history

All historical migration artifacts are retained unchanged, including:

- `20261120104325245` — Duo Meals.
- `20261120215031054-workout-2-foundation` — Duo Workout.
- `20261127220732002` — team nutrition.

The latest full definition contains ten application tables and the existing
Serverpod/authentication tables: 44 public tables in the verified PostgreSQL 16.13
schema. It preserves profile ownership, schedules, FoodEntry nullable macros,
portion/category/request metadata, Meal Plans and their items, detailed Workout
records and finalization identities. It adds nullable `food_entry.foodId bigint`
without a default. There is no inferred nutrition, backfill, data deletion, or
change to existing records.

The incremental canonical migration is generated from the preceding team
nutrition definition. It adds the missing Duo objects, not the already-existing
macro columns or `foodId`. Its two unique-index warnings concern newly added
nullable request/session columns. Unexpected deployed objects still require
review; do not suppress errors or modify historical SQL to force a run.

## Required preflight for every deployment

1. Confirm the operator-approved host/socket, database, role, environment, and
   PostgreSQL/Serverpod versions. Use an existing secure connection service or
   password file; do not put credentials in command arguments, Git, or reports.
   The schema guard was validated with PostgreSQL 16.13 and Serverpod 4.0.2.
2. Obtain a schema-only export and recorded module versions using a read-only
   session/transaction. Do not retrieve application or authentication records for
   this check. For an existing Serverpod database, inspect:

   ```sql
   BEGIN READ ONLY;
   SELECT module, version FROM public.serverpod_migrations ORDER BY module;
   SELECT table_name, column_name, data_type, is_nullable, column_default
   FROM information_schema.columns
   WHERE table_schema = 'public'
   ORDER BY table_name, ordinal_position;
   SELECT tablename, indexname, indexdef FROM pg_indexes
   WHERE schemaname = 'public' ORDER BY tablename, indexname;
   SELECT t.relname, c.conname, pg_get_constraintdef(c.oid, true)
   FROM pg_constraint c
   JOIN pg_class t ON t.oid = c.conrelid
   JOIN pg_namespace n ON n.oid = t.relnamespace
   WHERE n.nspname = 'public' ORDER BY t.relname, c.conname;
   COMMIT;
   ```

   Enforce `default_transaction_read_only=on`, statement and lock timeouts in
   the inspection connection. If migration metadata is absent, do not run this
   existing-database query or classify an occupied database as fresh.
3. Compare the schema with the applicable immutable `definition.sql` and
   `definition.json`, including types, nullability, defaults, primary/unique
   indexes, foreign keys, ownership and delete actions. A version string alone
   is insufficient. Unknown drift requires a new reviewed plan.
4. Before changing an existing database, take a protected backup outside Git,
   record its exact source identity and migration versions, and verify restoration
   into a separate disposable database. Preserve the pre-deployment application
   release. Coordinate a maintenance window with application writes and other
   schema changes stopped; this document does not perform those operations.

Serverpod records the current version per module, not an execution journal of
every historical script. Do not manually edit `serverpod_migrations`, claim that
skipped historical SQL ran, or execute migration/repair SQL directly with psql.
Use Serverpod's migration manager and its advisory lock and version handling.

## Path A — fresh installation

Use only a confirmed new, empty, disposable/approved target, with no existing
application or authentication schema/data. Run normal Serverpod migration
application (`--apply-migrations` in the standard backend startup workflow).
Do not activate the Duo repair artifact.

Serverpod initializes from the latest canonical `definition.sql`; it does not
replay all older incremental migrations. Verify all canonical objects and the
new DigiGym module version before allowing traffic.

## Path B — team nutrition history

This path is provisional until teammates supply their actual recorded versions
and a schema-only export. Their live database was not inspected in Phase 2V.

Require DigiGym version `20261127220732002` and the exact matching team schema,
plus these shared module versions:

- `serverpod`: `20260824182259319`.
- `serverpod_auth_core`: `20260824182354731`.
- `serverpod_auth_idp`: `20260910193913364-string-rate-limit-keys`.

After the preflight and verified backup, run normal Serverpod migration
application. Only the new canonical incremental migration is pending. Do not
activate the Duo repair, replay older Duo migrations, or add duplicate macros.
Verify all ten application tables, shared relationships, and the canonical
version afterward. The previous team-history rehearsal used empty simulated
schemas; it is not evidence of an actual teammate deployment or production data.

## Path C — existing Duo history

Require DigiGym version `20261120215031054-workout-2-foundation`, the shared
module versions above, and the complete verified Duo schema. `foodId` may be
absent or already be a nullable bigint with no default; no other drift is allowed.

Normal migration application alone is unsafe here: the immutable team migration
would try to add the existing macro columns before reaching the canonical one.

The repair SQL is deliberately stored under `deployment/unified-schema/duo-repair/`,
not the automatically discovered `repair-migration/` directory. Activate it only
in an approved deployment checkout for this verified Duo target:

1. Review the full schema/version preflight and verified backup. If an existing
   `repair-migration/` SQL artifact is present, stop and review it; do not overwrite
   it. Serverpod expects exactly one active repair SQL file.
2. Copy `duo-repair/20261128120000001-duo-to-unified.sql` to the deployment
   server root's `repair-migration/20261128120000001-duo-to-unified.sql`.
3. Use the supported Serverpod repair operation before normal migrations.
   Serverpod 4.0.2 startup supports `--apply-repair-migration --apply-migrations`
   and applies the repair first. Its equivalent manager sequence is
   `applyRepairMigration`, then `migrateToLatest`, then database integrity
   verification. Do not use psql to run the repair or update version rows.
4. The SQL validates the current/shared versions and all 44 verified public
   tables, 331 existing columns, 91 indexes and 78 constraints, reading catalog
   metadata only. It separately validates optional `foodId`. Missing/extra
   tables or columns, incompatible defaults, indexes or relationships fail before
   any schema/version change. This intentionally fails closed, including for
   unreviewed PostgreSQL representation differences.
5. Once guards pass, the repair adds `foodId` if needed and records the canonical
   DigiGym and `_repair` versions through Serverpod's generated repair SQL. The
   resulting complete schema justifies that supported repair transition; it is
   not a claim that the conflicting team SQL executed. Normal migration
   application then reports up to date.
6. Require successful integrity verification and schema-only comparison with
   the canonical definition before serving traffic. Confirm the canonical
   DigiGym version and the repair version. Repeat repair/migration calls are
   no-ops through Serverpod's tracking. Do not bypass failed guards or repair
   tracking to force re-execution. Archive/deactivate the deployment-only repair
   artifact after success according to the release procedure; preserve its source
   and recorded history.

## Rollback and verification limits

Each generated SQL artifact is transactional. A failed guard or failed SQL must
leave that artifact's schema and version changes rolled back; verify both after
failure. Migration application across multiple historical files is not one
universal rollback transaction. In particular, never run the raw historical chain
on Duo or assume a later repair undoes earlier successful migrations.

There is no automatic downgrade after a successful commit. Do not drop added
objects, delete migration records, or restore over a live database to simulate
rollback. Use the reviewed release rollback/restore plan and separate approval;
restoring a backup can lose writes accepted after it was taken. Preserve and
reconcile such writes before any restore/cutover.

Phase 2V verified fresh creation, simulated team/Duo upgrades, valid duplicate
`foodId`, repeat no-ops, and transactional rejection of a conflicting chain or
incompatible `foodId`. Phase 2W verified the final identifiers in a separate disposable PostgreSQL
16.13 cluster using Serverpod 4.0.2 migration management: fresh and simulated
team/Duo histories converged to the identical canonical schema; existing valid
`foodId` and repeat calls were safe. Column drift, a missing Meal Plan foreign
key, and missing DigiGym version metadata were rejected with schema and migration
tracking unchanged. All seven focused scenarios met their expected results. No
existing deployment database was accessed or migrated during source reconciliation.
