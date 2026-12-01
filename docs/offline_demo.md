# Offline demo

The dedicated `demo` flavor uses `lib/main_demo.dart` and
`--dart-define=DIGIGYM_DEMO_BUILD=true`. Android and iOS both install as
`com.example.digigym.demo`, displayed as **DigiGym**. The `production`
flavor retains `com.example.digigym`, Android name `digigym`, iOS name `Digigym`,
and the real authentication/Serverpod startup in `lib/main.dart`.

Choose **DigiGym Demo (offline)** in the checked-in `.vscode/launch.json` and
select an Android emulator or iOS simulator. **DigiGym (normal)** uses the normal
entry point. `production` is the default flavor; `flutter run` retains normal
startup. Demo builds always require the explicit demo target and opt-in.

Exact CLI commands (run from the project root, substitute a device ID):

```sh
flutter run --flavor demo --target lib/main_demo.dart \
  --dart-define=DIGIGYM_DEMO_BUILD=true \
  --dart-define=DIGIGYM_DEMO_DATE=2026-11-17 -d DEVICE_ID
flutter build apk --debug --flavor demo --target lib/main_demo.dart \
  --dart-define=DIGIGYM_DEMO_BUILD=true
flutter build ios --simulator --debug --flavor demo \
  --target lib/main_demo.dart --dart-define=DIGIGYM_DEMO_BUILD=true
flutter run --flavor production --target lib/main.dart -d DEVICE_ID
```

Build commands intentionally allow Flutter to refresh its generated plugin
metadata. After switching Debug/Release modes, do not reuse stale generated
registrants with `--no-pub`; release excludes dev-only integration-test plugins.

The date define is optional. Change the checked-in launch configuration's date
when choosing a presentation date. Do not set a global demo flag.

Android has one `environment` flavor dimension (`production`, `demo`) with a
`.demo` application-ID suffix only for demo. iOS has shared `demo` and
`production` schemes and Debug/Profile/Release configurations for each. The
original Runner scheme and Debug/Profile/Release configurations remain available.
All configurations retain the existing iOS 15.0 minimum and Swift Duo sources.
The iOS demo configurations use the approved `AppIconDemo` catalog; production
retains `AppIcon`. The approved artwork and Android launcher icons are unchanged.

Gradle and the existing Xcode Flutter build phase run `tool/validate_build.dart`
before compiling Flutter. It validates the actual native variant/configuration,
application ID, target and decoded Dart defines against `BuildIdentity`.
Mismatched identities, main/demo targets, missing/false demo flags, conflicting
flavor defines, duplicate defines and unknown entries fail the build with a
DigiGym error. Only the two named device-test targets are allowed in their
matching Debug flavor; neither can be packaged in Profile/Release.
Both Dart entry points also validate `appFlavor` and the demo flag before
initializing bindings, storage, or authentication. Normal startup never selects
demo based on a flag. This protects accidental build mixing; it is not a
security boundary against someone deliberately editing the source project.

For direct Xcode use, first prepare the intended target and defines:

```sh
flutter build ios --config-only --no-codesign --debug --flavor demo \
  --target lib/main_demo.dart --dart-define=DIGIGYM_DEMO_BUILD=true
```

Then open `ios/Runner.xcworkspace`, select the shared `demo` scheme and the
simulator. Flutter's Generated.xcconfig is local generated state; do not commit
it. After switching to normal Xcode builds, run the same preparation command
with `--flavor production --target lib/main.dart` and no demo define. Cached
settings from a different entry/flavor are rejected, not silently rewritten.

`--dart-define=DIGIGYM_DEMO_DATE=yyyy-MM-dd` chooses the presentation date. The
default is 2026-11-17 at local noon. The same advancing presentation clock drives
schedules, calendar activity, streaks, progress dates, and new history timestamps.
Workout elapsed time uses the existing independent monotonic timer.

Every fresh process opens the existing DigiGym login UI with empty fields.
Enter `demo@digigym.test` and `DigiGymDemo!` manually. These presentation-only
credentials are checked locally in `demo_credentials.dart`; they are not secure
authentication and never authenticate against a backend. No shortcut or visible
demo branding appears on login. Failed local sign-in never falls back to the
production API or legacy login path. Recovery and registration retain their
usual controls but show offline-unavailable feedback rather than starting a
network flow. Demo fields do not offer credential autofill/save.

