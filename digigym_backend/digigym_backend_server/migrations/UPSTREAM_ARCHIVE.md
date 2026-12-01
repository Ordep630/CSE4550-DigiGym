# Migration compatibility after main reconciliation

The canonical runtime history remains in `migrations/`. It retains
`20261128120000000-unified-schema`, `20261130160515930-account-persistence`,
and `20261130162711923-plan-request-identities` without alteration, along with
the existing registry and all original historical artifacts.

Both historical nutrient migrations are preserved byte-for-byte:

- `migrations/20261127220732002`: the original physical `foodId` column.
- `migration_archive/20261128201211673`: Yoni's upstream replacement using
  physical `fdcId` (paths relative to the server package).

The upstream replacement is an archive **outside the runtime migration
folder**. Serverpod 4.0.2 enumerates migration directories independently of
`migration_registry.txt`, so leaving this duplicate inside `migrations/`
would make it eligible for replay. Do not move it into that folder or add it
to the canonical registry: its nutrient columns already exist in the unified
database.

The current model exposes `fdcId` in the API and maps it to the existing
physical `foodId` column. This preserves USDA identities and the verified local
database. A database created solely from the upstream `fdcId` migration needs a
separate schema audit before using this configuration; do not assume its
physical column or migration registry matches the local unified environment.

No new migration was created, and no migration was applied to the live
database. Existing canonical migrations were rehearsed only against disposable
PostgreSQL. The running presentation backend and database were not restarted
or modified.
