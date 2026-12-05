# Developer setup

These instructions describe the source-delivery candidate. Commands use a POSIX shell and a checkout-relative `DIGIGYM_ROOT`; replace uppercase device/host placeholders. They do not require the original developer's folders or database. Do not run startup commands against an existing installation until completing the [database preflight](database_setup.md).

## Requirements

| Component | Reviewed requirement |
| --- | --- |
| Flutter / Dart | Flutter 3.47.5 stable, containing Dart 3.13.4; the frontend declares Dart `^3.13.4` |
| Serverpod | CLI and generated contracts 4.0.2; keep the committed package locks |
| PostgreSQL | PostgreSQL 16; prior isolated schema rehearsals used 16.13. Default local configuration uses Serverpod-managed PostgreSQL |
| Android | Android SDK, emulator or device, and Java 17; keep the checked-in Gradle configuration |
| iOS | macOS and Xcode supporting the project; iOS deployment target 15.0. Physical devices require a developer-selected team, signing, provisioning, and device trust |

Use the reviewed Flutter version rather than upgrading dependencies during setup. Native Windows/Linux and other SDK combinations have not been freshly rehearsed in this stage. SDK installation, initial package retrieval, and the first embedded-PostgreSQL startup can require internet access.

From the application checkout root:

```sh
export DIGIGYM_ROOT="$PWD"
flutter --version
dart --version
dart pub global activate serverpod_cli 4.0.2
export PATH="$PATH:${PUB_CACHE:-$HOME/.pub-cache}/bin"
serverpod --version
```

The PATH example is for the default POSIX pub cache; use your configured executable directory on other systems. The CLI launcher must resolve to 4.0.2.

## Restore dependencies

Restore the backend workspace first, then the mobile app:

```sh
cd "$DIGIGYM_ROOT/digigym_backend"
flutter pub get --enforce-lockfile
cd "$DIGIGYM_ROOT"
flutter pub get --enforce-lockfile
```

The backend workspace includes a Flutter companion package, so use Flutter's pub command there too. With an already-populated matching cache, append `--offline`. Do not run `pub upgrade` as a setup step. Flutter regenerates ignored plugin metadata and Gradle wrapper files; those are not missing application source.

## Private configuration

The application uses the server package's `config/development.yaml`. Its API, Insights, and web ports are 8080, 8081, and 8082. Database configuration is separate; see [database setup](database_setup.md).

For a **new checkout without an existing secrets file**:

```sh
cd "$DIGIGYM_ROOT/digigym_backend/digigym_backend_server"
cp -n config/passwords.example.yaml config/passwords.yaml
```

`-n` preserves an existing destination. Replace every `REPLACE_WITH_...` value locally. Generate a different random value for each authentication secret; for example, run `openssl rand -hex 64` separately for each one. Never replace an existing installation's JWT keys, email pepper, or database password merely to follow this guide.

| Setting in `passwords.yaml` | Purpose |
| --- | --- |
| `shared.jwtRefreshTokenHashPepper` | Existing refresh-token protection |
| `shared.jwtHmacSha512PrivateKey` | Existing JWT signing configuration |
| `shared.emailSecretHashPepper` | Required by the configured email identity provider |
| `development.database` / `test.database` | Password for the selected environment's database |
| `development.nutritionApiKey` | Optional private USDA FoodData Central API key |

The checked-in example is not a working secrets file. Keep `passwords.yaml` outside Git and out of source bundles, logs, and container images. Serverpod resolves these settings from the active environment; shell environment-variable interpolation inside this YAML is not assumed.

USDA search accepts `nutritionApiKey` or the compatibility alias `usdaFoodDataCentralApiKey`, preferring the former. Obtain your own FoodData Central key and enter it only on the backend. Empty values and `DEMO_KEY` are treated as unavailable. Manual food entry and saved records remain usable without USDA lookup. Reference nutrition from USDA is per **100 g**; the app scales the chosen portion without inventing g/mL conversions.

## Start the local backend

First choose [fresh installation](database_setup.md#fresh-installation) or [existing installation](database_setup.md#existing-installation). On a new, approved development target with private settings prepared:

```sh
cd "$DIGIGYM_ROOT/digigym_backend/digigym_backend_server"
serverpod start --no-docker --no-flutter -- --mode=development
```

**Serverpod 4.0.2 automatically enables migrations on initial `start`; this is not a read-only command.** It also checks/regenerates protocol code and watches source changes. `--no-docker` prevents Compose startup; `--no-flutter` prevents automatic companion-app launch. It does not make database initialization read-only. Keep only one backend instance for the chosen ports and data directory.

A developer or operator performs startup deliberately. Do not run it as a connectivity probe against a protected database. The previously used presentation API port 8180 is a separate local configuration, not the shipped default.

The generated client is already included. After an intentional model/endpoint change, use the matching Serverpod 4.0.2 generation workflow, review both client/server changes, and assess migrations separately. Do not hand-edit generated interfaces or create a migration merely to rebuild unchanged source.

## Authentication in development

Normal builds use Serverpod email registration, verification, password login/reset, JWT sessions, and the account's fitness profile. In `development`/`test`, the configured provider prints verification/reset codes to the private server console; no email arrival is implied. Register and verify your own disposable development account, then complete its assessment.

Incorrect credentials use the existing friendly error handling. Duplicate-account protection remains Serverpod's responsibility. Do not bypass verification or reuse another installation's tokens. Staging/production email delivery requires separately configured mail-service support and is not validated by local development startup.

## Launch the mobile app

In another terminal, set `DIGIGYM_ROOT` to the same checkout and run `flutter devices`. The value of `SERVER_URL` is compiled into the app with `--dart-define`; it is not a server configuration variable.

```sh
cd "$DIGIGYM_ROOT"
flutter run --flavor production --target lib/main.dart   --dart-define=SERVER_URL=http://10.0.2.2:8080/ -d "ANDROID_DEVICE_ID"
```

For an iOS simulator on the backend's Mac:

```sh
flutter run --flavor production --target lib/main.dart   --dart-define=SERVER_URL=http://localhost:8080/ -d "IOS_SIMULATOR_ID"
```

| Client | API host |
| --- | --- |
| Android emulator | `10.0.2.2` reaches the development host |
| iOS simulator on the same Mac | `localhost` |
| Physical device | A reachable development hostname/address; `localhost` refers to the phone itself |

For a physical target, replace the URL and device ID explicitly, for example `--dart-define=SERVER_URL=https://YOUR_API_HOST/`. This is a placeholder, not a provided deployment. Network reachability, platform transport permissions, local-network permissions, and developer signing must all be configured for that endpoint. Do not assume the baseline supports arbitrary LAN HTTP or an out-of-box physical release. Experimental live-flavor exceptions and signing settings are intentionally absent.

Current full presentation targets are Android and recognized iPhone Duo layouts. Standard iPhones have fallback screens rather than complete Android/Duo presentation parity. See [known limitations](known_limitations.md).

## Tests and validation status

Use [verification](verification.md) for the 82-test Stage 1 regression command, backend test prerequisites, and checks that do not start services. Fresh-machine provisioning, physical signing/release networking, and Docker deployment were not executed during Stage 2. Checked commands and configuration paths are distinguished from those pending environment-specific rehearsal.
