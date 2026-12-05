# DigiGym

DigiGym is a mobile workout and nutrition diary developed for CSE 4550. It helps users plan activity and meals, record what they complete or consume, and review their progress.

## Main features

- **Home:** daily workout and calorie progress, seven-day consistency, workout streaks, and a monthly activity calendar.
- **Workouts:** exercise information, recommended routines, the built-in weekly plan, custom plans, Do Today assignments, recovery days, workout sessions, and history.
- **Meals:** Food Diary and history, manual Quick Log, USDA FoodData Central search, portion-based nutrition, recommended meals, custom recipes, meal plans, and nutrition goals.
- **Groceries:** a food library, quantities and purchased states, shopping lists, saved lists, and ingredients added from recipes.
- **Profile:** account information, fitness preferences, appearance, recommendation visibility, Nutrition Goals, and Help & Support.

Planning a meal or workout does not record consumption or completion. Food intake and confirmed workouts drive their respective progress indicators. The consistency indicator measures days with recorded workout activity in a seven-calendar-day window; the streak measures consecutive credited completion days.

## Architecture and development targets

Flutter/Dart provides the mobile application. Serverpod 4.0.2 supplies authenticated APIs and generated client contracts. PostgreSQL stores profiles, food and workout records, meal plans, and account-scoped documents for recipes, groceries, custom workouts, selections, and preferences. Device caches and retry queues preserve unconfirmed work; synchronization uses guarded refresh and revision checks, not continuous live updates.

The reviewed development targets are Android and iPhone Duo folded portrait, unfolded portrait, and unfolded landscape. Standard iPhones retain existing fallback presentation and do not have full Android/Duo feature parity. Web and desktop parity, cloud deployment, and production-store release are not claimed. See [known limitations](docs/known_limitations.md).

## Run from source

Use Flutter **3.47.5** with Dart **3.13.4**, Serverpod CLI **4.0.2**, and the documented local PostgreSQL setup. Android requires Java 17 and an Android SDK; iOS requires macOS, compatible Xcode, and local signing for physical devices.

1. Follow [developer setup](docs/developer_setup.md) to restore dependencies and provide private configuration.
2. Choose the [fresh or existing database procedure](docs/database_setup.md) before starting Serverpod. `serverpod start` can apply migrations.
3. Launch the `production` flavor with `lib/main.dart` and the appropriate `SERVER_URL`.
4. Use the [verification guide](docs/verification.md) for focused checks and their validation limits.

Docker packaging is **not verified or recommended as the delivery quick start**; its current recipe has unresolved packaging gaps. Use the local setup above and read [Docker status](docs/docker_status.md).

## Project structure

| Location | Purpose |
| --- | --- |
| `lib/`, `android/`, `ios/`, `assets/` | Mobile application, native projects, and licensed assets |
| `test/`, `integration_test/`, `test_driver/` | Automated checks and device-test entry points |
| `digigym_backend/digigym_backend_server/` | Serverpod endpoints, models, configuration examples, migrations, and backend tests |
| `digigym_backend/digigym_backend_client/` | Generated Serverpod client |
| `digigym_backend/digigym_nutrition/`, `digigym_backend/digigym_workout/` | Shared validation and calculation packages |
| `digigym_backend/digigym_backend_flutter/` | Generated companion sample; not the finalized mobile application |
| `tool/`, `docs/` | Build-identity validation and project documentation |

The delivery candidate starts from published team main `d8ce734789877c9a5aac73ceedbc6876de05c4c6` and includes the Stage 1 Nutrition Goals and meal-plan synchronization fixes. Personal Duo layout preferences, the final December 3 demo dataset, and experimental live-iPhone configuration remain separate. The baseline's existing demo entry point is retained unchanged.

## Project team

Pedro: Project Manager; Danny: Assistant PM, documentation and project planning; Genesis: Backend Engineer; Yoni: Backend Engineer; Isaac: UI/UX and Frontend Engineer; Oscar: UI and Frontend Engineer; Shane: QA Engineer.

See the [documentation index](docs/README.md) and [license](LICENSE). Do not include private settings, database records, signing material, generated output, or compiled applications in a source submission.