Profile, history, schedule choices, workout drafts, confirmation preferences,
and groceries are in memory. They survive tab navigation, folding, rotation,
background/resume, and logging out/back in while the process remains alive.
Log Out uses the standard confirmation and the existing workout policy: a
running workout is paused and retained. The authenticated navigator/controllers
remain mounted but cannot paint, receive input/focus, or expose semantics while
the local login gate is shown. Login fields are disposed on success and newly
created empty after logout. No authentication token or credential is persisted.
A terminated and relaunched application requires login again and starts from
the deterministic baseline. Only appearance
persists, under the `digigym.demo.v1.` namespace, separately from normal settings
and authentication keys.

Profile has a dedicated DEMO CONTROLS section with Reset Demo alongside the
separate standard Log Out action. Logging out never invokes reset.
Confirmation warns when a current workout will be discarded. Reset retires the
old repository and stores before yielding, restores the configured presentation
date, creates a fresh Home/controller subtree, and returns to Home. Profile
edits, history changes, purchases, custom groceries, drafts, and confirmation
preferences are cleared. The baseline is Demo User, 12 historical workouts,
three consecutive completion days ending yesterday, no completion today, and
Sunday/Tuesday/Thursday workout choices. Full reset selects and persists Dark
Mode. It never reads or clears real credentials or changes backend records.

Notifications and Help & Support retain the application's explicit Coming Soon
presentation. Password changes are absent because this is a synthetic local
profile. Demo operations never fall back to Serverpod.

## Verification

The Flutter unit/widget suite covers the complete local interaction sequence,
same-day saves, duplicate finish taps, overtime, discard, running/paused reset,
stale profile callbacks and writes, appearance ordering, cold environment
recreation, manual credential rejection/acceptance, logout/login data retention,
keyboard/accessibility layouts, and all five Duo poses. Existing production authentication and
visual references remain regression checks.

`integration_test/offline_demo_test.dart` calls the actual guarded demo entry
point with the real device clock and plugins. HTTP client construction is
forbidden throughout the presentation. `test_driver/offline_demo.dart` saves
native screenshots and a verification summary outside the repository, using
the `DIGIGYM_DEMO_ARTIFACTS` environment variable.

Example device run (use an available simulator/emulator ID):

```sh
DIGIGYM_DEMO_ARTIFACTS=/private/tmp/digigym-demo-review \
flutter drive --flavor demo --driver test_driver/offline_demo.dart \
  --target integration_test/offline_demo_test.dart \
  --dart-define=DIGIGYM_DEMO_BUILD=true -d DEVICE_ID
```

The native presentation test now also starts on empty login, rejects incorrect
credentials, signs in through the form, saves a workout, logs out and back in,
and checks the same session/history/groceries before running Reset Demo. HTTP
client construction is forbidden throughout, and the real client must remain
uninitialized. The local authentication gate is composed only by `DemoApp`;
the normal entry retains real authentication and Serverpod.

The Phase 3C presentation sequence passed on Pixel 10 Pro, iPhone 18 Pro and
expanded-landscape Duo, with zero HTTP-client attempts. Device Hub controls
became available: actual unfolding, expanded portrait/landscape and closed
portrait/landscape were inspected, including a paused workout retaining its
exact remaining time. Programmatic orientation requests are refused by the
expanded simulator window; the actual pose checks used Device Hub instead.
All five poses also retain widget/golden coverage. Physical-device Airplane
Mode testing was still pending at Phase 3C; the subsequent physical installation
is described below. Phase 3C results and evidence are recorded in
`docs/offline_demo_phase3c_report.md`.

A reset lifecycle regression was found during native visual verification:
replacing Home could let its old EventChannel cancellation remove the new
geometry listener, reverting to bottom navigation. DemoApp now owns one native
geometry subscription across all reset generations and supplies its results to
Home. The normal Home observer defaults remain unchanged. A widget regression
and the actual Duo presentation both verify the side pill after reset. Swift,
reserved-region calculations and navigation styling are unchanged.

## Phase 3B files

Created:

- `lib/widgets/demo_reset_card.dart`
- `test/demo_interactive_test.dart`
- `test/demo_reset_test.dart`
- `test/support/demo_harness.dart`
- `integration_test/offline_demo_test.dart`
- `test_driver/offline_demo.dart`
- `docs/offline_demo.md`

