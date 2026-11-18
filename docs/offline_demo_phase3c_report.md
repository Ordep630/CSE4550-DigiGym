# Phase 3C verification report

Completed in `/Users/isaac/Desktop/CSE4550-DigiGym-offline-demo` on
`isaac/offline-demo`. No push, merge, rebase, reset, branch switch or backend
operation was performed. All Phase 3C changes remain uncommitted and unstaged.

| Requested result | Verified outcome |
| --- | --- |
| 1. Phase 3A/3B checkpoint | `8b5227788a54c0b5dd09af292678dd200a3c657a` — `feat(demo): implement interactive offline demo mode`. Parent is exactly `43970c8e3e5542d7791bd614f0bb30518e03ee79`. Created before native configuration changes. |
| 2. Files committed | 32 reviewed project files; 2,911 insertions and 57 deletions. Checkpoint validation: formatting and analysis clean; 566 passed, 2 existing skips, 0 failures. No credentials, generated runtime files, screenshots or native configuration changes included. |
| 3. Android flavor | `environment` dimension with `production` and `demo`. Default flavor is production. The normal application ID, label, namespace, authentication and existing signing configuration are preserved. |
| 4. Android demo identity | `com.example.digigym.demo`, display name **DigiGym Demo**. Native APK metadata and emulator package records confirm separate installation alongside `com.example.digigym` / `digigym`. |
| 5. iOS schemes/configurations | Shared `demo` scheme with `Debug-demo`, `Profile-demo`, `Release-demo`. A matching `production` scheme/configurations supports Flutter's default flavor. Original Runner scheme and Debug/Profile/Release remain intact. All inherit existing Flutter configurations and iOS 15.0 minimum. |
| 6. iOS demo identity | `com.example.digigym.demo`, display name **DigiGym Demo**. Both iOS simulators contain it alongside `com.example.digigym` / `Digigym`; installed Info.plists verify names, identifiers and minimum OS. |
| 7. Startup/isolation | Checked-in VS Code launch configurations specify the flavor, correct entry point, opt-in and optional date. Native Gradle/Xcode validation checks actual identity, flavor/configuration, target and decoded defines before compilation. Both Dart entries also guard startup before auth/storage access. Four incorrect native combinations were rejected on each platform. |
| 8. Android device/builds | Pixel 10 Pro AVD (`emulator-5554`, AVD name confirmed). Full presentation passed; normal login passed; both standalone Debug APKs built and coexist; demo cold launch verified. Demo Release APK also built successfully (58.0 MB), using the existing debug signing configuration. No private release key generated. |
| 9. Standard iOS device/builds | iPhone 18 Pro, iOS 27.2 (`74388ECC-D464-43B6-B71C-D4720EF016B4`). Full presentation and normal real-login checks passed. Both final standalone simulator apps installed together; normal and demo cold launches inspected. |
| 10. Duo device/builds | iPhone Duo, iOS 27.2 (`9374EE5D-0271-4C54-9CC3-9859BC02D31B`). Expanded-landscape presentation passed, including a second run asserting native navigation after reset. Native touch navigation, expanded portrait/landscape, closed portrait/landscape, Light/Dark and folding with a paused workout were inspected using Device Hub. Exact remaining time stayed `34:52.24` across the manual transitions. Final standalone demo cold launch also verified. |
| 11. Production regressions | Actual normal entries reached real Login on Pixel and iPhone; native normal Duo cold launch also showed Login. Production adapter/auth/API regression tests and existing visual references passed. No real sign-in or backend operation was performed. |
| 12. Final Flutter validation | Formatting verification clean; application/test/integration/driver/build-tool analysis: no issues. Full suite: **601 passed, 2 existing skips, 0 failures**. Five additional demo-flavor startup widget tests passed. Existing goldens were not regenerated. |
| 13. Icon preparation | Official raster `assets/images/digigym_logo_official.png` (1254×1254), standalone dumbbell `assets/images/digigym_workout_icon.png` (796×331), and existing traced master SVG identified. Android has five legacy launcher PNGs (48–192 px); iOS AppIcon has 15 template PNGs (20–1024 px). All launcher art remains unchanged. Detailed source/layer/appearance plan is in `offline_demo.md`. |
| 14. Physical signing | No team ID, provisioning profile, certificate or private signing key was configured. Unsigned iOS demo Release build succeeded (24.6 MB). It is not installable on a physical iPhone until the user configures their Apple Account/Personal Team, provisioning, a unique demo identifier if required, device trust and Developer Mode in Xcode. No physical-device verification claimed. |
| 15. Future UI synchronization | Keep one shared screen/widget/theme/navigation tree. In a future authorized task, review and merge or selectively cherry-pick approved UI commits from `isaac/duo-responsive` after clean/checkpointed worktrees; preserve both startup/data paths, resolve conflicts and rerun shared/device regressions. No integration performed now. |
| 16. Phase 3C files | 21 intended files, listed below. No new package dependencies or lockfile changes. Native Swift, centralized Duo geometry, official art, production API/client and backend files are unchanged. |
| 17. Remaining installation work | Physical-device signing/install/offline checks and final icon design approval remain. Profile configurations are defined and inspected but not separately launched. The other camera-side closed-landscape pose retains widget/golden coverage; it was not separately captured in the native manual pass. Expanded-window programmatic orientation requests are refused by iOS; actual Device Hub rotations/folding worked. |

