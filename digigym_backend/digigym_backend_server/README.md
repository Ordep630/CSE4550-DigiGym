# DigiGym Serverpod backend

This package provides DigiGym's authenticated APIs, PostgreSQL models, and generated Serverpod 4.0.2 contracts. The user-facing app is the Flutter package at the repository root, not `digigym_backend_flutter`.

- [Developer setup](../../docs/developer_setup.md): dependencies, private settings, authentication, API URLs, and local startup.
- [Database setup](../../docs/database_setup.md): fresh installations and guarded upgrades.
- [Verification](../../docs/verification.md): focused tests and unverified procedures.
- [Docker status](../../docs/docker_status.md): current packaging limitations.

The default API port is 8080. Development configuration uses Serverpod-managed PostgreSQL through `database.dataPath`; Docker is not required for that route. **`serverpod start` enables migrations automatically.** Complete the database preflight before using it against existing records.

Do not edit generated client/server interfaces or historical migrations by hand. Preserve the full migration history and the separately archived upstream replacement. Keep `config/passwords.yaml`, runtime data and private connection settings out of source delivery.
