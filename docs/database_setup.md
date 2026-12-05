# Database setup and upgrades

Choose one target and configuration deliberately. These are instructions for a developer/operator; Stage 2 did **not** start PostgreSQL, create databases, apply migrations, or inspect account records.

## Fresh installation

A fresh target means a new, empty database with no application/authentication schema or user records. A missing migration registry on a populated database does not make it fresh.

### Default: Serverpod-managed PostgreSQL

The checked-in development configuration contains:

```yaml
database:
  host: localhost
  port: 8090
  name: digigym_backend
  user: postgres
  dataPath: .serverpod/development/pgdata
```

With `dataPath` set, Serverpod 4.0.2 manages a native PostgreSQL cluster, initializes a new directory when necessary, creates the configured database on first use, and resolves its actual connection coordinates. Do not assume it is using a Docker container or that the template TCP port is the managed socket's effective address. It may retrieve native PostgreSQL binaries on first startup.

Prepare the private database/auth settings described in [developer setup](developer_setup.md). Confirm the directory is new and unused, then run that guide's Serverpod startup command. The CLI automatically enables migrations. Fresh initialization uses the latest canonical full schema definition; do not replay every historical SQL file manually.

The test configuration uses a separate `.serverpod/test/pgdata` and database name. Neither development nor test data directories belong in a source submission. Do not remove an existing directory to manufacture a fresh install.

### Optional: externally managed native PostgreSQL

Use this alternative only when deliberately configuring a separate development cluster. Remove `dataPath` from your chosen local/private configuration, set its actual host/port/name/user, and provide the matching password in the active `passwords.yaml` section. PostgreSQL 16.13 was used for prior schema rehearsals; other deployed schemas/versions require review.

An administrator can create a new role/database using explicit target coordinates. These commands are **mutating, fresh-target-only examples**, not diagnostics or instructions for an existing database:

```sh
createuser --host=localhost --port=5432 --username=YOUR_ADMIN_ROLE   --login --pwprompt digigym_dev
createdb --host=localhost --port=5432 --username=YOUR_ADMIN_ROLE   --owner=digigym_dev digigym_dev
```

Replace `YOUR_ADMIN_ROLE` and the port for your own approved cluster; passwords are entered interactively. The local configuration must match `digigym_dev` and omit `dataPath` for this route. Then apply the canonical schema through Serverpod's migration manager. Do not run embedded and external database setups as competing owners of the same target.

## Existing installation

Before any startup that could migrate an occupied target:

1. Identify the exact host/socket, database, role, configuration directory, source revision, and Serverpod/PostgreSQL versions. Preserve existing authentication secrets and runtime configuration outside Git.
2. Read the migration module versions and schema through an authorized read-only connection. Compare actual columns, constraints and indexes with the appropriate immutable definitions. Version labels alone are insufficient.
3. Create a complete protected backup, record counts/fingerprints without exposing user records, and restore it into a separate disposable database. Verify that restoration before touching the original.
4. Review the required migration path and obtain operational approval; coordinate application writes and a recovery plan. Never change registry rows to make incompatible history appear current.
5. Apply only the reviewed transition with Serverpod's migration manager. Verify the resulting schema, module versions, constraints and preserved records. If anything fails or partially applies, stop and retain diagnostics rather than attempting an unverified rollback.

`serverpod start` automatically enables migrations and must not be used as a harmless existing-database health check. Where an operator's established service starts the Dart entry point directly without migration flags, preserve that procedure until the separate migration review is complete. Do not substitute this checkout's default data directory for the operator's existing database.

### Canonical history

Preserve the entire [migration registry](../digigym_backend/digigym_backend_server/migrations/migration_registry.txt), migration definitions, and archive. The relevant final transitions are:

| Migration | Purpose |
| --- | --- |
| `20261128120000000-unified-schema` | Reconciled application/auth schema |
| `20261130160515930-account-persistence` | Account documents, durable mutation receipts, and planned-recipe snapshots |
| `20261130162711923-plan-request-identities` | Idempotent meal-plan/item request identities |

These are existing artifacts, not new Stage 2 migrations. Stage 1's goals/plan-refresh fixes require no schema change. A target already matching the latest schema does not need the migrations replayed.

The [unified-schema record](../digigym_backend/digigym_backend_server/deployment/unified-schema/README.md) contains guarded paths for precisely matching older team and Duo histories. Its 44-table schema describes the unified step before the account-persistence additions. Its repair artifact is not a generic repair for unknown deployments. Do not activate it automatically.

### `foodId` and `fdcId`

The current API/model field is `FoodEntry.fdcId`; its physical database mapping remains `column=foodId`. Keep that mapping and existing values intact. Yoni's upstream migration using a physical `fdcId` column is retained in `migration_archive/20261128201211673`, outside the automatically discovered runtime migration folder.

Do not move that archive into `migrations/`, replay duplicate nutrient-column additions, rename populated columns, or overwrite migration history. A database whose physical schema already uses `fdcId` needs a separate compatibility assessment. See the [migration compatibility record](../digigym_backend/digigym_backend_server/migrations/UPSTREAM_ARCHIVE.md).

## Secrets and backups

Use private configuration files, connection services, or interactive prompts. Do not put connection passwords in commands, README files, committed environment files, or logs. Database backups, runtime binaries, sockets, and account records are operational assets, not source-code delivery contents.

A new-machine fresh installation and an upgrade of a teammate's separate database still require their own rehearsal. Existing historical tests are not proof that an arbitrary target is compatible.