Extended without discarding the Phase 3A foundation:

- `lib/demo/demo_app.dart`
- `lib/demo/demo_clock.dart`
- `lib/demo/demo_environment.dart`
- `lib/demo/offline_demo_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/profile_screen.dart`
- `lib/services/digigym_data_source.dart`
- `lib/services/serverpod_digigym_data_source.dart`
- `lib/services/workout_schedule_controller.dart`
- `lib/widgets/workout_schedule_editor.dart`
- `lib/widgets/workout_session_controls.dart`
- `pubspec.yaml` and `pubspec.lock` (Flutter SDK integration-test tooling only)


## Physical iPhone installation and updates

The working local iOS `Debug-demo`, `Profile-demo`, and `Release-demo` Runner
configurations use automatic development signing with the owner's Personal
Team. These machine-specific changes in `ios/Runner.xcodeproj/project.pbxproj`
are intentionally uncommitted. Keep the personal Development Team ID and local
signing settings out of project commits; stage portable files explicitly rather
than staging the entire worktree. The local project file must retain those
settings for subsequent builds.

Certificates and private keys remain in the macOS Keychain; provisioning
profiles remain in Xcode's local stores and ignored build products. Never commit
signing credentials or provisioning files. Do not delete or replace existing
certificates or profiles merely to create a Git checkpoint. Production signing
and identifiers are unchanged, as are existing Android signing settings.

Keep the installed demo identifier **`com.example.digigym.demo`** and the same
compatible Personal Team when updating. The display name remains DigiGym and
the icon catalog remains `AppIconDemo`. Apple accepted this identifier for the
first physical Duo installation; do not generate a different identifier for
each build or renewal. The normal application's identifier remains
`com.example.digigym`.

Before the first install, sign in directly in Xcode Settings → Apple Accounts,
connect and unlock the phone, trust the Mac, and enable Developer Mode under
Settings → Privacy & Security. Confirm Developer Mode after its required
restart. Complete provisioning and any developer trust under Settings → General
→ VPN & Device Management while the phone has internet access. Never enter
Apple Account credentials into the application, repository, or a chat.

On a fresh checkout or another Mac, configure the Runner target's Signing &
Capabilities for `Debug-demo`, `Profile-demo`, and `Release-demo` only: enable
Automatically manage signing and select the same compatible Personal Team.
Keep the resulting personal project settings local. Do not apply that team to
the production configurations or change the bundle identifier.

The first physical Duo installation was verified on November 18, 2026. The user
confirmed the approved icon, manual login, all five tabs and supported Duo poses,
workout saving, logout/login and Reset Demo. With the Mac disconnected and both
Wi-Fi and cellular disabled, cold launch/login and the complete presentation
sequence passed: saving produced 13 historical sessions and a four-day streak;
reset restored 12 sessions and a three-day streak. A repeat installation over
the existing app also succeeded without uninstalling it.

For future updates, keep the phone connected and unlocked, use this worktree
on `isaac/offline-demo`, and substitute its physical UDID below. Obtain the UDID
from `xcrun devicectl list devices`; select the physical Duo, not a simulator or
an older phone with the same name. These commands build a standalone,
development-signed **Release-demo** without a Flutter debugging session:

```sh
cd /Users/isaac/Desktop/CSE4550-DigiGym-offline-demo
test "$(git branch --show-current)" = 'isaac/offline-demo' || exit 1
DIGIGYM_DEVICE_ID='YOUR_PHYSICAL_DUO_UDID'

/Users/isaac/Desktop/flutter/bin/flutter build ios \
  --config-only --release --no-codesign --flavor demo \
  --target lib/main_demo.dart --dart-define=DIGIGYM_DEMO_BUILD=true

xcodebuild -workspace ios/Runner.xcworkspace -scheme demo \
  -configuration Release-demo -destination "id=$DIGIGYM_DEVICE_ID" \
  -derivedDataPath build/ios/physical-demo \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration build

xcrun devicectl device install app --device "$DIGIGYM_DEVICE_ID" \
  build/ios/physical-demo/Build/Products/Release-demo-iphoneos/Runner.app

xcrun devicectl device process launch --device "$DIGIGYM_DEVICE_ID" \
  com.example.digigym.demo
```