## Presentation and network evidence

On all three devices the guarded real demo entry opened the baseline Demo User,
12 history rows, three-day streak and zero progress. The interaction sequence
started, paused, resumed and saved a workout; opened its history/details;
confirmed 13 rows and a four-day streak; opened Meals; changed Groceries;
opened Profile; switched to Light; confirmed Reset Demo; and returned to 12
rows, three-day streak, zero progress, default groceries and Dark Mode.
HTTP-client construction was forbidden throughout each sequence; attempts were
zero and the production Serverpod client remained uninitialized.

The default reference date remains 2026-11-17. The optional
`DIGIGYM_DEMO_DATE=yyyy-MM-dd` is documented and covered by existing clock tests.
Cold launches of the final standalone applications displayed the baseline.
This is simulator verification, not physical Airplane Mode verification.

Native invalid-build cases tested on **both Android and iOS**:

- Production flavor + demo entry + demo flag.
- Demo flavor + normal entry + demo flag.
- Demo flavor + demo entry without opt-in.
- Production flavor + normal entry + demo flag.

All eight builds failed with the DigiGym guard error. Unit coverage also checks
identity mismatches, unexpected targets/flavors, malformed define
handling, and exclusion of device-test entry points from Profile/Release.
Flutter additionally rejects attempts to override its reserved
`FLUTTER_APP_FLAVOR` using a user Dart define.

## Relevant issues resolved

A real native reset regression was found during visual verification. Replacing
Home created a second EventChannel listener; cancellation by the old Home could
remove the new native observer. The resulting screen fell back to bottom
navigation. DemoApp now retains a single geometry subscription across reset
and supplies its geometry to Home. A small optional observer-ownership setting
keeps the normal Home behavior unchanged. The new widget regression and final
Duo native run verify that the side pill survives reset. Swift, geometry,
positions and styles were not changed.

A release build initially reused a Debug-generated Android plugin registrant
with `--no-pub`, referencing the dev-only integration-test plugin excluded from
Release. Letting Flutter regenerate its build-mode metadata resolved the build;
no generated source was edited. Use the documented build commands after mode
changes. Existing `flutter_web_auth_2` Kotlin-plugin migration warnings remain;
no dependency upgrade was introduced.

## Phase 3C file inventory

Modified:

- `android/app/build.gradle.kts`
- `android/app/src/main/AndroidManifest.xml`
- `docs/offline_demo.md`
- `integration_test/offline_demo_test.dart`
- `ios/Runner.xcodeproj/project.pbxproj`
- `ios/Runner/Info.plist`
- `lib/demo/demo_app.dart`
- `lib/main.dart`
- `lib/main_demo.dart`
- `lib/screens/home_screen.dart`
- `pubspec.yaml`
- `test/demo_startup_test.dart`

Created:

- `.vscode/launch.json`
- `docs/offline_demo_phase3c_report.md`
- `integration_test/production_startup_test.dart`
- `ios/Runner.xcodeproj/xcshareddata/xcschemes/demo.xcscheme`
- `ios/Runner.xcodeproj/xcshareddata/xcschemes/production.xcscheme`
- `lib/config/build_identity.dart`
- `lib/config/current_build.dart`
- `test/build_identity_test.dart`
- `tool/validate_build.dart`

## Review artifacts

Temporary screenshots, logs, verification JSON and generated runtime files are
outside Git at `/private/tmp/digigym-phase3c-bcsm1f0m`. No screenshots or generated
SwiftPM locks/Gradle problem reports are included in the project diff.

- Final standalone Home screenshots: `pixel-demo-cold.png`,
  `iphone-demo-cold.png`, `duo-demo-cold.png`.
- Normal cold-login screenshots: `pixel-normal-cold.png`,
  `iphone-normal-cold.png`, `duo-normal-cold.png`.
- Native Duo post-reset proof: `duo-final-reset-native.png`.
- Light Duo evidence: `duo-light-home.png`, `duo-light-profile.png`.
- Folding evidence: `duo-open-portrait-paused.png`,
  `duo-closed-portrait-paused.png`, `duo-closed-landscape-paused.png`.
- Device verification: `pixel/verification.json`, `iphone/verification.json`,
  `duo-final/verification.json`.
- Full final suite: `full-tests-final.log`; analysis: `analyze-final.log`.
- Native rejection matrices: `android-build-isolation.json`,
  `ios-build-isolation.json`.
- Installed iOS identities: `ios-installed-identities.json`.

## Platform references

The native configuration follows Flutter's supported
[Android flavors](https://docs.flutter.dev/deployment/flavors) and
[iOS schemes/configurations](https://docs.flutter.dev/deployment/flavors-ios).
For the later icon review, follow
[Android adaptive layers and safe zones](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive),
[Apple asset-catalog appearances](https://developer.apple.com/documentation/xcode/configuring-your-app-icon),
and [Icon Composer](https://developer.apple.com/icon-composer/).
Personal-device provisioning remains a separate user-controlled step under
[Apple's Personal Team guidance](https://developer.apple.com/help/account/basics/about-your-developer-account).
