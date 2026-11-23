# Profile 2.1 — Android dashboard

Implemented in `/Users/isaac/Desktop/CSE4550-DigiGym-team-integration` on
`isaac/team-integration`, based on approved checkpoint `25b6bd44a4b5`.
No commit or push was made.

## Presentation

- The main Android account card now contains the existing avatar, name,
  privacy-controlled email and chevron. The fitness goal/experience summary is
  removed. Its existing glass surface, avatar and details interaction remain.
- A standalone Settings heading precedes the original menu. All destinations,
  including Change Password when authenticated, remain unchanged. No photo-edit
  control is added to the main card.
- Android Profile Details now uses `ProfileFitnessDashboard` and reusable,
  read-only `ProfileDashboardTile` components. Body Stats contains Height,
  Weight, Age and BMI in two columns. Fitness Profile contains Goal, Level,
  Workout Time and Diet Preference in two columns, followed by a wider Body Type
  card. Personal Information retains Name and privacy-controlled Email.
- Measurements use the same `MeasurementUnits` formatters and `UserProfile.bmi`
  calculation. No saved values or mappings change. Blank/invalid values display
  “Not set”. Body Stats reuse the existing dashboard number typography.
- Tiles reuse `DashboardGlassCard`'s pearl variant and `ProfileGlassLighting`,
  giving graphite glass in Dark Mode and pearl glass in Light Mode. No shared
  theme or navigation styling changes were made.

## Header and responsive layout

- Standard phone avatar: 152 logical pixels; very narrow content: 140; wide: 144.
  Four pixels of padding surround the existing avatar with a restrained green
  border/halo. Name and outlined Edit Photo sit beneath it on phones.
- Tiles have a minimum height of 118 logical pixels (86 for horizontal Body Type)
  and grow for longer values or larger text rather than clipping.
- At 820 logical pixels of available content width, the header becomes horizontal
  and Body Stats/Fitness Profile sit side by side. Content is capped at 1080.
  Text scaling above 1.5 keeps the vertically stacked arrangement.
- The existing iOS, demo and Duo-specific/embedded presentations remain on their
  previous path. This is reusable available-width responsiveness, not hinge-aware
  Duo integration. No protected worktree was accessed for writes.

## Photo management and editing

The existing photo system was already complete and is reused unchanged:

- Android gallery selection through `image_picker`.
- Genuine square interactive crop through existing `crop_your_image` 2.0.1,
  including orientation normalization, pan and pinch zoom.
- Circular preview and explicit Use Photo confirmation; cancelling does not save.
- Replacement, removal/initials fallback, UUID-scoped private local storage and
  existing sign-out/account switching behavior.

No dependency was added or changed. Photos remain local to this device/account;
there is no cross-device synchronization. The existing Edit Profile API flow is
unchanged and updated account values reach the dashboard.

## Validation

Formatting, focused analysis of the three source and three test files, and
`git diff --check` passed. The following focused command passed **37 tests**:

```sh
flutter test --no-pub --dart-define=PROFILE_REVIEW=true \
  test/profile_dashboard_test.dart test/profile_personalization_test.dart \
  test/profile_photo_crop_test.dart test/profile_navigation_test.dart
```

Coverage includes actual saved imperial values/BMI, Edit Profile updates,
privacy, menu/back/logout actions, missing values, long names/preferences,
280/320/426/900 logical widths with 1×/2×/3× text, wide max-width behavior,
large-text fallback, and legacy iOS/embedded composition. Photo checks cover real
crop pan/pinch and resulting pixels, preview/confirm/cancel, replacement/removal,
failed writes, recreated storage controllers and UUID isolation.

The existing Pixel 10 Pro Flutter session was hot reloaded. Live checks verified
the compact Profile screen, Details sections in both themes, the native Android
gallery opening/cancellation, and a 1280×900 logical wide viewport. Display
overrides were reset to physical 1280×2856/density 480. Dark Mode was restored.
The app process remained PID 15760 throughout.

No real profile/photo/database record was changed. Actual app restart and real
account photo replacement/removal were not performed during this task;
persistence and photo mutations were validated in isolated tests using real
temporary local files and recreated controllers. This preserves the live debug
session and account data.

## Review captures

Directory: `/Users/isaac/Desktop/DigiGym-Profile-2.1-review/`

- `01-main-profile-dark.png`
- `02-profile-details-dark-top.png`
- `03-profile-details-dark-stats.png`
- `04-profile-details-dark-bottom.png`
- `05-profile-details-light-top.png`
- `06-profile-details-light-stats.png`
- `07-profile-details-light-bottom.png`
- `09-profile-details-wide-android.png` — real resized Pixel viewport.
- `cropped-avatar-dark-fixture.png`
- `cropped-avatar-light-fixture.png`
- `wide-dashboard-fixture.png`

Fixture captures are explicitly labeled and use a two-color test pattern passed
through the real crop screen. They never write to the authenticated account.
The temporary native gallery capture was removed after verification.

## Files changed for this task

1. `lib/screens/profile_screen.dart`
2. `lib/screens/profile_details_screen.dart`
3. `lib/widgets/profile_fitness_dashboard.dart` (new)
4. `test/profile_navigation_test.dart`
5. `test/profile_personalization_test.dart`
6. `test/profile_dashboard_test.dart` (new)
7. `docs/profile_2_1_android.md` (new)

Existing Profile test expectations were updated for the intentional dashboard and
Settings changes; stale expectations for content accent, privacy-safe semantics
and the already-existing Getting Started destination were aligned with current
approved behavior. Photo/crop/storage implementation files remain unchanged.

## Git and environment safety

The task-start SHA-256 manifest was compared against all existing tracked and
untracked nonignored files. Only the four existing Profile source/test files
listed above changed. All pre-existing DigiGym 2.4 changes and the three older
detailed-workout files remain byte-for-byte unchanged. Navigation, shared themes,
backend source and dependency files also remain byte-for-byte unchanged.

Final status: **17 modified tracked files, 6 untracked files, nothing staged**.
Of these, 13 modified and 3 untracked files predate Profile 2.1. The preserved
pre-existing files are:

```text
 M lib/models/daily_overview.dart
 M lib/models/workout_session_draft.dart
 M lib/screens/dashboard_screen.dart
 M lib/screens/home_screen.dart
 M lib/screens/nutrition_workspace.dart
 M lib/services/workout_session_controller.dart
 M lib/widgets/daily_overview_card.dart
 M lib/widgets/meal_recommendation_card.dart
 M lib/widgets/workout_streak_dialog.dart
 M test/goldens/workout_streak_popup_dark_android.png
 M test/goldens/workout_streak_popup_light_android.png
 M test/ui_consistency_test.dart
 M test/workout_streak_dialog_test.dart
?? docs/android_2_4_refinements.md
?? lib/models/workout_guidance.dart
?? test/android_24_refinements_test.dart
```

HEAD remains `25b6bd44a4b52b60ab8c685a47ccd65eba1cb067`. No commit, push, merge,
rebase, reset, backend/database modification or other-worktree write occurred.
The original emulator, app, Flutter debug service, isolated backend and PostgreSQL
processes remain running. No Duo or offline-demo integration was started.