The first command prepares Flutter's offline entry point and compile-time demo
flag; the following Xcode command performs the actual development signing.
The existing scheme's normal Run action remains Debug-demo. Use the explicit
Release-demo workflow above for untethered presentation testing.

Installing over the same identifier with compatible signing updates the app
without uninstalling it and retains its application container. Demo workout,
profile and grocery data are intentionally in memory: terminating or updating
the process still starts the seeded run again and requires manual login.
Namespaced appearance preferences remain local. Do not uninstall merely to
refresh code or provisioning.

Free Personal Team provisioning profiles expire seven days after issuance;
rebuild and reinstall with Xcode signed in and internet available when renewal
is needed. Apple also limits free teams to three installed apps per device,
three registered devices, and ten App IDs. The app can be tested offline after
initial provisioning/trust, within the profile's validity. This is personal
on-device testing, not App Store distribution. See
[Apple Personal Team guidance](https://developer.apple.com/help/account/basics/about-your-developer-account/).

## Bringing future shared UI changes into the demo

There is one screen/widget/theme/icon/navigation tree. `main.dart` composes real
authentication and Serverpod; `main_demo.dart` composes the local repository.
Duo geometry continues to come from the centralized device policy/native bridge.
No demo screens contain copies of the five main tabs or fixed device geometry.
General shared features should benefit Android and standard iOS too; scope only
hardware-dependent behavior to Duo.

Continue UI development on `isaac/duo-responsive`. When an improvement is approved
and committed, first ensure both worktrees are clean or safely checkpointed.
Review the actual incoming commits and diff, especially composition, data-source
injection, platform identity and native navigation. In a future authorized task,
merge reviewed shared history or cherry-pick a small independent UI commit onto
`isaac/offline-demo`. Resolve conflicts by retaining local demo data/startup and
normal authentication rather than cloning screens. Rerun formatting, analysis,
the full Flutter suite, startup/build isolation and real Android/standard iOS/Duo
presentation checks. Review screenshots before accepting the integration.
No synchronization, merge or cherry-pick is performed in Phase 3C.

## Official launcher icon preparation (no asset changes)

The approved original is `assets/images/digigym_logo_official.png` (1254×1254 RGB
PNG). Its standalone pixel dumbbell is `assets/images/digigym_workout_icon.png`
(796×331 RGBA PNG). `assets/branding/digigym-master.svg` is the existing editable
trace of the same 32 tiles and wordmark; see the branding README for trace
limitations. Preserve that geometry, proportions, cutouts and green gradients;
do not substitute a generic dumbbell.

Current Android launcher art is `android/app/src/main/res/mipmap-*/ic_launcher.png`:
48, 72, 96, 144 and 192 px (mdpi through xxxhdpi). It is the Flutter template icon;
there are no adaptive/monochrome XML launcher layers yet. After visual approval,
use the existing artwork in a square high-resolution source (at least 1024×1024
PNG for export), with separate Android foreground/background and a monochrome
silhouette. Adaptive layers use a 108×108 dp canvas with the essential artwork
inside the central 66×66 dp safe area; do not bake in a mask or rounded corners.
Keep legacy density PNGs for older launchers. Put demo-only assets in
`android/app/src/demo/res/` so the normal launcher remains untouched.
[Android adaptive icon guidance](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive).

The current iOS catalog is `ios/Runner/Assets.xcassets/AppIcon.appiconset`, with
15 template PNGs from 20 to 1024 px and no dark/tinted appearances. Prepare an
opaque square 1024×1024 sRGB PNG for the existing asset-catalog pipeline; preserve
smaller entries for the supported deployment range. A separate future
`AppIconDemo` set can be selected only by demo configurations. Newer iOS supports
Light/Default, Dark and tinted appearances, including clear variants in the
current design system. Optional Icon Composer layers can reuse the approved
artwork and provide Default, Dark and Mono rendering while retaining older-OS
fallbacks. Preview all appearances before adoption.
[Apple asset catalog guidance](https://developer.apple.com/documentation/xcode/configuring-your-app-icon),
[Icon Composer](https://developer.apple.com/icon-composer/).

A restrained future demo distinction could change the enclosing background or
add a small DEMO marker outside the dumbbell, preserving the original brand
artwork. This is a proposal for later review; no icon is generated, replaced or
finalized in Phase 3C.
