# Duo 3.0 and 3.1 integration review

Integration branch: `isaac/duo-3-integration` in
`/Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration`.
Functional foundation: Android `6ca789a73a0e110e6aa83753f4e3f3107ebbc250`
(includes `25b6bd44a4b5`). Visual/layout reference: Duo
`ec155a37dba9a0aace1ea98f672a156a31d6fe19`.

The 3.0 verification below describes the Android integration. The 3.1 follow-up
at the end records the iOS platform-gate correction and actual iPhone Duo review.

## Composition and state

The existing Duo navigation widget, 56 × 252 rail, 20-point column spacing,
native pose stream, glass components, themes, branding and assets are reused.
No navigation styling or theme source changed. Legacy iOS native pose behavior
is retained. Android uses the same layouts when the available window is at
least 840 × 560 logical pixels, or separating display features are reported.
Narrow Android windows retain the floating bottom bar. There is one navigation
presentation at a time; a tall keyboard can temporarily hide the rail.

`DuoWindowGeometry` adapts Flutter's existing display-feature/sub-screen API
and the existing native navigation regions. Actual reported separators determine
pane widths; no physical Duo hinge coordinates are hardcoded. Pane MediaQuery
data is rebased to its content region. Horizontal folds, small panes and large
text have a single unobstructed-region fallback. Headers, dialogs and pushed
forms/details avoid reported separating features through the existing layout
helpers and `DuoSafeRoute`.

Home owns the existing nutrition, grocery, schedule, workout session and
checklist controllers. A stable page subtree preserves the selected page's
state while changing composition. There are no new repositories, persistence
schemes, backend endpoints or progress calculations.

| Screen | Integrated content and wide presentation |
| --- | --- |
| Home | Current continuous rings, neutral rest/recovery status, metric actions, weight/BMI, week/calendar/history and authoritative streak. Metrics and activity occupy the original separate sections. |
| Workout | Existing recommendation/schedule-preview panels, fixed tabs, direct day selection, checklists, Guide, timer, recording restrictions and grouped/filterable history. |
| Meals | Current Diary summary and entries in separate scrolling panes; Discover list and embedded recipe detail share selection and logging actions. Search text survives resizing; plans keep the current CRUD flows. |
| Groceries | Current basket/progress card and filters beside the item list, with the existing Add, purchase, removal and Undo actions. |
| Profile | Existing account/settings and detail workspace; Profile 2.2 supplies a horizontal identity header and eight current tiles. Camera/photo routes reuse the existing local workflow. |

Phone composition is unchanged. Wide portrait retains compact/stacked layouts
where the original arrangement or available space calls for them. Wide recipes
use the existing embedded scrolling component with bounded pane height.
Android startup waits for a nonzero surface before building dashboard rings.

## Verification

- Formatting and focused analysis: clean.
- New integration checks: 8 passed. All five destinations in both themes at
  320 × 700, 426 × 952, 1280 × 900 and 900 × 1200; one navigation; profile tiles;
  dynamic rest/recovery and streak; recipe logging/plan creation/grocery Undo;
  timer, checklist, query and controller identity across resizes; startup;
  synthetic vertical/horizontal separators, large-text fallback and a pushed
  photo route.
- Existing Android 2.4, Profile dashboard/personalization/crop/navigation,
  nutrition, grocery filter and workout checklist checks: 80 passed.
  The 11 nutrition checks also passed again after the embedded recipe fix.
- Existing Duo Profile: 9 passed, including independent scrolling with 3× text
  and keyboard. The full-screen Android test now explicitly uses phone width.
- Duo landscape: 27 passed, 4 existing Dark Mode golden mismatches.
- Other Duo Home/portrait/UI checks: 39 passed, 9 existing failures.
- Exact phone comparison against a clean temporary export of Android `6ca789a`:
  all five screens in both themes matched pixel for pixel (2 parameterized
  tests). No protected worktree was used to run or generate these checks.

The 13 legacy failures were reproduced on the unchanged Android checkpoint:
older Home and screen golden references, calendar/title/color expectations,
and two legacy Home interaction expectations. All generated golden failure
images were byte-identical between the clean checkpoint and this integration.
They are baseline test debt, not newly accepted screenshot changes. Golden
assets were deliberately not regenerated. No new integration check fails.

Native Android review uses a separate fresh `DigiGym_Duo3_Preview` device on
`emulator-5556` (Android 36.1, arm64). Production widgets/controllers are injected
with clearly identified local fixture data from an entry point outside the
repository; network access is disabled for that preview. The original signed-in
device and its saved data are never resized or edited. The native review covers
the five wide screens, schedule selection, set marking, timer start/pause,
recipe logging and calorie/macro refresh, grocery Add/purchase/Undo, and Profile. Native gallery selection, crop preview and local photo saving also
passed on the separate device. Light Mode, 900 × 1200 wide portrait and
426 × 952 phone resizing retained the 1/17 set mark and 1,280-calorie fixture total.

This validates layout and interaction, not new server behavior. No physical
Surface Duo or real hardware hinge was available. Synthetic test rectangles are
layout fixtures only; the emulator's resized window does not report a real hinge.
Physical hinge/camera behavior and final aesthetics still need manual approval.

## Review images

Ten fixture screenshots are outside Git in
`/Users/isaac/Desktop/DigiGym-Duo-3-review`:
`01`–`06` unfolded Home, Workout, Meals, Groceries, Profile and Profile Details
in Dark Mode; `07`–`08` folded Home/Workout; `09`–`10` unfolded Meals and Profile
Details in Light Mode. Filenames explicitly identify fixtures.

## Safety and retained limitations

The original Android and Duo branches, statuses and tracked/untracked source
hashes match the pre-task snapshot. The offline-demo branch/status are unchanged;
its existing private signing modification remains untouched. The excluded
uncommitted workout draft/controller extensions were not copied, and the
unapproved guidance file is absent. The committed draft/controller versions
match Android `6ca789a` exactly.

No backend, protocol, client configuration, schema, database record, signing,
demo entry point or dependency file was changed. No backend/database process
was duplicated. Original emulator, Flutter debug session, isolated Serverpod
and PostgreSQL remain available, alongside the separate local preview.

Groceries remain session-only; checklists and photos remain device-local and
account-scoped. Recovery-only assignments still cannot record strength-workout
completion. The server remains authoritative for streaks; historical rest-neutral
streak semantics and historical nutrition-target limitations are unchanged.

This branch is ready for manual visual review, with the baseline test debt and
hardware verification limits above. Checkpoint is local only; no push or merge.


## Duo 3.1 — iOS parity and native iPhone Duo review

Baseline: `dd545ab221bb`, branch unchanged. Android authority is the committed
`6ca789a73a0e110e6aa83753f4e3f3107ebbc250` tree, never the excluded uncommitted
workout extensions. Both implementation phases were completed in order: compact
iOS Dark/Light functional checks passed before the unfolded composition changed.

### Diagnosis and parity inventory

The current models, services, themes, assets and dependencies were already
identical to the approved Android tree. Android-only rollout conditions still
selected old iOS Home, grocery and Profile content, old Meals presentation, and
omitted the checklist injection that enables current Workout assignment behavior.
This was a rendering/initialization gate problem, not missing backend features.

| Area / workflow | Before 3.1 | Shared implementation now used on iOS / Duo | Evidence |
| --- | --- | --- | --- |
| Home overview / progress | Old iOS dotted widget; current calculations already present | DailyOverviewData/Card/Rings; saved-history precedence, partial checklist, neutral rest/recovery, calorie/consistency calculations unchanged | Compact iOS and native geometry tests, Android 2.4 tests, actual Home in both themes |
| Home week / month / metric actions | Shared current widgets; modern history action gated | Current weekday popup, calendar/history, weight/BMI dialogs | Shared tests; actual streak → grouped History → calendar filter; live values retained |
| Streak popup / refresh | Refined content and history refresh gated | Current authoritative count, flame/encouragement, completion/activity-only distinctions, compact status, History action | Actual popup and history, current component tests |
| Workout tabs / schedule / previews | Current source present; behavior depended on missing checklist | One schedule/session/checklist; direct day selection, chips, expanded guidance, fixed tabs, More Workouts, timer and execution restrictions | Assignment/checklist and integration tests; native future-day selection updates both panels |
| Workout persistence / history | Shared controllers already current | Same account/date/plan-scoped marks, timer storage, grouped/filterable records, existing completion API | Current service/widget tests; native folding retains the running controller and set mark; real history reads only |
| Meals Diary / editor / entry actions | Functional code current; iOS visual refinement gated | Current day controls, totals/macros, entry actions and precise serving editor | Shared nutrition/controller tests and iOS memory-source logging; actual 1,230-Cal diary |
| Discover / recipe / search | Duo layout present; green calories/colored icons/old weights | Orange calories, neutral icon containers, semibold text; bounded embedded detail; one selection/query/controller | Both themes and native widths tested; actual Dark Discover reviewed; search/selection retained across poses |
| Plans / plan dialogs | Already current and shared | Existing creation, rename/copy/delete, plan editing and food actions | Nutrition and current integrated plan tests; actual existing plan opened without writes |
| Groceries / form / filters / Undo | iOS selected legacy workspace | Current basket/counts/lavender progress/Add card; categories left, purchase filters and items right; compact row retained | Shared Add/validation/category/filter/removal/Undo tests; iOS wide flow; real check/uncheck updates summary immediately |
| Profile menu / settings / editing | Current Profile 2.2 disabled on iOS | Compact identity, Settings, existing editor including Age, appearance, preferences, support/account routes | Shared navigation/edit tests including narrow/3× text; real account/settings/editor reviewed |
| Details / photos / local privacy | Old details rows and no current personalization injection | Horizontal embedded header, camera action, exactly eight semibold tiles; same local account-scoped photo and email preference storage | iOS folded/portrait/unfolded tests, actual Details; crop/pan/zoom/confirm/cancel/replacement/removal/isolation tests |
| Native photo compatibility | Android lost-result API could be called on iOS after an interrupted picker | Lost-result recovery is Android-only; denied-access copy names the actual OS | iOS recovery regression; real iOS PHPicker opens and cancels without native configuration changes |
| Responsive routes / navigation / assets | Existing native region system already current | Same native poses/rail/pill and artwork; reported Flutter separators also protect iOS pushed routes | Geometry/state tests and real fold/rotation review; navigation, theme and assets byte-unchanged |

### Intentional responsive composition

Unfolded Home has one left pearl/graphite overview card: heading, centered
240-point rings, divider, then the three unchanged metric actions. The ring
painter, 15-point stroke, 3.5-point spacing, rounded endpoints, highlights,
neutral status treatment and empty center are unchanged. Right: Your Week,
Monthly Activity, then Weight/BMI. No redundant calorie card is rendered.
Compact Home keeps the approved rings/legend row and shared body-metric cards;
legacy portrait wrappers no longer add a second glass surface to those metrics.

Workout retains the recommendation/timer left and schedule/preview right.
Meals retains Diary summary/entries and Discover list/detail panes. Groceries
moves only category/status control placement in the existing shared workspace.
Profile retains account/settings left and selected content right. All layouts
use the existing region/constraint system and shared controllers, with natural
scrolling. Demo/offline behavior and protected worktrees were not migrated.

### Verification and limits

- Changed Dart formatting and focused analysis: clean.
- Focused verification: **115 distinct checks passed** (114 in the combined run,
  then eight iOS checks including one added demo-preservation check). Coverage:
  iOS parity, Duo integration, Android
  2.4, Profile dashboard/navigation/personalization/crop, Workout assignment and
  checklists, nutrition/controller, and grocery card/filter tests.
- Eight new iOS checks cover current compact content in both themes, actual
  native Duo landscape/folded/portrait geometry, Home placement/card height,
  memory-source food logging/plan creation/grocery filters/Undo, interrupted
  gallery recovery, unchanged demo presentation, and checklist/running timer/query/recipe state across poses.
- No legacy golden was regenerated. The separately inspected old
  `live_workout_ui_test.dart` still has 10 obsolete fixture/UI failures: nine
  reproduce on an unchanged temporary export of `dd545ab221bb`; the additional
  iOS Light timer case expects the retired ungated iOS rendering path. The
  current timer/state checks pass. The previous 13 documented legacy failures
  were not rerun or repaired in this task.
- Actual Apple iPhone Duo, iOS 27.2: all five unfolded destinations reviewed;
  Home and Groceries checked in Light Mode; folded Home and unfolded portrait
  reviewed. Streak/history/date filter, selected-day restrictions, recipe detail,
  plans, Profile settings/editor/Details and gallery open/cancel were checked.
  Live shopping was checked then restored to 0/9. No backend records were edited.
- **Manual verification remaining:** the native Photos grid is not exposed by
  the available accessibility controls, and coordinate input was unavailable.
  Actual native photo selection followed by crop gestures/save was not exercised.
  The shared crop/confirm/cancel/storage workflows pass automated tests. Final
  aesthetics and this native end-to-end gesture remain for user approval.
- Existing limitations are retained: groceries are session-only; profile photos
  are device/account-local; notifications/account actions have only their existing
  supported behavior; no new server capabilities or detailed-workout extensions.

Eleven actual simulator images (not fixture captures) are outside source at
`/Users/isaac/Desktop/DigiGym-Duo-3.1-review`: `01` Home Dark, `02` Workout Dark,
`03` Diary Dark, `04` Discover Dark, `05` Groceries Dark, `06` Profile Dark,
`07` Details Dark, `08` Home Light, `09` Groceries Light, `10` folded Home Light,
`11` unfolded portrait Home Dark. Generated legacy test diagnostics are moved
there as well. No screenshots or diagnostic images are included in source.

The existing `digigym-duo-ios` screen/Flutter process was reused. One Hot Restart
was required to initialize newly enabled iOS checklist/personalization bindings;
normal updates used Hot Reload. The signed-in account and saved data were retained. Native review observed
1,230 calories, 165.3 lb, BMI 24.5 and authoritative streak 2; daily values still
follow the real local date. App is left on unfolded
landscape Home in Dark Mode with the persistent Debug session running.
No dependency/native/signing/backend/database/navigation/theme/asset changes,
no staging, commit or push. Both generated Swift lockfiles remain untouched.
Protected Android, original Duo and offline-demo heads/status/file hashes match
the task's starting snapshot.


### Changed implementation files

Screens: `dashboard_screen.dart`, `grocery_screen.dart`, `home_screen.dart`,
`nutrition_workspace.dart`, `profile_details_screen.dart`,
`profile_picture_screen.dart`, `profile_screen.dart`, `workouts_screen.dart`
(all under `lib/screens/`).

Shared: `lib/widgets/daily_overview_card.dart`, `lib/widgets/duo_layout.dart`,
`lib/services/local_profile_personalization.dart`.

Tests: new `test/ios_duo31_parity_test.dart`; existing fixture helper
`test/duo_3_integration_test.dart`; current iOS dashboard expectations in
`test/profile_dashboard_test.dart` and `test/profile_navigation_test.dart`.
This documentation file records the audit and review limits. Fifteen tracked
files are modified and one new implementation test is untracked. No file is
staged. The two pre-existing untracked Swift lockfiles remain unchanged.

## Duo 3.2 — Home, Streak and History refinements (November 23, 2026)

This section supersedes the 3.1 ring-size and natural-landscape-scroll notes
above for Home. All previous 3.1 implementation work remains in place and
uncommitted. Only four production Dart files changed during 3.2:

- `lib/screens/dashboard_screen.dart`
- `lib/widgets/daily_overview_card.dart`
- `lib/widgets/workout_streak_dialog.dart`
- `lib/screens/workout_history_screen.dart`

### Home

Folded Weight/BMI retain their typography, Doto values, icons, glow, horizontal
padding, glass and equal height. Compact vertical padding is reduced from eight
to two points on each edge, reducing normal folded height by roughly 12–15%.
Unfolded metric-card dimensions retain their existing natural sizing. Rest and
non-recording recovery status now use the existing SoftGlowIcon with silver/slate
color, unchanged moon shape and size, and no completion credit.

Normal native unfolded landscape uses a bounded dashboard with natural right
cards and a left overview that follows the right column's measured height.
Header/section/divider gaps and the ring diameter adapt to usable height. All
three rings, the divider and the full legend remain in one card. Ring calculation,
15-point stroke, 3.5-point gap and painter are unchanged. Both columns fit without
page scrolling, including a six-row calendar month. Reduced usable height or
larger text returns to readable natural scrolling. The fit path requires native
landscape, at least 580 points of usable content height and text scale up to 1.1.
Calendar state survives folding.

### Workout Streak

Current iOS presentation uses compact spacing and indicators in folded/portrait
layouts, and summary left / seven days, legend, note and status right in unfolded
landscape. All existing content fits without internal scrolling at the three
normal native Duo poses in both themes. Extreme text scaling retains a scrollable
fallback; the status and close control remain accessible at 3×. The History action
is an orange icon with transparent background and no border/container; its
invisible target is 48 points. Count, classifications, policy and refresh/history
behavior use the same existing sources.

### Workout History

The normal header reads exactly `Workout History`, fitting folded portrait.
Native unfolded landscape uses the existing DuoColumns infrastructure: grouped,
independently scrollable history left, existing saved detail content right. The
most recent row is selected initially. Selection uses the saved session ID,
preserves a still-visible selection when filtering, selects the newest remaining
result otherwise, and clears honestly for empty results. No new data controller
or invented metrics are introduced. A subtle border identifies the selected row.

Compact layouts retain the existing detail bottom sheet. Unfolding a sheet into
landscape dismisses only that sheet and shows the selected session in the right
pane. Filter, selected ID and list offset survive transitions. Same-day records
were verified separately in the live account: 12:16 AM has saved active time;
12:13 AM does not, and its detail correctly omits that unavailable value.

The unwanted bottom strip came from History's outer bottom SafeArea boundary.
As on the approved Home solution, that boundary is removed and the same bottom
clearance is included inside the list/detail scrolling padding. Content can
scroll fully into view while the page background reaches the bottom edge. No
native/system UI setting or global styling changed. Actual rendered simulator
pixels show no separate strip in folded portrait, unfolded landscape or unfolded
portrait, including representative Light Mode.

### Focused verification and handoff

- Formatting and focused analysis are clean.
- **38 distinct focused checks passed:** 37 across Duo 3.2, iOS 3.1 parity,
  Workout final polish, Android 2.4 and Streak activity tests, plus the existing
  History loading/error/retry/details/cancel/owned-deletion test against its
  in-memory fixture. No live records were deleted or created.
- The new seven-check `test/duo_32_refinements_test.dart` covers normal native
  layouts in both themes, six-row calendar alignment, ring values/moon styling,
  full popup fit, icon decoration/target, same-day identity selection, filters,
  nonzero list offsets across selection/folds, sheet transition, empty history,
  and extreme-text fallback.
- Existing test updates are limited to native pose propagation in
  `test/duo_3_integration_test.dart`, adaptive ring sizing in
  `test/ios_duo31_parity_test.dart`, moon glow in
  `test/android_24_refinements_test.dart`, and the count-free title in
  `test/workout_final_polish_test.dart`. No legacy goldens were regenerated;
  unrelated legacy failures were not repaired or rerun.
- Native Apple iPhone Duo, iOS 27.2: folded and unfolded Home/Streak/History,
  same-day selection, folded detail sheet followed by unfolding, unfolded
  portrait History and representative Light layouts were reviewed. The final
  app is on unfolded landscape Home in Dark Mode. Only Hot Reload was used;
  the original persistent `digigym-duo-ios` session remains attached and running.
- Current live read-only values were 640 / 2,009 calories, 165.3 lb, BMI 24.5
  and authoritative streak 2. No application/backend/database/account records,
  service configuration, Meals, Groceries, Profile, navigation, theme definitions,
  dependencies or native source changed during 3.2. No services were restarted.
- All three protected worktrees retain their prior heads, status and file hashes.
  The two pre-existing untracked Swift Package lockfiles retain their hashes.
  Nothing is staged or committed. Total working status is 19 modified tracked
  files, two untracked implementation tests (3.1 and 3.2), and the two preserved
  Swift lockfiles.
- Remaining layout limit: unusually large text or reduced dimensions use safe
  scrolling rather than hiding content. Final aesthetics remain for user review.
  The separately documented 3.1 native photo-gesture limitation is unchanged.

Eleven actual simulator screenshots are outside the source worktree at
`/Users/isaac/Desktop/DigiGym-Duo-3.2-review`:

| File | Native review |
| --- | --- |
| `01-home-folded-dark.png` | Compact metric cards and neutral moon glow |
| `02-home-unfolded-dark.png` | Full dashboard fits; overview/metrics align |
| `03-streak-folded-dark.png` | Entire compact popup and status |
| `04-streak-unfolded-dark.png` | Entire wide popup; icon-only History |
| `05-history-folded-dark.png` | Full title and clean bottom edge |
| `06-history-unfolded-dark.png` | Two panes, recent session, clean bottom edge |
| `07-history-second-session-dark.png` | Distinct second session on the same day |
| `08-home-unfolded-light.png` | Pearl Home, fitted columns |
| `09-streak-unfolded-light.png` | Full pearl popup |
| `10-history-unfolded-light.png` | Pearl list/detail and clean bottom edge |
| `11-history-portrait-light.png` | Portrait list and clean bottom edge |

## Duo 3.3 — Responsive refinement and local workout plans (November 23, 2026)

This pass preserves the uncommitted 3.1/3.2 work and remains uncommitted itself.
No Serverpod, database, authentication, execution, calorie, streak, checklist,
Profile/photo, dependency, native/signing or navigation-artwork changes were made.

### Global alignment and clipping

`DuoHeaderInset` supplies one iOS-native unfolded-landscape content inset from
28% of the reported status-strip width (23.52 points for the current 84-point
reservation). It updates the content MediaQuery's top padding, allowing existing
SafeArea/AppBar layout to reserve that space while atmospheric backgrounds still
paint the full page. It is shared by the Home shell and full-screen DuoSafeRoute
pages, guarded against nested application, and disabled for folded, portrait,
standard phones and dialogs. System geometry, rail placement and Login remain
unchanged. The old expanded toolbar treatment is retained for other platforms.
Native review shows the Home artwork and the main screen titles aligned
approximately with the clock area.

For iPhone Duo landscape Workout and Groceries, the redundant outer bottom
SafeArea is removed; clearance stays inside each scrolling panel. History's
folded detail sheet is height-constrained and has its bottom padding inside the
scroll view. Both effects were verified on the real simulator: final Grocery
item Olive oil, expanded final Workout exercise with its last instruction, and
folded History's final Plank description are fully reachable and visible without
an obstructing strip. The existing History detail contents and landscape
master-detail presentation are retained.

### Home

- Light Home uses the Login contrast technique: a narrow neutral, shape-following
  shadow behind green ink, using the form treatment's approximate .6-point blur
  and .44-point downward offset. Original artwork is composited unchanged above
  it. The new opt-in does not affect Dark artwork or branding assets.
- Folded iOS metric contents move down three points in paint, preserving their
  existing dimensions, equal heights, horizontal position, typography and glow.
- Native iOS unfolded content allocation is approximately 40/60 rather than
  50/50. The right side retains Week, Month and Weight/BMI. The original 3.2
  DailyOverviewCard/ring painter and diameter calculation are byte-unchanged in
  this pass: all three rings, their thickness, data, divider and vertical legend
  remain in one card. No extra statistic or calorie card was introduced.
- Standard landscape Home still has zero page scroll extent, including a six-row
  calendar month in both themes. The fit-height threshold accommodates the new
  shared header inset; unusually large text or reduced space uses readable
  scrolling. Android's prior column allocation and height threshold are retained.

### Workout and My Workouts

Native iOS landscape uses Meals-style underline tabs: My Plan, Discover,
My Workouts. My Plan embeds the fitness-level label and labeled History action
inside the current card, places the existing Weekly Schedule below it, and shows
actual Exercises-tab content in the independently scrollable right pane. Both
sides use the same selected date, schedule, checklist and session. A selected-date
parameter now highlights the chosen day independently of the Today label;
default Home schedule behavior is unchanged. Preview restrictions, timer,
checkmarks, instructions and supported Guide/View Plan actions are preserved.
Large text that cannot fit both minimum pane widths gets a natural stacked
scrolling fallback.

Discover retains the existing catalog, duration/exercise chips and descriptions.
Selecting a catalog entry updates the exercise preview on the right without
changing the assigned plan. Existing View Workout behavior is reused. Compact
and portrait layouts retain My Plan / Exercises / More Workouts and their
existing functionality, with an additional labeled My Workouts entry. Custom
plans also use a readable stacked list/preview there. Selection is kept while
switching the Workout tabs and across poses; an open editor keeps its draft
across folding and confirms before discarding unsaved changes.

Custom planning supports name validation, seven days, existing catalog exercises,
rest days, positive sets/reps/seconds, save, reopen, edit, multiple plans and
confirmed deletion. Repetition and timed exercises use the existing Exercise
prescriptions. The catalog is derived from the current user's existing primary
and alternative WorkoutPlan definitions; no independent exercise database or
media is added.

Local persistence is provided by `LocalWorkoutPlans`, using the existing
FlutterSecureKeyValueStorage pattern. Its separate versioned key is
`digigym.customWorkouts.v1.<UUID-v5-of-auth-account-UUID>`. Each plan and assigned
exercise has a stable UUID; catalog identity is derived from the exercise name.
Writes are serialized and publish updated state only after storage succeeds.
Failed writes retain the draft and previous saved plans. Invalid or oversized
stored documents fail safely, retain original bytes and offer Retry rather than
silently overwriting them. Validation limits are 50 plans, 30 exercises per day,
100-character names, 1–20 sets, 1–500 repetitions, and 1–3,600 seconds per set.

These are device/account-local planning documents. They do not synchronize,
execute, replace the assigned schedule, modify checklist data, create history,
award completion/streak credit, or invoke any backend mutation. No new backend
capability is implied. No protected offline-demo worktree was modified. For a
future demo, inject a KeyValueStorage through HomeScreen.customWorkoutStorage or
instantiate LocalWorkoutPlans with a demo-owned store and use the normal
Workout → My Workouts entry point; do not reuse a live account's storage key.

Native create/save/reopen/edit was exercised with one locally retained
**Duo 3.3 Review Plan**: Monday Bodyweight Squats 3 × 15, Tuesday Plank 2 × 45
seconds, remaining days Rest Day. The unsaved editor survived folding. This plan
was reopened through a new store instance after leaving and returning to
Workout. Native deletion was not performed on user data; confirmation, cancel,
delete and subsequent re-read were verified with isolated in-memory tests.
The local review plan is left available for manual inspection.

### Meals, Groceries and preserved areas

Add Food is now an OutlinedButton.icon in the shared NutritionWorkspace, using
the existing rounded outline treatment, green text and plus icon in both themes
and all layouts. Other green buttons are unchanged. This updated shared source
also covers Android builds from this worktree; the protected standalone Android
reference is untouched and would require a separately approved synchronization.

Meals My Plans uses a left list/actions and right embedded instance of the
existing MealPlanEditor on usable native landscape widths. Selection is by plan
ID and retained across layouts. Creation, rename, duplicate, delete, seven-day
editing and explicit Log This Meal still use the existing controller/services.
Compact, portrait and enlarged-text cases retain full-screen plan navigation.
Diary/Discover calculations, logging, icons, cards, macros and flame artwork
remain unchanged. Native review opened the existing My Meal Plan without edits.

Groceries preserves its summary, basket, progress, Add Item, status filters and
items. Landscape replaces only the category popup with persistent 44-point
category rows and actual state-derived counts on the left. Category and purchase
status use the same existing filter state. Compact/portrait retain the popup.
Native Produce + To Buy correctly showed no remaining Produce because all three
were already purchased. The original 3/9 purchased state was retained; no items
were checked, removed or added in native verification. Both Light and Dark final
item clearance were reviewed. Profile appearance, data and photo storage are
unchanged apart from the shared landscape header positioning.

### Validation, files and remaining limits

- **88 focused tests pass** in the final combined run: local storage/planner,
  3.3 responsive and editing flows, 3.2 layouts/History, iOS 3.1 parity, Workout
  assignment/checklist, nutrition workspace/controller, Grocery filters and
  Workout final polish. The new tests include failed-save draft retention,
  fresh-store persistence, multiple accounts, malformed data, confirmed deletion,
  same-day History identity, last-line clearance and 3× text fallbacks.
- Final formatting and focused analysis of 21 Dart files are clean. No new
  failures remain. Previously documented unrelated legacy/golden failures were
  not repaired, regenerated or rerun. No full backend suite was required.
- Native review covered folded Light Home/Add Food/History detail clearance,
  unfolded Light Home/Workout/Discover/custom planning/Meals My Plans/Groceries,
  Dark Home/Groceries and portrait custom-workout access. Only Hot Reload was
  used; no Hot Restart or duplicate Flutter session was required. Keyboard
  capture used during native form/scroll checks was restored to its original off
  state. Final app is on unfolded Dark Home, visible and interactive.
- Native read-only values remained 1,810 / 2,009 calories, 165.3 lb, BMI 24.5,
  streak 2, six saved workout records and the existing saved meal plan. No live
  backend/database/account/nutrition/history records were created or changed.
- Existing limits are intentional: custom plans are local preview/planning only;
  extreme text and small dimensions may scroll. The separate 3.1 native photo
  gesture limitation remains outside this task. No requested 3.3 implementation
  item remains blocked; final aesthetic approval belongs to the user.

Production files changed during 3.3 (relative to its starting snapshot):

- `lib/widgets/duo_layout.dart`, `workout_app_bar.dart`: shared native alignment.
- `lib/screens/home_screen.dart`: alignment wrapper and local-store injection.
- `lib/screens/dashboard_screen.dart`, `lib/widgets/digigym_brand_logo.dart`:
  Home allocation, centering and opt-in Light contrast.
- `lib/screens/workouts_screen.dart`, `lib/widgets/workout_overview.dart`,
  `workout_week_view.dart`, `weekly_workout_schedule.dart`: responsive Workout
  composition and selected-day presentation.
- New `lib/models/custom_workout_plan.dart`,
  `lib/services/local_workout_plans.dart`,
  `lib/screens/custom_workouts_workspace.dart`: local planning only.
- `lib/screens/nutrition_workspace.dart`, `meal_plan_editor.dart`: outlined action
  and reuse of the existing plan editor as a pane.
- `lib/screens/grocery_screen.dart`, `workout_history_screen.dart`: scoped category
  controls and scrolling clearance.

Tests changed: new `test/local_workout_plans_test.dart` and
`test/duo_33_refinements_test.dart`; fixture injection in
`test/duo_3_integration_test.dart`; current responsive expectations in
`test/ios_duo31_parity_test.dart`; explicit sheet dismissal in
`test/workout_final_polish_test.dart`. This existing report is updated. All other
3.1/3.2 files, including Profile, checklist/session services, theme definitions,
assets and the three excluded Android extensions, retain their starting hashes.

Final working state: **25 modified tracked files and 9 untracked files**:
three new planner source files, four implementation tests (3.1/3.2/3.3/local
planner) and the two preserved Swift lockfiles. Nothing is staged. Branch and
HEAD remain isaac/duo-3-integration at dd545ab221bb. No commit, push, merge or
other worktree mutation occurred. All three protected reference worktrees retain
their saved heads/status/file hashes; both Swift lockfiles retain their hashes.

Fourteen actual simulator screenshots are outside source at
`/Users/isaac/Desktop/DigiGym-Duo-3.3-review`:

| File | Native review |
| --- | --- |
| `01-home-folded-light.png` | Logo contrast and centered stat contents |
| `02-home-unfolded-light.png` | Header alignment, 40/60 allocation, full dashboard |
| `03-home-unfolded-dark.png` | Final aligned non-scrolling Home |
| `04-workout-my-plan-light.png` | Tuesday selected; schedule left, exercises right |
| `05-workout-discover-light.png` | Selected catalog entry and exercise detail |
| `06-my-workouts-light.png` | Persisted edited local plan and weekly preview |
| `07-custom-workout-editor-light.png` | Timed prescription and preserved draft |
| `08-meal-plans-light.png` | Existing saved plan embedded in right pane |
| `09-add-food-folded-light.png` | Outlined shared Add Food action |
| `10-grocery-categories-light.png` | Persistent actual category counts |
| `11-grocery-bottom-light.png` | Final shopping item fully visible |
| `12-history-details-bottom-light.png` | Final saved exercise/description clear of bottom |
| `13-workout-last-exercise-light.png` | Expanded final exercise and last instruction |
| `14-grocery-bottom-dark.png` | Dark glass and final item clearance |

## Duo 3.4 — Home layout and typography (2026-11-23)

This pass is limited to native iOS Duo Home presentation. All earlier Duo
3.1–3.3 work remains in place and uncommitted. No navigation, Workout, Meals,
Groceries, Profile, authentication, backend, or persistence behavior was changed.

### Layout measurements and adjustment order

1. Recorded the existing geometry before editing. Folded Weight/BMI cards remain
   165 × 87 logical pixels each at the native 466 × 678 fixture, with a 12-pixel
   gap. Their entire content groups move down five additional pixels (the prior
   three-pixel paint translation becomes eight). Horizontal positions, intrinsic
   dimensions, numeric and label typography, icon size/glow and glass are unchanged.
   The measured content center is within two pixels of the card center. Unfolded
   metric content retains its previous alignment.
2. Increased only unfolded landscape date-row height by 7%, from 20 to 21.4 pixels.
   November's calendar grows from 181 to 188 pixels without older-month controls,
   or 201 to 208 with those existing controls. Header padding/position, seven
   columns, date artwork, marker/selection logic, and interactions are preserved.
3. Measured that right column first, then reused its existing natural-height
   measurement for Daily Overview. In the ordinary November fixture, both columns
   grow from 414.6 to 421.6 pixels and rings from 173.6 to 180.6 pixels. With older
   month controls, they grow from 434.6 to 441.6, with rings 193.6 to 200.6. Ring
   painters, progress calculations, semantic colors, strokes and radial gaps are
   unchanged. A bounded spacer lowers the existing legend to 14-pixel bottom
   padding; its existing text/icon styles and empty right-hand area remain.
4. Native landscape cards align to the bottom of their available viewport area,
   six pixels above the unchanged rail bottom in the 951 × 669 fixture. November's
   group moves down about 27 pixels, with the approved 40/60 columns, horizontal
   positions and inter-card gaps preserved. The fixed greeting/header stays put.
   A six-row historical month can consume the spare gap below the greeting while
   retaining bottom alignment. Standard text has zero Home scroll extent; large
   accessibility text retains the existing natural scrolling fallback.

### Home-scoped typography

Today's Progress, Your Week and Monthly Activity use the existing titleMedium
family at 14 pixels, weight 500 and onSurfaceVariant in native Duo layouts,
compared with the previous 15 pixels / weight 600. Main title and greeting are
unchanged. History and See All receive the same bodySmall-derived 12-pixel style
and existing accent color, preserving their button geometry and callbacks. New
optional shared-widget inputs retain their old defaults for other consumers.
Android and ordinary iOS layouts do not opt in to these refinements.

### Verification and review artifacts

- Formatting and focused analysis of the four source files and new Home test:
  clean. Git whitespace check: clean.
- 27 focused tests passed across duo_34_home_test.dart, daily_overview_test.dart,
  and the applicable monthly_activity_calendar_test.dart cases. They cover both
  themes, four native poses, exact folded dimensions/positions, calendar row
  spacing and retained month selection, equal column bottoms, six-row fit,
  header preservation, ring data, large-text scrolling, both Home action routes,
  and unchanged standard Android presentation defaults.
- Two existing calendar color assertions still expect electricGreen #70FF45,
  while the existing content theme supplies #3CBF5F. Both failures were reproduced
  with a pre-3.4 calendar copy outside the repository. Those assertions and the
  approved application colors were left unchanged; they were reported separately
  from the 27 passing checks.
- Hot Reload succeeded in the existing digigym-duo-ios screen session. Native
  See All and History navigation were exercised without saving any workout or
  other backend data. The current live values (1,810 / 2,009 Cal, weight 165.3 lb,
  BMI 24.5, streak 2) were retained. The live account's current schedule is used;
  rest/recovery behavior is also covered by the in-memory Home fixtures.
- Actual iPhone Duo / iOS 27.2 screenshots, outside source control:
  /Users/isaac/Desktop/DigiGym-Duo-3.4-review/01-home-folded-light.png
  /Users/isaac/Desktop/DigiGym-Duo-3.4-review/02-home-unfolded-light.png
  /Users/isaac/Desktop/DigiGym-Duo-3.4-review/03-home-unfolded-dark.png

The native app is left on unfolded Dark Home with keyboard capture off. The same
Flutter Debug, Runner, screen, Serverpod and isolated PostgreSQL processes remain
running; backend and VM return HTTP 200 and PostgreSQL accepts connections. No
service was restarted. The protected team-integration, duo-responsive and
offline-demo worktrees match their saved HEAD/status/file hashes. Both existing
Swift Package lockfiles are unchanged. No backend/database record writes,
dependency changes, staging, commits or pushes were performed.


## Duo 3.5 — Workout simplification and active plans (2026-11-23)

### Architecture audit and backend decision

The current recommendation is still generated by WorkoutPlan.forUser and
alternativesForUser using saved profile data. WorkoutScheduleEndpoint persists
only Sunday-first weekday integers; WorkoutScheduling derives the repeating
weekly assignments and consecutive-strength-day recovery choices. Local checklists
are independent of WorkoutSessionController, backend completion, History and
streaks. The existing explicit markCompleted(plan) path is untimed; visible timer
controls are not necessary to keep recommended-workout saving supported.

The backend has no custom workout-plan CRUD or active-plan model/endpoint. Safe
remote support would require an owned custom-plan schema, authenticated CRUD,
active-selection persistence, generated Serverpod protocol/client changes, an
additive isolated migration, and deployment/restart of that server version. This
exceeds a small reuse of the running system near the deadline. The authorized
local fallback is implemented instead. No backend endpoint, model, generated
file, configuration or migration was changed or applied, and the healthy backend
was not restarted. No claim of remote custom-plan persistence is made.

MealPlanEndpoint already provides authenticated plan/item CRUD, duplication and
retrieval, but has no active-plan field or operation. Existing CRUD stays remote;
the active preference is device-local using the existing secure-storage pattern.
No new Meals backend capability was added. A future remote extension must keep
owned stable IDs, add authenticated storage/selection APIs and non-destructive
migrations, then explicitly validate/import compatible local plans with an
ownership strategy. This pass does not upload or erase any existing local plan.

### Workout UI and supported recording

Compact Workout uses stationary Meals-style underline tabs with the exact labels
My Plan / Exercises / More Workouts. Unfolded landscape retains My Plan /
Discover / My Workouts. A small labeled My Workouts action sits in the compact
app bar; opening that separate workspace leaves all three compact tabs inactive
rather than falsely highlighting My Plan. The title remains Workout. Enlarged
text can scroll the tab row horizontally instead of clipping labels.

The main card puts the selected day's label (Today's Workout for today) and
History on the same row. Intermediate Plan and visible Play/timer controls are
removed from the refined live Workout interface. Planned duration, workout name,
exercise count, goals, recovery/rest state and View Plan remain. Compact My Plan
has one full selected-day exercise list below Weekly Schedule, with no duplicate
preview. Unfolded My Plan retains left card/schedule and right exercises, with
independent scrollable panes and safe bottom clearance.

The explicit Mark Workout as Completed action is shared between inline exercises
and the detail page through WorkoutCompletionControls. It calls the existing
untimed completion mechanism and retains its duplicate/busy/save-confirmation
rules. Checking every set never invokes recording. Existing timer services,
immutable session snapshots, active durations and History are preserved. Retained
sessions can still be finished, checked or discarded without exposing their timer
UI. This is not a new execution engine. Legacy demo clients are not integrated or
redesigned in this pass.

Discover retains list/detail browsing in landscape, semibold titles and shared
exercise chips/expansion. Its redundant View Workout button is removed there;
compact More Workouts still opens a dedicated details route. The full DigiGym Plan
is identified as Recommended in My Plan and My Workouts, where it can be restored.
Individual Discover variants are not mislabeled as complete recommended plans.

### Active workout-plan storage and shared assignment

LocalWorkoutPlans extends the existing account-scoped v1 document with an
optional activePlanId. Its key is unchanged:
`digigym.customWorkouts.v1.<UUID-v5-of-auth-account-UUID>`.
Old documents, plan IDs and exercise IDs are retained. Plans and active selection
are written atomically in the same serialized document. Failed writes keep the
previous published state. Deleting the active plan clears the reference in that
same write and safely restores the generated recommendation. Stale/malformed
selection metadata falls back without deleting valid plans. Malformed plan
collections retain their original bytes and surface the existing Retry behavior.

WorkoutScheduleController now supplies one week(user, date) assignment resolver
for Home, Weekly Schedule, selected-day cards and exercise views. It adapts an
active custom plan through the existing AssignedWorkoutDay/WorkoutPlan interfaces;
Monday-first custom day data maps to the existing Sunday-first week view. The
profile recommendation and its backend weekday choices are never overwritten.
A custom schedule remains usable while the recommended schedule request is
pending or unavailable. Runtime account checks reject cross-account binding.

My Workouts supports Use as My Plan, accurate Active Plan status, Switch Plan and
Restore DigiGym Plan, without routine confirmation dialogs. Existing create,
validation, reopen, edit, destructive confirmation and deletion flows are reused.
Semibold titles, shared seven-day controls and WorkoutMetricChips unify preview
and editor prescriptions without changing their values. Seven equal controls fit
normal unfolded panes; genuinely narrow/enlarged views use horizontal scrolling.

Custom plans are useful for active scheduling and exercise review, but recording
custom workouts is not supported. They do not receive a session/completion action
or a misleading interactive recorded-workout checklist. A stale recommended route
loses recording permission when a custom plan becomes active. Home does not borrow
recommended checklist marks for custom prescriptions. Existing saved History,
backend completion policies, streaks, calorie values and activity records remain
authoritative and unchanged. Switching plans does not rewrite saved sessions.

### Meals plans and diary separation

LocalMealPlanPreference stores a validated backend plan ID under
`digigym.activeMealPlan.v1.<UUID-v5-of-auth-account-UUID>` using secure device
storage. Only IDs present in the current account's backend-owned plan library can
be activated; a missing/deleted ID is not shown as active. Writes serialize and
publish only after successful persistence, with visible failure/retry behavior.
The preferred preview waits for the saved preference to load, while explicit
user previews stay independent. Account changes do not reveal old selections.

My Plans offers Set as Active Plan and Active Plan on this device through the
existing list/editor. Activation does not duplicate a plan or log any food.
Backend plan/item CRUD and explicit Log This Meal behavior remain unchanged.
Headings and plan names are semibold; planned calories use ordinary semibold
numerals only in My Plans. Protein/Carbs/Fat use the exact existing theme-aware
Food Diary semantic colors (blue/gold/purple). Meals and custom workouts share
PlanWeekdaySelector. Food Diary, outlined Add Food, Discover, orange calorie
accents, nutrition calculations, Groceries, Profile and navigation styling are
preserved. Home's approved 3.4 layout only changes its assignment data source.

### Validation and native evidence

- 74 focused tests passed: 55 active-plan/storage/nutrition/session/checklist and
  existing NutritionWorkspace cases; 16 responsive Workout/Meals and Home 3.4
  cases; 3 existing custom-planner/Meals/large-text regression cases. These include
  storage failures, legacy documents, ownership, atomic selection/deletion,
  repeated actions, delayed preference loading, restart-style store reopening,
  Monday/Sunday mapping, recommended fallback, explicit saving exactly once,
  checkmarks without automatic submission, read-only custom routines, both
  themes, fixed tab-label widths, and unchanged Home geometry.
- Scoped formatting/analysis covers 24 changed Dart files. Git whitespace checks
  are clean. No unrelated full suite or backend tests were run. The known legacy
  calendar palette assertions documented in 3.4 were not altered.
- Actual iPhone Duo iOS 27.2 review covered folded My Plan, Exercises, More
  Workouts/detail navigation, folded My Workouts activation, unfolded list/detail
  layouts, seven-day fit, custom/recommended switching, active Home schedule,
  the preserved custom editor prescriptions, unfolded portrait, both themes and
  folded/unfolded planned nutrition. Thirteen native screenshots are stored at
  /Users/isaac/Desktop/DigiGym-Duo-3.5-review (manifest below).
- The existing Duo 3.3 Review Plan was preserved: Monday Bodyweight Squats 3 x 15,
  Tuesday Plank 2 x 45 seconds, other days rest. Native activation and restore
  were exercised; it is left active for review. The existing My Meal Plan is also
  active on this device. Its 1,230 planned calories and 83.1/162.9/29.9 g macros
  remain planned. Consumed calories remain 1,810 / 2,009; weight 165.3 lb,
  BMI 24.5, streak 2, and all six existing History records remain unchanged.
- One native checkmark was toggled, revisited to verify persistence, then restored
  to its initial unchecked state. No live workout completion, food logging,
  backend plan CRUD or database-record mutation was performed during review.
- Only Hot Reload was used; no Hot Restart, full rebuild, competing Flutter
  process or service restart was needed. The original screen/Flutter/Runner and
  Serverpod/PostgreSQL processes remain healthy. Backend and Flutter VM return
  HTTP 200; PostgreSQL accepts connections. The app is left on unfolded Dark Home
  with keyboard capture off and active custom scheduling ready for review.

### Scope, Git and limitations

All earlier 3.1–3.4 work is preserved. This task changes the following 24 Dart
files plus this documentation file:
- `lib/models/daily_overview.dart`
- `lib/models/workout_plan.dart`
- `lib/screens/custom_workouts_workspace.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/meal_plan_editor.dart`
- `lib/screens/nutrition_workspace.dart`
- `lib/screens/workout_exercises_screen.dart`
- `lib/screens/workouts_screen.dart`
- `lib/services/local_meal_plan_preference.dart`
- `lib/services/local_workout_plans.dart`
- `lib/services/nutrition_controller.dart`
- `lib/services/workout_schedule_controller.dart`
- `lib/services/workout_scheduling.dart`
- `lib/widgets/plan_weekday_selector.dart`
- `lib/widgets/workout_completion_controls.dart`
- `lib/widgets/workout_exercise_list.dart`
- `lib/widgets/workout_metric_chips.dart`
- `lib/widgets/workout_overview.dart`
- `lib/widgets/workout_session_controls.dart`
- `lib/widgets/workout_week_view.dart`
- `test/duo_35_active_plans_test.dart`
- `test/duo_35_refinements_test.dart`
- `test/duo_3_integration_test.dart`
- `docs/duo_3_integration.md`

Git remains on isaac/duo-3-integration at dd545ab221bb with nothing staged and no
commit/push/branch/history operations. Remaining status: 34 modified tracked files
and 16 untracked files, including all prior work and both preserved Swift Package
lockfiles. The protected team-integration, duo-responsive and offline-demo
worktrees match their fresh pre-task HEAD/status/file-hash snapshots. No source,
settings or data in those worktrees was modified. No signing or dependency change
was made.

Remaining limitations are deliberate: custom plans and both active-plan
preferences are device/account-local and do not synchronize; custom-plan workout
recording and its streak credit are unsupported. Remote custom-workout persistence
was not implemented or demonstrated. No independent UI requirement remains pending.

Native screenshot manifest:
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/01-folded-my-plan-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/02-folded-exercises-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/03-folded-more-workouts-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/04-folded-my-workouts-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/05-unfolded-my-plan-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/06-unfolded-discover-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/07-unfolded-my-workouts-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/08-active-custom-my-plan-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/09-active-custom-home-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/10-unfolded-meals-my-plans-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/11-folded-meal-plan-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/12-unfolded-workout-dark.png
- /Users/isaac/Desktop/DigiGym-Duo-3.5-review/13-unfolded-meal-plans-dark.png


## Duo 3.6 — Workout simplification and unified local tracking (2026-11-23)

### Audit and scope

Reviewed the live Duo 3.5 implementation, local custom-plan storage, shared
assignment resolver, checklist identities/controller, explicit completion flow,
Home daily-overview projection, Meals TabBar, Home weekly card and Groceries
progress treatment. This pass reuses those components. No recommendation algorithm,
execution engine, backend endpoint, schema, migration or database change was added.
The prior 3.1–3.5 work remains in place and uncommitted. This section supersedes
3.5's custom-plan checklist restriction: custom plans now support local set marks,
while custom backend recording and streak credit remain unsupported.

### Navigation and main card

The live Workout workspace has exactly Workout / Discover / My Plans in folded,
unfolded landscape and unfolded portrait. Folded tabs use the same TabBar settings,
height, default spacing, safe content bounds and local tab theme as Meals. The
former Exercises tab and standalone My Workouts header action are removed. A
retained IndexedStack keeps the three sections' state; hidden tab animations are
disabled. Unlike the previous horizontal PageView, bringing a checklist control
into view cannot accidentally navigate to another tab. Old saved Exercises-tab
selections resolve to Workout.

The existing glass card and Doto duration remain. The selected-day heading uses
modest semibold body typography, with History at the far right and wrapping for
long dates. It shows actual local set progress using a 5-point rounded green bar
and a right-aligned X / Y sets counter. Folded/current training uses Start Workout;
other dates use View Plan. Both open the existing exercise screen without starting
a timer or recording activity. Pure rest has no action. Recovery can be previewed.
The folded action follows a subtle divider and is the final card element; storage
recovery, when needed, appears above it. Unfolded landscape has neither that action
nor its divider. The external plan-source/Switch Plan row is removed.

Rest and non-loggable recovery use full neutral status bars with the exact Home
rest palette: #5C6873 in Light and #9CA8B3 in Dark. Their labels are Rest Day and
Recovery Day, never 0 / 0 sets. The visual fill creates no completion percentage,
History, timestamp, backend submission or streak credit.

### Weekly Schedule and exercise views

Workout now uses Home's WeeklyWorkoutSchedule integrated header/divider, pearl
DashboardGlassCard, day badges, spacing and compact heading treatment. It retains
Weekly Schedule and Edit Schedule. Recommended schedule editing stays supported;
custom schedule management continues through My Plans. Day selection updates both
the card and exercise destination/permissions immediately. The day-tapping hint,
repeated time explanation and folded inline exercise list are removed.

Unfolded landscape keeps the existing column proportions and separate scroll
panes. Its right panel starts with the actual marked-set counter and Expand All,
then the existing exercise cards. Repeated workout title, duration, assignment and
exercise-count headings are removed. Other dates retain concise Preview only
context. Metric chips, expansion and instructions are unchanged.

Visible Guide entry points and their extra spacing are removed. Reusable
walkthrough/instruction models remain. The exercise detail ListView now reaches
the bottom edge, with legitimate bottom safe-area clearance inside scroll padding
rather than an outer SafeArea shortening the viewport. Native review confirmed
that the last Plank card and explicit completion button scroll fully into view
without the former gray obstruction.

Discover uses its exact name in every pose, without the old introduction. Selected
landscape cards have a subtle full-card green outline and ordinary semibold text
colors. Selecting another card updates the inline right panel. Folded View Workout
still opens a read-only detail route. Previewing never starts/saves a workout.

My Plans retains all existing create/edit/save/delete, stable IDs, account-scoped
storage, active custom selection and atomic deletion fallback. DigiGym Plan remains
a derived Recommended option and can be restored without duplicating it in local
storage. Active custom plans have a concise Active / local set tracking label.

### Shared tracking and persistence safeguards

Custom assignments adapt to the same WorkoutPlan and WorkoutChecklistController
used by DigiGym workouts. The existing v1 daily checklist key is unchanged:
`digigym.workout.checklist.v1.<account UUID>.<local calendar date>`.
The custom fingerprint additionally includes the saved plan UUID, scheduled
weekday and stable exercise UUIDs, alongside the existing ordered prescription.
Recommended fingerprints are unchanged. Different plans with identical names or
prescriptions cannot borrow marks. Edits invalidate the affected day's fingerprint
conservatively; unaffected prescriptions can retain their identity. Deleted or
retired custom prescriptions cannot be toggled. Stored marks are not erased merely
by switching plans. Malformed scoped documents retain the existing retry behavior;
failed writes publish no mark. Writes remain serialized and durable before publish.

Only today's currently assigned, normal workout permits toggles. The current-day
custom permit set refreshes with the active assignment. Other dates, recovery and
Discover remain previews; stale routes recheck account/controller/assignment
identity before interaction. Selecting another weekday never writes today's marks.

The card and iOS Home ring use progressFor(the actual assigned plan), with the
same validated/clamped fraction, including zero and unmarking. Home's layout and
colors are unchanged. Its accessibility label identifies local marks as Local set
progress. Saved partial sessions remain intact in History while the iOS progress
view can show the current local fraction. Authoritative recorded completion/legacy
logging keeps its existing completed-state priority. Local marks never add a saved
activity date or monthly/weekly/streak credit. A fully checked custom routine is
still local progress, with no custom Serverpod completion action or fabricated
receipt. The existing explicit DigiGym completion flow and duplicate/busy guards
are preserved, including retained-session recovery.

### Verification and native evidence

84 distinct focused tests passed. The main regression run passed 83 cases across
Duo 3.6 layout/tracking, updated 3.5 Workout/Meals cases, Home 3.4, existing checklist,
Android rest/recovery safeguards, active-plan/local-plan storage, session completion
and daily overview. The tracking group was then expanded to six passing cases,
adding the local-progress/immutable-partial-History safeguard (84 unique total).
Final UI recheck: all 12 cases passed after the final audit/wording corrections.
Formatting is clean and focused analysis reports no issues in the 19 changed Dart
files. No backend tests, unrelated full suite, dependency update or full rebuild.
Initial development failures exposed stale navigation expectations, lazy completion
control discovery and offstage animation ticking; these were corrected and their
focused reruns passed. No historical test failure is being counted as a success.

Coverage includes exact tabs and Meals bounds, no old shortcut/Guide, dynamic
selected-day actions, current/other dates, zero/partial/full/unmarked/zero-total
progress, neutral rest/recovery, two-column presentation, bottom safe-area scrolling,
custom and recommended checklist use, Home synchronization, controller recreation
and full widget-tree recreation using the same persisted stores, plan/account/date/
weekday/prescription isolation, malformed documents and failed writes, active-plan
deletion/recommended fallback, and explicit recommended completion exactly once.

Actual iPhone Duo iOS 27.2 review captured 17 screenshots outside the repository.
Folded Workout fits its normal viewport with the card and schedule. Light/Dark,
unfolded landscape/portrait, selected future day, recovery/rest, Discover selection,
My Plans, Guide-free details and fully scrolled final card were inspected. The
existing Duo Review Plan was temporarily activated: Monday Bodyweight Squats
3 x 15 was marked 1 / 3, with the same 1 / 3 shown in the main bar and Home ring.
The mark was revisited across navigation, then restored to zero. The original
recommended DigiGym Plan and Light appearance were restored. No custom plan was
created, edited or deleted on the live device. Native History still has the same
six records on November 20–22 and none newly recorded on November 23. Streak is 2;
consumed calories 1,810 / 2,009, weight 165.3 lb and BMI 24.5 are preserved.

Only Hot Reload was used. The original persistent screen (80055), Flutter Debug
(80059), Runner (81954), Serverpod (33246) and PostgreSQL (33289) remained running.
Backend and Flutter VM health requests return HTTP 200 and PostgreSQL accepts
connections. No service was restarted, no competing Flutter process was launched,
and no migration/database mutation was performed by this task. The app is left
interactive on unfolded landscape Light Workout, recommended plan active, with
keyboard capture off. Existing Android services were not disturbed.

### Preservation, limitations and changed files

The three protected worktrees' HEAD, Git status and tracked/nonignored-untracked
file hashes match the fresh pre-task snapshot. Both existing untracked Swift
Package.resolved files are unchanged. Meals, Groceries, Profile, authentication,
backend files, dependencies and assets match their pre-task file hashes. Home
changes are restricted to progress/assignment data and its truthful accessibility
label. No staging, commit, push, reset, stash, clean, merge, rebase or offline-demo
integration occurred. Branch remains isaac/duo-3-integration at dd545ab221bb.
Remaining Git status is 37 modified tracked files and 19 untracked files, including
all prior work; nothing is staged.

The intentional limitation remains: custom plans/checklists are device/account
local and do not sync or create backend History/streak credit. A prescription edit
conservatively starts a fresh checklist fingerprint for that affected day. Native
app restart was unnecessary; persistence was verified through controlled controller
and widget-tree recreation in tests while preserving the healthy live debug session.

This pass changes 19 Dart files plus this documentation file:
- `lib/models/daily_overview.dart`
- `lib/models/workout_checklist.dart`
- `lib/models/workout_plan.dart`
- `lib/screens/custom_workouts_workspace.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/workout_exercises_screen.dart`
- `lib/screens/workouts_screen.dart`
- `lib/services/workout_checklist_controller.dart`
- `lib/services/workout_scheduling.dart`
- `lib/widgets/daily_overview_card.dart`
- `lib/widgets/workout_exercise_list.dart`
- `lib/widgets/workout_glass_card.dart`
- `lib/widgets/workout_overview.dart`
- `lib/widgets/workout_set_progress.dart`
- `lib/widgets/workout_week_view.dart`
- `test/duo_35_refinements_test.dart`
- `test/duo_36_layout_test.dart`
- `test/duo_36_tracking_test.dart`
- `docs/duo_3_integration.md`

Native screenshots:
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/01-folded-workout-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/02-folded-selected-day-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/03-folded-recovery-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/04-folded-discover-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/05-folded-my-plans-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/06-folded-exercises-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/07-folded-exercises-bottom-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/08-unfolded-workout-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/09-unfolded-discover-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/10-unfolded-my-plans-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/11-custom-partial-tracking-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/12-home-custom-progress-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/13-unfolded-workout-dark.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/14-folded-rest-light.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/15-unfolded-portrait-dark.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/16-folded-workout-dark.png
- /Users/isaac/Desktop/DigiGym-Duo-3.6-review/17-final-recommended-workout-light.png


## Duo 3.7 — Final Home, Profile and Workout refinements (2026-11-24)

### Scope and preservation

This pass started from `dd545ab221bb3abf600a9f6e1db95d3c7aa66550` on
`isaac/duo-3-integration`, with 37 modified tracked files and 19 untracked entries,
nothing staged. A fresh SHA-256 inventory of tracked and nonignored untracked
files in all four worktrees was saved before edits at
`/private/tmp/digigym-duo37-start.json`. Existing Duo 3.1–3.6 work was retained.

The final source audit has 38 modified tracked files and 22 untracked files,
nothing staged. The three newly untracked files are `home_live_metric.dart` and
the two Duo 3.7 test files listed below. `profile_fitness_dashboard.dart` is the
one newly modified tracked file. Both preexisting Swift Package lockfiles remain
byte-for-byte unchanged. No reset, clean, stash, merge, stage, commit or push ran.

### Home

- The two existing small cards now show **Workout Time** and **Protein** on native
  iPhone Duo. The same glass, spacing, compact number/unit styles and SoftGlowIcon
  implementation are reused. The approved folded metric group remains 342 × 87
  at the normal test viewport; 126.1 g does not change its dimensions.
- Workout Time resolves today's date through the shared authenticated
  `WorkoutScheduleController.week`, including its active local custom plan.
  Profile's preferred time is never substituted. Rest, Recovery and unavailable
  schedules display truthful short states. Changing the active plan updates Home.
- Protein reads `NutritionController.todayTotals.protein.label` from the existing
  consumed-food cache. It uses the exact Meals protein color, a neutral spoon and
  fork icon, dotted numerals and normal g units. Planned meals, yesterday's food
  and another account's controller do not supply the number. Existing formatting
  handles zero, decimal values and unknown nutrition without new calculations.
- Only Home opts out of the logo's additional contrast shadow. The shared logo
  component, assets and login screen were not changed in this pass.
- Only normal unfolded landscape scales the header and streak by 1.04. The date
  rows grow from 1.07 to 1.14, adding seven points for the current five-week month.
  The equal-height layout grows Today's Progress/rings/divider naturally while
  preserving legend fonts, column proportions and bottom alignment with the rail.
  Six-week months use compact date density to keep that alignment and zero normal
  landscape scroll extent. Folded and portrait calendar density stays unchanged.

### Profile

- Native iOS defaults the wide destination to **Profile Details**. The previous
  Android default remains intact. Folded identity-card navigation still opens the
  details route, and Edit Profile remains accessible through Settings.
- Body Stats and Fitness Profile each use one frosted container with four rows,
  normal semibold values, green icons, muted labels and internal separators.
  Existing profile values and measurement formatting are reused.
- The wide right pane starts with Profile Details and has no duplicate avatar,
  name or email. Its left identity/settings pane retains its approved proportions.
  Folded details retain their existing nonduplicated identity context.
- Photo editing and camera actions are hidden in the iOS Profile UI. Stored photos,
  initials, services, storage and backend photo code remain intact.
- The BMI row's subtle info icon opens the unchanged `showDashboardBmiDialog`,
  including its current value, interpretation, glass treatment and dismissal.

### Workout and Meals

- Workout | Discover | My Plans now share a swipeable PageView, synchronized with
  tab taps and selection. A guard rejects unintended horizontal movement from
  nested programmatic reveal/scroll requests. Vertical lists, checklist switches,
  expansion, date selection and routed forms continue to work.
- Eligible current-day custom workouts have the existing-style **Mark Workout as
  Completed** action, followed by **Completed on this device**. This is a separate
  local receipt; it never checks any remaining sets or changes set progress.
- Receipts extend the existing account/day checklist document with an optional
  completion map. Existing v1 documents remain readable. The stable fingerprint
  includes custom plan ID, weekday, exercise identities and prescription. Writes
  are serialized and published after successful persistence; repeated completion
  is duplicate-safe. Account/date changes and edited/deleted prescriptions cannot
  borrow another workout's completion. Switching away preserves its saved receipt.
- The custom action has no API, workout-session submission, official History or
  streak dependency. Recommended completion retains its existing backend path.
  Other-day previews, rest and recovery retain their recording restrictions.
- My Plans keeps its tab label, with **My Workout Plans** and the short requested
  description inside. Folded layouts show a clean plan list; selecting a custom
  plan pushes a dedicated back-navigable detail screen. All seven weekdays fit at
  normal folded width; large text retains a scrollable fallback. Editing,
  activation and delete confirmation reuse existing behavior. Landscape keeps
  its original inline master-detail preview.
- Recommended and custom **Active Plan** text uses the selected Workout tab's
  theme-aware green. Inactive and Recommended labels remain distinct.
- Workout's bar now matches the actual `GroceryShoppingCard`: 9-point minimum
  height and radius 20. Its progress, neutral status colors, counter, location and
  Home synchronization remain unchanged. Groceries was not modified.
- The sole Meals change in this pass is the section heading **My Meal Plans**.
  Its **My Plans** tab, saved plan names, details, logging, calculations, CRUD,
  active selection and layouts remain unchanged.

### Focused verification

Formatting of all 19 changed Dart files passed with zero further changes.
Focused Flutter analysis of those files reported **No issues found**.
The final combined run passed **110 tests** across:

- Duo 3.2, 3.3, 3.4, 3.5 active plans/refinements, 3.6 tracking/layout and 3.7.
- Local workout plans, existing workout checklist and workout session controllers.
- Profile dashboard and Profile navigation.

New coverage verifies consumed versus planned/yesterday protein, 126.1 g and zero
geometry, active-plan duration versus preferred time, rest/recovery/missing-account
states, default grouped details, hidden photo controls, BMI access in both themes,
all three native poses' swipe/tap selection, nested reveal safety, folded detail
navigation and seven-day fit, landscape master-detail preservation, green active
labels, bar thickness and truthful Home progress after local completion.

Completion tests use a fresh controller over the same persisted storage to verify
restart behavior, legacy document compatibility, duplicate taps, save failure and
retry, and account/date/plan/weekday/prescription isolation. Existing recommended
completion tests also pass. The running simulator was not restarted to test this.

Older assertions were updated for the explicitly changed Home logo/calendar,
iOS grouped details and folded detail navigation. The older 3.3 tests also still
expected the superseded pre-3.6 My Workouts tab; these now use the approved My Plans
label. No production regression remains in the final focused run. No unrelated
full suite or platform rebuild was run.

Logs and the worktree audit are saved with screenshots in:
`/Users/isaac/Desktop/DigiGym-Duo-3.7-review`.

### Native validation and review state

Reused iPhone Duo / iOS 27.2 and the original `digigym-duo-ios` Flutter Debug
session. Dart changes used Hot Reload, with no competing session or Hot Restart.
Actual folded/unfolded Light and Dark views were inspected, plus unfolded portrait.
Folded horizontal drags were verified in both directions; automated widget gesture
coverage passes in all three poses. Later native coordinate drag attempts in
landscape were unavailable through Device Hub, while native tab taps and the
landscape layout remained functional.

The saved **Duo Review Plan** was temporarily activated for validation. Its actual
Tuesday workout is 6 minutes, compared with the Profile preference of 30 minutes.
One explicit device-local completion was saved for Nov 24 with **0 / 2** Plank sets
still unchecked. It remains visible after navigation and orientation/theme changes;
Home retained 0 / 2 progress, and no new official History/streak was awarded.
This local receipt is intentionally retained for review. No food was logged or
backend profile/schedule record edited for screenshots. Native Protein is correctly
0 g for today; the 126.1 g case is verified using in-memory test data.

Final UI: **Home, unfolded landscape, Light Mode**, recommended DigiGym Plan
restored, today's date selected, keyboard capture off. The saved custom plan and
its independent completion remain available from Workout My Plans. Future
Thursday preview was also checked natively: no set switches or completion action.

The original processes remain healthy: screen daemon 80055, Flutter 80059, Runner
81954, Serverpod 33246 and PostgreSQL 33289. Backend and Dart VM returned HTTP 200;
PostgreSQL reported accepting connections. No backend/database/authentication,
signing, dependency, Android synchronization or offline-demo changes were made.
All three protected worktrees retain their starting HEADs, file hashes and status.
The shared logo/login, Groceries, photo services and all unrelated source files
match the start-of-pass inventory. Changes are left uncommitted for visual review.

### Actual simulator screenshots

All are original simulator PNGs stored outside source control:

- `01-folded-home-light.png`
- `02-unfolded-home-light.png`
- `03-folded-profile-light.png`
- `04-unfolded-profile-light.png`
- `05-profile-bmi-light.png`
- `06-folded-workout-plans-light.png`
- `07-folded-custom-plan-detail-light.png`
- `08-unfolded-workout-plans-light.png`
- `09-custom-completed-zero-sets-light.png`
- `10-folded-workout-progress-light.png`
- `11-unfolded-meal-plans-light.png`
- `12-folded-home-dark.png`
- `13-unfolded-profile-dark.png`
- `14-profile-bmi-dark.png`
- `15-unfolded-portrait-completed-dark.png`

### Files changed during Duo 3.7

These are the complete changes relative to the fresh 3.7 starting inventory,
not the combined uncommitted Duo 3.1–3.7 diff:

- `lib/screens/custom_workouts_workspace.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/nutrition_workspace.dart`
- `lib/screens/profile_details_screen.dart`
- `lib/screens/profile_screen.dart`
- `lib/screens/workout_exercises_screen.dart`
- `lib/screens/workouts_screen.dart`
- `lib/services/workout_checklist_controller.dart`
- `lib/widgets/home_live_metric.dart`
- `lib/widgets/monthly_activity_calendar.dart`
- `lib/widgets/plan_weekday_selector.dart`
- `lib/widgets/profile_fitness_dashboard.dart`
- `lib/widgets/workout_completion_controls.dart`
- `lib/widgets/workout_set_progress.dart`
- `test/duo_33_refinements_test.dart`
- `test/duo_34_home_test.dart`
- `test/duo_37_completion_test.dart`
- `test/duo_37_refinements_test.dart`
- `test/profile_dashboard_test.dart`
- `docs/duo_3_integration.md`


## Duo 3.8 — Final Home and Workout polish (2026-11-24)

### Scope and retained work

Implemented only in `CSE4550-DigiGym-duo-3-integration`, on
`isaac/duo-3-integration`, with HEAD unchanged at
`dd545ab221bb3abf600a9f6e1db95d3c7aa66550`. The fresh starting inventory was
38 modified tracked files, 22 untracked files, and nothing staged. Previous
Duo 3.1–3.7 edits and lockfiles were preserved.

### Home

- Centered each entire icon/value/unit/label group using the existing StatCard
  centering behavior and removed the folded content-only downward translation.
  Glass-card bounds, spacing, fonts, Doto numerals, 32-point icon and glow stay
  unchanged. Protein still comes from the authenticated consumed Food Diary.
- Workout Time uses today's actual active assignment. A valid recovery routine
  shows its actual duration and **Recovery Time**; native review confirmed
  **11 min**. Custom routines containing only the existing recovery catalog are
  classified consistently, independent of the Profile time preference.
- A pure rest day searches the next seven calendar dates through the active
  repeating schedule, including a week boundary. It skips rest, recovery and
  missing/invalid durations. It uses the next normal routine's actual duration
  with **Next Workout**, or a short **— / Rest Day** fallback. It ignores the
  Workout screen's selected preview weekday and never changes the assignment.
- Only native unfolded landscape adds 10 logical points to the ring space.
  At the tested constraints the diameter and divider position increase by 10;
  every legend rectangle is identical before/after. Existing width caps still
  apply. Card height, calendar, bottom alignment, header and rail are retained.
  Folded and unfolded portrait receive zero additional ring space.

### Completion and persistence

Recommended and custom eligible current-day routines use the same green
**Mark Workout as Completed** action and compact completed row. No new execution
engine or backend pathway was introduced.

Recommended completion retains the existing authenticated, untimed session save,
validation, reconciliation, History and streak handling. Remaining sets are
marked only after a confirmed server receipt matches the owner, local date,
workout title, duration and exercise prescription. Rejection/unconfirmed saves
retain the original checkmarks and existing save-error controls. Lost replies
are reconciled without resubmitting. A confirmed server save followed by a local
storage failure shows a compact checkmarks-pending state and a local-only retry;
that retry never submits the workout again.

Custom completion writes all eligible set marks and its explicit local receipt
in a single daily document update, then publishes success. Zero, partial and
fully checked starting states reach 100%; repeated completion does not create a
second receipt. Storage failure retains the previous marks and no false success.
Existing owner/date/plan/exercise/set identity scoping is retained. Both receipt
and marks survive loading a fresh controller; Home and Workout use the same
checklist. Custom completion makes **no backend completion, History or streak
call**, and never rewrites an authoritative completion timestamp.

Duo 3.7 local receipts remain compatible and keep their original timestamp.
Loading an old receipt does not silently change its unchecked sets. A concise
completed row offers **Mark remaining sets** when necessary; choosing it fills
the checklist while preserving the receipt timestamp. The oversized custom
status card is removed.

Future/historical previews, pure rest, recovery, and inactive Discover previews
remain read-only. Non-iOS callers retain the existing recommended completion controls, custom
receipt-only completion and custom/read-only preview renderers. The iOS paths
explicitly opt into the unified confirmation and remaining-set behavior.

### Exercise cards and pure rest

The enabled iOS shared card renderer now serves tracking, recovery, Discover,
folded/unfolded details and custom-plan previews. Individual chevrons and
Expand All/Collapse All synchronize, without clearing marks or changing the
selection. Description text is shown only when available; existing estimated
work/rest metadata provides meaningful expansion when the description is empty.
Empty lists have no Expand All. Prescription chips and checklist circles retain
their styling, and previews have no set/completion controls.

Only unfolded-landscape pure rest displays a centered neutral moon, **Rest Day**,
and **Even your muscles need a day off.** directly in the right pane. No additional
glass card is added. The left card/gray bar and folded rest view are unchanged;
recovery continues to display its actual exercise list.

### Focused verification

- **138 tests passed** across the 14 relevant existing files and two new Duo 3.8
  files (28 new tests). Coverage includes normal/recovery/next-workout durations,
  recurring schedules, active-plan switching, fallback, consumed protein,
  centering in both themes/all three poses, ring/legend constraints, recommended
  zero/partial/all-set completion, rejection, lost-reply reconciliation, local
  failure/retry, duplicate prevention, persistence, account/date/prescription
  isolation, local-only custom completion, eligibility and expansion behavior.
- Recommended receipt persistence also reloads a fresh checklist controller.
  Two preservation checks cover the existing Android custom receipt-only flow,
  preview renderer and legacy recommended completion behavior.
- Updated old assertions for centered content, new recovery/rest labels and
  one-tap completion semantics. The existing Duo 3.5 fake server receipt used a
  Nov 18 date while its screen clock is Nov 23; that test now supplies the matching
  receipt date before expecting completed checkmarks. No production validation
  was relaxed to accommodate the fixture.
- Formatting check: **16 files, zero changes**. Focused analysis of those files:
  **no issues found**. `git diff --check` passes. No unrelated full/backend suite
  was run.

### Actual simulator review and retained data

Reused iPhone Duo / iOS 27.2 and the original `digigym-duo-ios` Flutter Debug
session. Hot Reload loaded the changes; no competing session, Hot Restart or full
build was needed. Folded and unfolded landscape were inspected in Dark and Light
Mode, with unfolded portrait also checked. Folded swipes worked both directions.
Landscape Home fits without extra scrolling. Individual and all-card expansion
worked in native custom tracking and read-only Discover.

Created the separate device-local **Duo 3.8 Review** fixture: Tuesday Plank,
2 × 45 seconds (6-minute actual estimate), Wednesday Bodyweight Squats. One tap
completed Tuesday from **0 / 2** to **2 / 2** with both circles checked and compact
**Completed · Local only** feedback. After navigation, the Workout bar and Home
ring both showed 2 / 2. This clearly named fixture is retained for review. Existing
**Duo Review Plan** and its independent 3.7 receipt were not reset or deleted.

Food Diary remained **1,810 / 2,009 Cal** and **126.1 g Protein** throughout native
review. Official streak remained 0 and weekly activity remained 1; no Nov 24
History/calendar completion was added by custom completion.

At the start of review the live recommended Tuesday assignment was 11-minute
Recovery & Mobility. During review Device Hub reported external UI changes;
the live recommended assignment subsequently showed pure rest, with **21 min /
Next Workout**. No agent action edited the recommended weekly assignment.
The final UI respects that current state: **Home, folded portrait, Dark Mode,
DigiGym Plan active, today selected, keyboard capture off**.

Native limitation: today was non-loggable recovery/rest, so screenshot request 5
(a live recommended completion button) was not fabricated by changing the real
schedule or recording a backend workout. Recommended success/rejection and
remaining-set behavior were verified with authenticated in-memory fixtures.
Persistence after a fresh controller load is automated coverage; the native app
was not restarted solely for screenshots.

### Screenshots and evidence

All original simulator PNGs and final check logs are outside source control in:
`/Users/isaac/Desktop/DigiGym-Duo-3.8-review`.

- `01-folded-home-normal-dark.png` — actual 6-minute custom assignment.
- `02-folded-home-recovery-dark.png` — actual 11-minute recommended recovery.
- `03-folded-home-next-workout-dark.png` — current rest-day lookup, 21 minutes.
- `04-unfolded-home-rings-dark.png` — enlarged rings, 2 / 2 local Home progress.
- `06-folded-custom-before-dark.png` — zero sets and unified primary action.
- `07-folded-custom-completed-dark.png` — 2 / 2 circles and compact local receipt.
- `08-unfolded-exercise-expanded-dark.png` — functioning instructions/metadata.
- `09-unfolded-rest-message-dark.png` — centered right-pane pure-rest state.
- `10-folded-home-light.png` — centered groups and current rest lookup.
- `11-unfolded-home-light.png` — fitting dashboard, unchanged legend and calendar.
- `12-unfolded-portrait-home-light.png` — portrait responsiveness.

### Complete files changed in this pass

Relative to the fresh 3.8 inventory (not the combined uncommitted 3.1–3.8 diff):

- `lib/models/workout_plan.dart`
- `lib/screens/custom_workouts_workspace.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/workout_exercises_screen.dart`
- `lib/screens/workouts_screen.dart`
- `lib/services/workout_checklist_controller.dart`
- `lib/widgets/daily_overview_card.dart`
- `lib/widgets/home_live_metric.dart`
- `lib/widgets/workout_completion_controls.dart`
- `lib/widgets/workout_exercise_list.dart`
- `test/duo_34_home_test.dart`
- `test/duo_35_refinements_test.dart`
- `test/duo_37_completion_test.dart`
- `test/duo_37_refinements_test.dart`
- `test/duo_38_completion_test.dart` (new)
- `test/duo_38_refinements_test.dart` (new)
- `docs/duo_3_integration.md`

### Preservation audit and running environment

Final Git state: **38 modified tracked files, 24 untracked files, nothing staged**.
HEAD and branch are unchanged. No reset, clean, stash, rebase, merge, stage,
commit or push was performed.

The three protected worktrees have identical starting/final HEADs, Git status and
SHA-256 hashes for all tracked and nonignored untracked files. All unrelated
files in this worktree, including Meals, Groceries, Profile, auth/login, logo,
calendar, rail, backend models/endpoints, Android-specific code and lockfiles,
match the starting inventory. Workout tab labels were not changed. No migrations,
backend/database edits, record resets or agent-issued backend completion writes
occurred. Shared legacy/non-iOS rendering branches are retained.

Original healthy process IDs remain: screen 80055, Flutter Debug 80059, Runner
81954, Serverpod 33246 and PostgreSQL 33289. Backend and Dart VM returned HTTP 200;
PostgreSQL reported accepting connections. DigiGym and the development services
are left running for review.

## Duo 3.9 — Workout consistency, plan management and final polish

Implemented on November 24, 2026, on `isaac/duo-3-integration`, keeping HEAD at
`dd545ab221bb3abf600a9f6e1db95d3c7aa66550`. The actual starting inventory was
38 modified tracked files, 24 untracked entries and nothing staged. A fresh
SHA-256 inventory of tracked and nonignored untracked files in all four
worktrees was taken before editing. All prior uncommitted work remains present.

### Home and Workout presentation

- Only native iPhone Duo unfolded landscape shifts the complete Workout Time /
  Next Workout and Protein content groups slightly left. Folded and portrait
  alignment, card dimensions, typography, data and icon glows are retained.
- The three unfolded-landscape Home rings use a modest 1.5 logical point stroke
  increase, inward from the same outside diameter. The existing ring spacing,
  card height, divider, legend, header, week, calendar and navigation are retained.
- Folded main Workout now reuses the existing neutral moon, **Rest Day**, and
  **Even your muscles need a day off.** below Weekly Schedule. It is excluded
  from recovery routines with exercises and other tabs. The wide rest view and
  folded gray progress bar retain their prior presentation.
- Native Workout and Meals tabs read **Recommended**. Their existing page
  controllers, swipe navigation and underline synchronization remain in use.
  Native label padding accommodates the longer word on the folded display;
  internal `discover` identifiers remain stable.
- The selected unfolded Recommended workout title uses the same semantic green
  as its outline; prescription chips, description and unselected titles retain
  their normal colors.

### Observed completion root cause and correction

The real running controller was inspected read-only through the existing Debug
VM, restricted to checklist marks and completion fields. The legacy **Duo Review
Plan** had a valid local completion receipt at
`2026-11-24T09:49:14.593881Z` (November 24, 01:49 PST), with **zero checked sets**.
The separate Duo 3.8 review prescription had a receipt at
`2026-11-25T02:11:08.548572Z` (November 24, 18:11 PST), with **two checked sets**.
Neither was a backend-confirmed receipt. These were separate exact prescription
identities, not an account/date collision.

Duo 3.7 deliberately persisted explicit custom completion independently of set
marks. Duo 3.8 preserved those receipts and exposed **Mark remaining sets**;
bare checklist unchecking also retained the receipt. Together, those behaviors
explain a valid earlier completion appearing alongside `0 / 2` in a later visit.
No unrelated completion record was deleted to hide this mismatch.

The native tracking UI now reconciles an eligible valid legacy receipt with all
sets in one durable write, retaining its original timestamp. Eligibility requires
the registered custom prescription, account, exact identity and current local
date. Invalid-date flags cannot imply a current completion. An explicit new
completion preserves any displaced invalid-date receipt in local reference
records. Unrelated and historical identities remain untouched.

Both eligible incomplete flows show the approved full-width **Mark Workout as
Completed** button. Its compact existing glass confirmation uses exactly:

- **Complete Workout?**
- **Mark all remaining sets complete and finish today's workout?**
- **Complete Workout** / **Cancel**

Cancel, dismissal and back leave marks, receipts, progress and persistence alone.
Repeat taps are guarded. Custom confirmation atomically saves all remaining
marks and local completion, then publishes the result to tracking, Workout and
Home. Storage failures preserve the previous state and permit retry.

The completed custom area is compact **Completed / Local only**, followed by an
explicit **Reopen Workout** action. Reopening, including intentionally unchecking
a completed set, requires confirmation. It archives that exact receipt and its
marks before returning the workout to in progress; a failed write keeps the
completed state intact. Existing legacy/non-iOS UI paths remain in place.

Recommended completion still uses the existing authenticated endpoint, session
controller, validation, duplicate protection, History and authoritative streak.
Marks are applied only after a matching server receipt. Rejection, lost-reply
reconciliation and local-checkmark retry retain their existing truthful behavior.
No custom completion invokes a backend completion or streak endpoint.

### My Plans and editing

Selection and activation are independent. Previewing either custom or recommended
plans does not switch the active plan. The unfolded selected custom card has a
green title and outline; other titles use normal ink, with a separate green
**Active Plan** label. Folded inactive titles remain neutral.

Every explicit switch, including restoring the recommended plan, uses:
**Switch Workout Plan?**, **Make "[actual name]" your active workout plan?**,
and **Switch Plan / Cancel**. Already-active plans do not prompt. Cancel does not
write; the existing local preference store performs confirmed activation.

The built-in card uses the exact lettering from the existing
`digigym-master.svg` wordmark group, exported without the dumbbell at 1x/2x/3x
in both themes. A normal semibold **Plan** suffix accompanies it. Only these
two asset families were added to the manifest; dependencies and lockfiles did
not change. Existing Home/Login branding files were not edited.

Folded custom details use the normal full-page background with no outer glass
container; individual exercise cards, seven weekdays and bottom actions remain.
Wide details retain the two columns and move **Use Plan** / **Active Plan** plus
the edit pencil into a compact header. Delete remains in the existing overflow;
the redundant bottom wide actions are absent. Headings consistently say
**Weekly Schedule**, without redundant day-name exercise headings.

The wide edit pencil opens the existing editor inside the right column. It shares
validation, persistence, stable plan/exercise IDs, Save and Cancel with the folded
dedicated editor. Name validation also handles a name field outside the native
lazy viewport. Failed saves retain both stored data and the draft. Plan selection,
tab taps/swipes and app navigation consult the same unsaved-changes guard. A draft
survives an orientation change into the compact workspace.

Only native dark rectangular planning weekdays receive the lighter inactive fill,
clearer borders and readable text. The shared widget covers Workout and Meals;
Light Mode and the Home weekly activity controls are unchanged. Meals code changes
are limited to the tab label/padding and this shared visual control. Food logging,
nutrition, meal plans and groceries logic were not changed.

### Verification and limits

- **169 focused tests passed across 18 files**, including 25 new Duo 3.9 cases.
  Coverage includes zero/partial/all-set completion, Cancel/dismissal, confirmed
  recommended success/rejection/retry, legacy repair, original timestamps,
  controlled reopening, failed writes, restart persistence, identity isolation,
  edit/delete effects, active-plan switching, selected/active styling, inline
  validation/Save/Cancel, unsaved navigation, rest/recovery, Home synchronization,
  all three native poses, both themes, and bidirectional tab/underline behavior.
- Dark weekday text contrast is checked at at least 4.5:1 and inactive borders at
  least 2.5:1 against their fill; Light Mode retains its original defaults.
- Formatting: **20 changed Dart files, zero outstanding changes**. Focused
  analysis: **no issues found**. Whitespace checks pass.
- An exploratory run also encountered four older failures: two legacy navigation
  cases in `duo_3_integration_test.dart` and two existing Profile cases in
  `duo_profile_test.dart`. All four reproduce at the same assertions with the
  saved pre-3.9 library sources in a separate temporary project. They remain
  outside this scope; unrelated Android/Profile behavior was not changed to make
  obsolete assertions pass. The relevant current Profile navigation suite passes.
- Live recommended completion was not submitted because the original recommended
  assignment is a genuine rest day. Success/rejection/lost-reply behavior used
  isolated test APIs, without changing dates or fabricating server records.
- Actual native tab taps and a forward swipe were observed. Reverse automated
  drags did not advance in Device Hub; bidirectional widget tests pass in all
  three native poses. A manual reverse-gesture review remains advisable.

### Actual simulator review and retained data

Reused iPhone Duo / iOS 27.2 and `digigym-duo-ios`. Only Hot Reload was used;
there was no Hot Restart, full application build or competing Debug session.
Folded, unfolded landscape and unfolded portrait were inspected, with Dark and
representative Light Mode views. The wordmark, full-page details, compact actions,
inline editor, validation, unsaved guard and shared weekdays were observed.

A new isolated **Duo 3.9 Review** local plan contains Tuesday Plank, two sets of
45 seconds. Preview did not activate it; switch Cancel preserved the recommended
plan, and explicit confirmation activated the fixture. Completion Cancel left
`0 / 2`; confirmation produced `2 / 2`, both checked circles and **Completed /
Local only**. Workout and Home agreed. Reopen Cancel retained completion;
confirmed set-uncheck returned it to `1 / 2` with the completion button, and a
second confirmed completion restored `2 / 2`. Inline validation and Save were
also exercised only on this fixture. The fixture remains available for review.

The original **DigiGym Plan** and **Dark Mode** were restored. Existing Duo Review
and Duo 3.8 plans were not edited or deleted. Existing meal-plan totals remained
1230 planned Cal / 83.1 g protein on Monday; consumed nutrition remained
1810 / 2009 Cal and 126.1 g protein. Official streak remained zero, weekly active
days one, calendar records November 20/21/22, and today still had no official
activity record. Groceries were not operated. Keyboard capture is off and the
app is left on folded Home with **Next Workout 21 min**.

Screenshots and verification logs are outside tracked source in:
`/Users/isaac/Desktop/DigiGym-Duo-3.9-review`.

| Capture | Result |
| --- | --- |
| `01-home-unfolded-dark.png` | inward ring adjustment and left-weighted complete metric groups |
| `02-folded-workout-rest-dark.png` | existing rest message below Weekly Schedule |
| `03-workout-recommended-folded-dark.png` | readable Recommended tab |
| `04-recommended-selection-unfolded-dark.png` | selected title and outline share green |
| `05-folded-my-plans-dark.png` | official wordmark and neutral inactive plan titles |
| `06-folded-plan-details-dark.png` | full-page plan details without outer glass |
| `07-unfolded-plan-actions-selection-dark.png` | selected versus active and compact actions |
| `08-inline-workout-editor-dark.png` | inline editor retaining the left column and rail |
| `09-shared-weekday-controls-dark.png` | shared dark weekdays in the existing meal plan |
| `10-switch-plan-confirmation-dark.png` | exact plan-switch confirmation |
| `11-complete-workout-confirmation-dark.png` | exact completion confirmation |
| `12a-completion-before-dark.png` | fixture initially `0 / 2` |
| `12b-completion-after-dark.png` | fixture confirmed `2 / 2`, compact completed state |
| `12c-completed-home-dark.png` | Home agrees on `2 / 2` without official streak credit |
| `13a-home-unfolded-light.png` | representative Light Mode Home |
| `13b-my-plans-portrait-light.png` | unfolded portrait list and original recommended active plan |
| `13c-plan-details-portrait-light.png` | portrait details, weekdays and bottom actions |
| `13d-meals-recommended-folded-light.png` | Meals label and original recommendation cards |
| `13e-workout-recommended-folded-light.png` | folded Light Mode Workout |

### Duo 3.9 file scope and preservation

Changed existing source files in this pass (all other prior modifications are
preserved):

- `lib/screens/custom_workouts_workspace.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/nutrition_workspace.dart`
- `lib/screens/workouts_screen.dart`
- `lib/services/workout_checklist_controller.dart`
- `lib/widgets/daily_overview_card.dart`
- `lib/widgets/home_live_metric.dart`
- `lib/widgets/plan_weekday_selector.dart`
- `lib/widgets/workout_completion_controls.dart`
- `lib/widgets/workout_exercise_list.dart`
- `pubspec.yaml`
- `test/duo_33_refinements_test.dart`
- `test/duo_35_refinements_test.dart`
- `test/duo_37_refinements_test.dart`
- `test/duo_38_completion_test.dart`
- `test/duo_38_refinements_test.dart`
- `docs/duo_3_integration.md`

New in this pass:

- `lib/widgets/digigym_plan_wordmark.dart`
- `lib/widgets/workout_confirmation_dialog.dart`
- `test/duo_39_completion_test.dart`
- `test/duo_39_refinements_test.dart`
- `assets/branding/digigym_wordmark_dark.png`
- `assets/branding/digigym_wordmark_light.png`
- `assets/branding/2.0x/digigym_wordmark_dark.png`
- `assets/branding/2.0x/digigym_wordmark_light.png`
- `assets/branding/3.0x/digigym_wordmark_dark.png`
- `assets/branding/3.0x/digigym_wordmark_light.png`

Final status is **39 modified tracked files, 34 untracked entries, zero staged**.
The complete status and untracked listing accompany the preservation audit in the
review folder. The one additional modified tracked file is the asset manifest;
the ten new entries are the two widgets, two test files and six wordmark exports.
The other dirty files include the original uncommitted Duo 3.1–3.8 work.

The protected team-integration, duo-responsive and offline-demo worktrees retain
their starting HEADs, statuses and all inventoried file hashes. Existing lockfiles,
Android/platform implementations, Home/Login artwork, Profile, Groceries,
backend source and schemas retain their starting hashes. No backend/database
mutation, migration, reset, staging, commit or push was performed.

The original screen, Flutter Debug, Runner, Serverpod and PostgreSQL processes
remain alive. The backend and existing Dart VM return HTTP 200; PostgreSQL accepts
connections. All services and the simulator remain running for visual review.

## Duo 3.10 — Final UI corrections

Implemented November 24, 2026, only in
`/Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration`, on
`isaac/duo-3-integration`. HEAD remains
`dd545ab221bb3abf600a9f6e1db95d3c7aa66550`. The fresh starting inventory was
39 modified tracked files, 34 untracked entries and nothing staged. All prior
3.1–3.9 work was inventoried before editing and retained.

### Eight corrections and their causes

1. **Landscape Home alignment:** `HomeLiveMetric` still opted into
   `StatCard.centerContent`, which made the inner Row use its minimum intrinsic
   width, a loose Flexible and shrink-wrapped numerals. Moving its outer Align
   could not establish a real left interior boundary. Native Duo unfolded
   landscape now opts into the existing full-width Row, tight Flexible and
   start-aligned value/label column. The containing metric glass uses 22 logical
   points of horizontal padding. The arbitrary fractional alignment is removed.
   Icon, value, unit and label share that left anchor, with the whole row
   vertically centered. Actual Dark and Light simulator captures confirm it.
   Card geometry, number sizes, weights, Doto, icon sizes, glows, live values and
   units are retained. Folded and unfolded portrait keep their prior centered
   intrinsic rows and 12-point padding. Folded Home was inspected again, and
   portrait Home was rotated and captured. The ring widget, calendar, header,
   logo, weekly widget and navigation files retain their starting hashes.
2. **Remove exercise icons:** native Duo editors explicitly use the existing
   `DigiGymActionColors` token: Dark `#3CBF5F`, Light `#237C47`. This covers the
   dedicated folded editor and the wide inline editor, with the same condition
   applying in portrait. Remove behavior is unchanged. The native Dark capture
   was also checked at pixel level and contains the exact approved green.
3. **Plan overflow icons:** the native custom-plan PopupMenuButton has an
   explicit neutral icon, white in Dark and black in Light. It no longer
   inherits selection/active/title color. Both selected and unselected native
   cards were observed in both themes; isolated tests also cover an active plan.
   Overflow actions and target dimensions are retained.
4. **Folded plan title actions:** only folded custom detail pages put a
   20-point trash icon to the left of a 20-point pencil, in 48-point targets
   beside an Expanded wrapping title. Both use semantic green and tooltips.
   The bottom Edit/Delete actions are omitted only here; the existing folded
   activation button is unchanged. Pencil opens the same dedicated editor.
   Trash calls the existing confirmation/store flow and only pops after an
   actual successful deletion. Native confirmation was opened and canceled;
   deletion and active-plan fallback were tested only in isolated storage.
   Wide and unfolded portrait detail actions remain on their existing paths.
5. **Folded pure rest:** the main glass card retains its workout/date header
   and History row, centers the moon/one Rest Day heading/playful message inside,
   and places the full neutral-gray bar at its bottom with no redundant visual
   label. The card uses a responsive minimum content height of half the local
   viewport, clamped to 300–380 points, plus existing 20-point card padding.
   The reference test measures 379 points, about twice the old compact card;
   content may grow naturally for larger text. The separate message beneath
   Weekly Schedule is removed only for folded pure rest. The week, Edit
   Schedule, rail and non-loggable neutral state are preserved. Recovery and
   normal workout presentations, and the wide centered rest view, are unchanged.
6. **Profile simplification and clipping:** the native landscape right column
   omits only the redundant Profile Details heading and its following gap. Its
   Body Stats/Fitness Profile groups, eight rows, BMI popup and left identity /
   Settings column remain. Folded details omit only the large avatar and reuse
   the existing name/email identity block. The bottom band came from the
   destination's outer SafeArea ending the scroll viewport above the display
   edge; padding inside that already-clipped viewport could not remove it.
   Folded details now let the scroll viewport reach the edge and put 24 points
   plus the maximum reported bottom safe/gesture inset inside the scroll
   content. No fixed footer or overlay was added. Both native themes were
   scrolled to the last Diet Preference row with visible clearance, and BMI
   was opened and dismissed. Default SafeArea/avatar options keep Android and
   other destinations on their existing paths. No photo editing was added.
7. **Wide Use Plan:** the visible pill minimum height changes from 40 to 34
   points (15%); padding is 16 horizontal / 6 vertical. The padded interactive
   target remains at least 48 points high. Text, upper-right position, green,
   rounding, pencil, active indication and switch confirmation remain. The
   native switch dialog was opened and canceled. Folded style is unchanged.
8. **Wide inline editor:** the outer panel previously reserved
   `24 + padding.bottom`, while the form already reserved bottom clearance
   inside its scrollable content. The right pane now expands within the
   incoming bounded column constraints, with 20 points above / 12 below the
   glass. No fixed panel height or artificial form spacing was introduced.
   The existing Expanded/ListView form retains natural internal scrolling;
   the left list retains its independent viewport. Native drags in both
   themes reached Add Exercise, Save Plan and Cancel without moving the left
   list. An eight-exercise isolated fixture checks the lower boundary,
   independent scrolling, Save and stable exercise IDs. Validation, storage,
   active selection and unsaved navigation logic were not rewritten.

### Changed files in this pass

Nine existing source files (including previously untracked implementation):

- `lib/widgets/home_live_metric.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/custom_workouts_workspace.dart`
- `lib/screens/workouts_screen.dart`
- `lib/widgets/workout_set_progress.dart`
- `lib/screens/profile_details_screen.dart`
- `lib/screens/profile_screen.dart`
- `lib/widgets/profile_components.dart`
- `lib/widgets/profile_fitness_dashboard.dart`

Added `test/duo_310_refinements_test.dart` with ten targeted cases (five per
theme). Updated only the superseded Home alignment / Profile heading-avatar /
folded rest placement expectations in `test/duo_37_refinements_test.dart`,
`test/duo_38_refinements_test.dart` and `test/duo_39_refinements_test.dart`.
This report is appended to the existing `docs/duo_3_integration.md`.
No dependency, shared palette, manifest, asset or lockfile was changed.

### Focused validation and limits

- **186 tests passed across 20 files.** This includes all 169 previously focused
  cases, ten new 3.10 cases and seven existing Profile dashboard cases. Coverage
  includes all three native Home poses, live formatting, both themes, active /
  selected menus, folded edit/delete confirmation/fallback, rest/recovery and
  normal tracking, non-loggable rest, Use Plan touch target/confirmation, long
  inline forms and persistence, eight Profile rows, BMI, bottom clearance,
  Android regressions, existing unsaved guards, completion identity and nutrition.
- Dart formatting checked all 13 touched Dart files. Focused analysis of the
  same 13 files reports **No issues found**. Git whitespace checks pass; newly
  untracked source/tests were included in the additional whitespace scan.
- The same four older cases still fail when explicitly rerun: wide recipe
  logging and checklist/active-timer navigation in `duo_3_integration_test.dart`,
  and the default inline editor / 3x Profile editor assumptions in
  `duo_profile_test.dart`. The first Profile case now encounters the intentionally
  removed heading earlier; its obsolete default-editor assumption predates
  this pass. The prior pre-3.9 source comparison remains available in the 3.9
  review folder. These two old test files were not changed in 3.10, and this
  report does not claim that the entire repository test suite passes.
- While folding from wide Profile, the reused Debug log recorded a transient
  unbounded-viewport assertion in the existing left navigation ListView /
  DuoColumns fallback. Stable folded details, reopened wide Profile and the
  subsequent portrait/fold/open review rendered correctly. No further log
  exceptions appeared through the final review. The unchanged shared column
  fallback was not expanded into a separate redesign; rapid Profile folding
  remains a diagnostic review item, separate from the verified details-page
  bottom clearance.
- All live plan switches, deletion and draft editing were canceled. Actual Save,
  confirmed deletion/fallback and multi-exercise persistence were exercised in
  isolated tests, preserving real plans. No completion, schedule edit, food log,
  grocery change or backend write was submitted. The live assignment refreshed
  from Recovery to Rest during navigation; the existing controller supplied
  Recovery Time 11 min and then Next Workout 21 min without changing that logic.

### Actual iPhone Duo review

Reused the existing iOS 27.2 iPhone Duo and `digigym-duo-ios` Flutter Debug
session. Hot Reload only; no Hot Restart, competing Flutter process or rebuild.
Native Home alignment and editor scrolling were visually verified, not inferred
from widget tests. Screens and logs are outside application source in:
`/Users/isaac/Desktop/DigiGym-Duo-3.10-review`.

| Requirement | Actual capture |
| --- | --- |
| 1. Left anchored landscape Home | `01-final-home-left-inset-dark.png`, `01-home-left-inset-light.png` |
| 2. Taller integrated folded rest | `02-folded-integrated-rest-dark.png` |
| 3. Folded title trash / pencil | `03-folded-title-actions-dark.png` |
| 4. Approved remove icons | `04-folded-editor-remove-dark.png`, `08-full-height-editor-light.png` |
| 5. White Dark overflow menus | `05-white-plan-menus-dark.png` |
| 6. Black Light overflow menus | `06-07-black-menus-compact-use-light.png` |
| 7. Smaller landscape Use Plan | `06-07-black-menus-compact-use-light.png`, `05-white-plan-menus-dark.png` |
| 8. Full-height inline editor | `08-full-height-editor-dark.png`, `08-full-height-editor-light.png` |
| 9. Actual internal scroll to controls | `09-editor-bottom-controls-dark.png`, `09-editor-bottom-controls-light.png` |
| 10. Wide Profile without redundant heading | `10-profile-unfolded-dark.png`, `10-profile-unfolded-light.png` |
| 11. Compact folded identity | `11-profile-compact-light.png`, also visible in `12-profile-bottom-dark.png` |
| 12. Last Profile row / bottom clearance | `12-profile-bottom-dark.png`, `12-profile-bottom-light.png` |
| Representative unfolded portrait | `13-portrait-home-light.png` |
| Folded Home preservation | `14-folded-home-preserved-dark.png`, `baseline-folded-home-dark.png` |

The first attempted `11-profile-compact-dark.png` captured an inactive black
display during a concurrent native state change. It is retained but excluded
from the evidence table; the valid Dark bottom capture and native on-screen
inspection verify the compact identity. No artifact was deleted.

The app is left on **unfolded landscape Home / Dark Mode**, keyboard capture
off. DigiGym Plan remains active. Duo Review Plan, Duo 3.8 Review and Duo 3.9
Review remain present and were not saved, activated or deleted during this
review. Final observed values: 1810 / 2009 Cal, protein 126.1 g, official streak
zero, one active day this week, official calendar records November 20/21/22,
and no official activity for today. Meals and Groceries were not operated.

### Checkpoint audit — no checkpoint created

Current Git status: **40 modified tracked files, 35 untracked entries, zero
staged**. The additional tracked modification is `profile_components.dart`;
the one additional untracked file is the 3.10 test. Every starting file remains
present. The full status, hashes and untracked classification are in
`preservation-audit.json` and `checkpoint-audit.txt` in the review directory.

- **17 untracked implementation files/assets:** eleven Dart implementation
  files under `lib/`, plus the six required 1x/2x/3x Dark/Light wordmark assets
  from 3.9. Include after reviewing the cumulative 3.1–3.10 change.
- **16 untracked tests:** the existing parity, local plan and 3.2–3.9 tests,
  plus the new 3.10 tests. No untracked project documentation is currently
  present; this report is in the tracked documentation file.
- **Zero nonignored untracked generated screenshots/logs/temp/build artifacts**
  inside the repo. All review evidence remains in the external review directory;
  existing ignored caches are retained. No .gitignore change or deletion.
- **Two untracked Swift dependency lockfiles require separate inclusion review:**
  `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`
  and `ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved`. Both retain
  their starting hashes and contain the same eight version-2 pins: app-check
  11.3.2, appauth-ios 2.1.0, googlesignin-ios 9.2.0, googleutilities 8.1.5,
  gtm-session-fetcher 3.5.0, gtmappauth 5.0.0, interop-ios-for-google-sdks 101.0.0
  and promises 2.4.1. This read-only inventory does not justify adding them;
  preserve both and keep them excluded pending explicit review.

After visual approval, review the complete cumulative diff and stage explicit
implementation/assets/tests/documentation paths. Avoid a blanket add that would
include the two Swift lockfiles. No staging, commit or push was performed.

### Preservation and live health

SHA-256 comparison with the fresh starting inventory confirms zero changed,
added or removed inventoried files in team-integration, duo-responsive and
offline-demo. Their HEADs and complete Git statuses also match. In the editable
worktree, only the nine listed source files, three existing test files and this
documentation file changed; only the new test was added. All other starting
hashes match, including Android/platform files, shared columns, Home rings,
calendar, logo/navigation, Meals/Groceries, completion/history/streak storage,
backend/API/schema/generated protocol files and existing dependency locks.
No migration, database mutation, authentication change or protected worktree
edit was made by this pass.

The original processes remain alive: screen 80055, Flutter Debug 80059, Runner
81954, Serverpod 33246 and PostgreSQL 33289. Backend returns HTTP 200, the existing
Dart VM responds, PostgreSQL accepts connections, and the same iPhone Duo remains
booted. The application and services are left running for visual approval.

## Duo 3.11 — Final UI corrections and responsive navigation

Implemented November 24–25, 2026, only in
`/Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration`, branch
`isaac/duo-3-integration`. HEAD remains
`dd545ab221bb3abf600a9f6e1db95d3c7aa66550`. The fresh starting inventory was
**40 modified tracked files, 35 untracked entries, zero staged**. The complete
prior report above is preserved without alteration.

The requested UI changes and native simulator review are complete. **The final
service-health requirement is not satisfied:** PostgreSQL stopped at midnight
after files disappeared from its existing temporary data directory. The app and
Debug session remain running, but the backend returns HTTP 503. See item 20;
this pass did not reset, initialize, restore or migrate the database.

### Final report — 20 requested points

1. **Editor root cause.** Viewing used a right-column outer ListView containing
   a naturally sized glass card. Editing instead used viewport-filling wrappers
   and an inner Expanded/ListView below a separate heading. The heading therefore
   stayed outside the form's scroll area, and the card was forced to fit the
   viewport. Extending that panel in 3.10 could not correct the hierarchy.
2. **Structural fix.** The unfolded-landscape editor now uses the same `scroll`
   helper as the viewer. One bounded outer right-column ListView contains the
   entire naturally sized glass card. Its embedded form is a non-scrollable
   Column containing the heading, name, weekdays, rest toggle, exercises and
   actions. No fixed content height, internal Expanded, sticky heading or
   nested form ScrollView remains. The dedicated folded editor keeps its
   existing ListView and padding. The left plan list remains independent.
3. **Heading scrolls away.** Verified on the actual iPhone Duo with the existing
   three-exercise Monday in Duo Review Plan. The partial-scroll screenshot shows
   the title and name offscreen; further scrolling moves the weekdays offscreen.
   Widget coverage additionally uses an eight-exercise isolated fixture and
   asserts that there is no inner editor Scrollable.
4. **Bottom actions.** Native scrolling reached Add Exercise, Save Plan and
   Cancel together, with the left list unchanged. Cancel returned to the normal
   viewer without saving. Actual Save, stored exercise IDs and plan persistence
   were verified in isolated storage tests; no live plan was saved or activated.
   Existing validation and unsaved-workout navigation guards remain in place.
5. **Folded rest height.** The responsive minimum content height changes from
   half the viewport, clamped to 300–380 points, to 36% clamped to 220–280 points.
   Excess message padding is reduced from 24 to 16 points. At the reference
   viewport the complete card is about 284 rather than 379 points, approximately
   **25% shorter**. It remains a minimum, allowing content to grow. The 44-point
   moon, typography, centered message, glass, History, neutral full gray bar and
   week beneath it remain. Dark and Light native captures confirm the spacing.
   Normal workouts, recovery workouts and unfolded rest geometry are unchanged.
6. **Wide rest wording.** Only the native Duo unfolded-landscape genuine-rest
   main heading is now **No Workout Scheduled**. The status under the same gray
   bar remains **Rest Day**. Both native themes were inspected and captured.
   Folded, portrait and Recovery & Mobility wording remain on their prior paths.
7. **Folded Settings headings.** ACCOUNT and APP & SECURITY now reuse exactly
   the existing wide section builder, including its muted type, letter spacing,
   padding and dividers. Rows retain their order, icons and destinations. The
   additional condition applies only to the native Duo outer-display menu;
   unfolded Settings styling is unchanged.
8. **Profile navigation root cause.** Compact selections pushed independent
   full-screen routes. The wide Profile workspace held its selected destination
   separately underneath those routes, so native posture changes could not
   convert the visible route into the workspace detail. The old wide branch
   could also receive stale native posture before matching layout constraints,
   producing the transient unbounded Profile viewport recorded in 3.10.
9. **Selection, route and form state.** One Duo-only coordinator in Profile now
   owns the selected destination and detail-open state. Posture changes switch
   presentation of the same keyed content instead of pushing detail routes.
   Wide layout requires both the native landscape pose and actual supported
   column constraints. A single local history entry supplies compact Back
   behavior, is removed silently in wide layout, and never resets selection.
   Keyed destination state is reparented; an Edit Profile draft stays mounted
   offstage while browsing other destinations. Wide scroll controllers retain
   offsets. Home receives only a compact-detail visibility callback so the
   existing floating navigation hides on dedicated details and returns with
   the menu or wide rail. Legacy non-Duo routing is retained. Password submission
   guards and existing profile validation/save callbacks are retained.
10. **Destinations tested.** Actual native folding and unfolding successfully
    retained all seven destinations: Profile Details, Edit Profile, Preferences,
    Notifications, App Appearance, Change Password and Help & Support. Details
    and Preferences were also reviewed on return to folded presentation, and
    Back returned to Settings after posture changes. Dark/Light theme selection
    survived. A temporary unsaved `Test Userx` draft survived unfolding while the
    stored left identity remained `Test User`; the draft was restored to its
    original text without Save. Isolated tests assert the same element/state
    identity, one selected detail, compact/wide Back behavior, retained draft,
    wide offset and a fake password field across posture changes in both themes.
11. **Native limits.** Native posture automation worked for every requested
    destination; no required transition was replaced solely by size-only tests.
    Exact scroll-offset retention and password-field contents were asserted in
    isolated widget tests, not with real account password input. Different
    compact/wide viewport sizes are not promised identical pixel offsets.
    Notifications and other existing placeholder content were only navigated;
    no new functionality was added. No live profile save, password submission,
    preference switch, completion, meal or grocery change was performed.
12. **Files changed in this pass.** Six source files changed:
    `lib/screens/custom_workouts_workspace.dart`,
    `lib/screens/workouts_screen.dart`, `lib/screens/profile_screen.dart`,
    `lib/screens/home_screen.dart`, `lib/screens/edit_profile_screen.dart`, and
    `lib/screens/getting_started_screen.dart`. The latter two add small optional
    presentation seams with previous defaults retained. Added
    `test/duo_311_refinements_test.dart` (eight cases, four per theme). Updated
    only superseded height/navigation/outer-scroll test expectations and helpers
    in `test/duo_310_refinements_test.dart`,
    `test/duo_39_refinements_test.dart` and
    `test/duo_37_refinements_test.dart`. This documentation section is appended.
    Total: **ten existing files changed and one new test** relative to the
    fresh inventory. `test/duo_38_refinements_test.dart` was not changed.
13. **Test results and known failures.** **194 tests passed across 21 focused
    files**, including the previous 186 cases and eight new 3.11 cases. The
    targeted 3.9/3.10/3.11 subset also passed all 32 cases. Coverage includes both
    themes, long editor content/Save/Cancel/stable IDs/independent left scrolling,
    folded editor, rest/recovery/completion semantics, Profile navigation and
    drafts, Android regressions and nutrition. The same four previously reported
    old cases still fail when explicitly rerun: two obsolete default-editor/3x
    assumptions in `duo_profile_test.dart`, and the old recipe Back-button and
    checklist/active-timer tab assumptions in `duo_3_integration_test.dart`.
    Both old test files retain their starting hashes; the pre-3.9 comparison
    remains in the 3.9 review evidence. No full-suite pass is claimed. Test logs
    are copied into the 3.11 review directory.
14. **Formatting and analysis.** All ten touched Dart files were checked:
    `dart format` reports **10 files, zero changes**, and focused Flutter analysis
    reports **No issues found**. Git diff whitespace and an additional scan of
    all touched files, including untracked source/tests, pass. No dependency,
    manifest, lockfile, shared column or asset change was needed.
15. **Actual screenshots.** Fifteen actual simulator PNGs, their dimensions,
    sizes and SHA-256 hashes are inventoried in `screenshots.json` in
    `/Users/isaac/Desktop/DigiGym-Duo-3.11-review`:

    | Evidence | Filename |
    | --- | --- |
    | Folded rest, Dark | `01-folded-rest-dark.png` |
    | Folded rest, Light | `02-folded-rest-light.png` |
    | Wide rest wording, Dark | `03-wide-rest-wording-dark.png` |
    | Wide rest wording, Light | `03-wide-rest-wording-light.png` |
    | Editor top | `04-editor-top-light.png` |
    | Title offscreen | `05-editor-partial-heading-offscreen-light.png` |
    | Add / Save / Cancel | `06-editor-bottom-light.png` |
    | Folded Settings headings | `07-folded-settings-headings-light.png` |
    | Details after unfolding | `08-details-after-unfold-light.png` |
    | Preferences after unfolding | `09-preferences-after-unfold-light.png` |
    | Preferences folded again | `10-preferences-folded-return-light.png` |
    | Normal viewer comparison | `11-normal-viewer-comparison-light.png` |
    | Unsaved edit retained | `12-unsaved-edit-survived-unfold-light.png` |
    | Dark appearance retained | `13-appearance-after-unfold-dark.png` |
    | Support after round trip | `14-support-after-posture-roundtrip-dark.png` |

    These are native captures from the reused iOS 27.2 iPhone Duo, not widget
    renders. Only Hot Reload was used; no rebuild, Hot Restart or competing
    Flutter launch. No new native rendering exception appeared during review,
    including repeated Profile fold/unfold transitions. The app is left on
    **unfolded landscape Workout / genuine rest / Light Mode**, with keyboard
    capture off. The observed original theme was Light. The selected date
    refreshed naturally from November 24 to November 25 at midnight; no clock,
    schedule or assignment data was altered.
16. **Git status and checkpoint audit.** Final status is **42 modified tracked
    files, 36 untracked entries, zero staged**. All starting files remain.
    The two newly dirty tracked files are Edit Profile and Getting Started;
    the one new untracked entry is the 3.11 test. Untracked inventory comprises
    17 implementation/assets entries (11 Dart files plus six existing wordmark
    exports), 17 tests, and two existing Swift `Package.resolved` files. There
    are no nonignored untracked screenshots/logs/temp/build files in the repo.
    Existing ignored caches were retained. Both Swift locks, `pubspec.lock` and
    all other starting dependency files retain their hashes. Preserve the two
    Swift locks and keep them excluded pending separate review. After visual
    approval, review the cumulative 3.1–3.11 diff and stage explicit source,
    assets, tests and documentation paths; avoid a blanket add. This is a
    recommendation only: no checkpoint was created. Full status and comparisons
    are in `git-status.txt`, `checkpoint-audit.txt` and `preservation-audit.json`.
17. **Protected worktrees.** Team-integration, duo-responsive and offline-demo
    have identical starting/final HEADs, branches, complete Git statuses and
    inventoried hashes, with no added or removed inventoried files. In the
    editable tree, every file outside the eleven listed paths retains its
    starting hash, including backend/generated APIs, Android, Meals/Groceries,
    completion/history/streak storage, shared Duo columns, Home rings/calendar,
    branding and dependency locks. Existing cumulative work was preserved.
18. **Backend and database edits.** No backend source, API, schema, migration,
    Android or offline file was edited. No SQL, service restart, database
    initialization, restore, migration or data mutation was performed. No live
    plan/profile/password/completion/nutrition write was submitted. The separate
    midnight database incident prevents confirming that server-side account
    records remain intact. Read-only diagnosis and a byte-identical preservation
    copy of the remaining stopped-cluster files are documented below.
19. **No Git publication.** No reset, clean, stash, rebase, merge, stage, commit,
    push or source deletion occurred. HEAD and branch are unchanged. All prior
    tracked/untracked work remains in place for approval.
20. **Debug and service health — exception requiring recovery.** The same
    screen 80055, Flutter Debug 80059, Runner 81954 and Serverpod 33246 remain
    alive, and the existing Debug VM returns HTTP 200. The same iPhone Duo
    simulator remains booted. **PostgreSQL 33289 is no longer running; backend
    HTTP is 503 and the PostgreSQL readiness check gets no response.** Its log
    first records missing `global/1262` and `global/6100` at 00:00:12 PST on
    November 25, followed by an invalid/missing `postmaster.pid` and immediate
    shutdown. PG_VERSION and database configuration files are also missing.
    The evidence establishes disappearing files in the pre-existing temporary
    cluster; the cause of that disappearance has not been established.

    The remaining approximately 35 MB / 88 files were copied without modifying
    the source into the private directory
    `/Users/isaac/Desktop/DigiGym-local-database-preservation-2026-11-25`.
    All 88 copied hashes match. This is an **incomplete, non-restartable
    preservation copy**, not a complete database backup. No credentials file
    was copied. Two older backup candidates were found (October 17, 840 bytes;
    October 12, 695 bytes), but neither was restored or treated as a verified
    current backup. A normal restart cannot replace missing catalogs/configs;
    recovery needs a verified current backup or a separately approved recovery
    plan that protects newer records. The app/Debug session was left running,
    and no healthy service was interrupted. `database-health-incident.txt`, the
    preserved PostgreSQL log and `live-health-final.json` record this limitation.

## Fresh persistent development database — November 25, 2026

The user explicitly approved a completely new disposable development database
and abandonment of the damaged database for active use. This is **fresh
initialization, not recovery of old accounts/history**. The original damaged
cluster and the verified recovery folder remain preserved and were not reset,
restored over, deleted or modified. No Docker volume was removed or pruned.

### Durable runtime and startup

The active runtime is outside Git and temporary storage:
`/Users/isaac/Desktop/DigiGym-Local-Services/dev-20261125-014348`.
It uses native macOS/arm64 **PostgreSQL 16.13**, with no new Docker container or
volume. Existing Docker services are untouched. `pgdata/` contains the permanent
database; `run/.s.PGSQL.55433` is its private Unix socket. Database name is
`digigym_development`, role `postgres`; there is no PostgreSQL TCP listener.
`fsync`, `synchronous_commit`, `full_page_writes` and data checksums are enabled.
Database, config, socket, logs and backups all remain under this durable root.

**Serverpod remains 4.0.2** at `http://127.0.0.1:8180/`, with Insights/web on
8181/8182. The existing unhealthy backend was replaced only after verification of
its process identity. No competing backend/Flutter session was launched. The new
runtime loads the existing active-worktree server implementation through a private
copy of the existing resolved package configuration; no dependency resolution,
upgrade, generated code or protected-worktree change was required. Its private
database config uses the **full socket filename** as `host`, `isUnixSocket: true`
and no embedded `dataPath`, keeping PostgreSQL independent of backend restarts.

Use `python3 <runtime>/manage.py db-start`, then `python3 <runtime>/manage.py start`.
The helper also supports `status`, `restart-backend`, `db-restart` and `backup`.
Normal starts omit `--apply-migrations`; the completed-initialization marker blocks
repeating the one-time `--initialize` step. A port guard permits normal TIME_WAIT
connections while preventing another listener. No host auto-start job was added;
after a host restart, use the same two startup commands. Do not run the old
temporary `manage.py`, initialize in `/tmp`, or start a second backend on these
ports. Full private operating/restore instructions are in the runtime README.

### Schema and test account

All nine application migration registrations were reviewed. For an empty database,
Serverpod's existing migration manager initializes from the latest registered
definition, rather than replaying old incremental changes against an empty schema.
It installed **44 public tables** and these module versions:

- `digigym_backend`: `20261120215031054-workout-2-foundation`
- `serverpod`: `20260824182259319`
- `serverpod_auth_core`: `20260824182354731`
- `serverpod_auth_idp`: `20260910193913364-string-rate-limit-keys`

Test User / `workout-manual@example.test` was recreated using the existing
`startRegistration` → development verification code → `verifyRegistrationCode` →
`finishRegistration` flow, followed by normal password login. No auth bypass or
direct account/profile SQL insertion was used. The existing auth hook created
the blank fitness profile; the authenticated `updateMyProfile` endpoint saved the
requested values. The required age **28** was read from the previous live profile,
not invented. Stored measurements remain **175 cm / 75 kg**; existing conversions
display **5 ft 8.9 in / 165.3 lb**, and existing BMI logic displays **24.5**.
Other values are Average, Build Muscle, Intermediate, 30 minutes and No Preference.

The user explicitly authorized generating a new secure development password.
It is stored in an owner-only local credentials file under the runtime's private
directory, outside the repository. Neither that password nor service secrets are
in source, documentation or the proposed checkpoint. The private runtime root is
0700, secret files are 0600, and its `.gitignore` excludes all runtime contents.

### Device-local preservation and actual app verification

Before authentication changes, the app's Documents/preferences/application-support
directories and a consistent SQLite online snapshot of its **11 app-scoped
Keychain items** were preserved. Other apps' items were removed from the backup
copy only; the original simulator database was not edited. The three old custom
workout plans also have a separate readable object-graph snapshot. This encrypted
Keychain evidence is not described as a supported cross-device restore package.

The fresh account has a new auth UUID. Native My Plans correctly shows no custom
workouts for that new scope; the old plans were **not** reassigned. Known old
custom-workout, active-meal-plan-selection, profile-setting and November 23/24
exercise-checklist records were matched by their storage-key indices and verified
byte-identical after login and app restart. The shared dashboard preferences were
updated during normal new-account initialization; their pre-login image remains
backed up. No app uninstall, storage clear, simulator reset or local-plan deletion
occurred. Theme and existing unit display were retained.

The existing iPhone Duo / iOS 27.2 and `digigym-duo-ios` session were reused. Native
password login worked. A system Save Password prompt was dismissed by the user;
no additional password-manager save was selected by automation. One Hot Restart
in the same Flutter session restored the saved login automatically. Native checks
then verified Profile values/BMI, recommended workouts, empty Workout History,
empty Food Diary and three recommended meals. The app is left on unfolded
landscape **Profile / Light Mode**, keyboard capture off. Eight native captures
and the final accessibility transcript are saved outside source in:
`/Users/isaac/Desktop/DigiGym-Backend-Restoration/2026-11-25_014348_PST`.

### Persistence, backup and remaining optional integration

Authenticated profile, workout recommendation/history/schedule, meal
recommendation/options/plans, Food Diary and streak reads succeeded. Unauthenticated
profile access returned 401, confirming the auth boundary. A disposable meal plan
was created through the API; it and the profile survived both a backend restart
and a controlled restart of **only the new PostgreSQL service**. The plan was
renamed/read and then deleted through the API. Offline checks scanned 1,486 files /
3,961 blocks with **zero bad checksums**. The profile and authenticated session
remained valid. A clearly marked disposable food entry also passed authenticated
create/read/update/delete checks and was removed. No historical workout, food or
streak records were fabricated for display. Final History, diary, meal-plan and
streak counts are zero. A fresh workout
schedule remains unconfigured; no workout-day choices were invented.

Online USDA food search returns a successful response with `status: unconfigured`
because no `usdaFoodDataCentralApiKey` is configured. This is an optional existing
integration, not a database outage; manual entry, diary reads, recent foods and
the existing recommended meals remain available. No API replacement or UI fix was
introduced to mask it. Local custom-workout tracking and grocery purchases were
not falsely claimed to be server-persisted features.

A full PostgreSQL custom logical dump is stored outside Git at:
`<runtime>/backups/digigym-development-20261125-020446.dump`.
Its TOC and full decode passed, and it was successfully restored into the separate
`digigym_restore_verify_20261125_020446` database. All 44 restored tables are
readable, four module versions match and the saved fitness profile matches the
live database exactly. The verification database is retained but is not used by
the app. Matching auth-service secrets are backed up separately with private
permissions. Neither the dump nor private config belongs in the source checkpoint.

### Checkpoint and preservation

This task changes only this documentation file in the active worktree. Flutter UI,
backend/API/schema/generated sources, Android and offline code are unchanged.
The proposed checkpoint remains **76 paths**: all 42 modified tracked paths plus
34 legitimate untracked implementation/assets/test files. The two existing Swift
`Package.resolved` files remain excluded pending explicit review. Database files,
private runtime/credentials, dumps, evidence, screenshots, logs and caches are
outside the proposed scope. No staging, commit, merge, reset or push occurred.

The restoration review directory contains the full 19-point report, updated exact
checkpoint list/message, service health, API and restart evidence, backup-restore
verification and final source/protected-worktree/old-database preservation audit.

## Duo 3.12 — Profile navigation, folded background and scroll corrections

Implemented November 25, 2026, in the active iPhone Duo integration worktree.
Branch remains `isaac/duo-3-integration`; HEAD remains the verified checkpoint
`f2edb34645571121853ffa0a9752ec96f9b56814`. Changes are **uncommitted and unstaged**
for visual approval. The previous report above is preserved verbatim.

### Requested corrections and retained behavior

1. **Default navigation root cause.** The 3.11 layout builder set
   `_duoDetailOpen = true` whenever it entered the wide layout. This converted
   the automatic Details preview into an intentional navigation selection.
2. **Selection correction.** Only an explicit card/menu action now opens a
   compact destination. `_duoDestination` resolves to the default preview when
   that flag is false, including after Back. Posture changes only update the
   presentation. The existing single local-history entry and keyed destination
   state remain; no new Navigator routes, delays or forced rebuilds were added.
3. **Explicit selection.** All seven destinations were opened explicitly and
   unfolded/refolded on the actual simulator in **both themes**: Details, Edit,
   Preferences, Notifications, Appearance, Password and Support. Each retained
   the selected destination; one Back returned to the main menu. Default
   wide-to-folded behavior was also verified repeatedly in Light and Dark.
4. **Seam root cause.** Dedicated pages repainted the same viewport-relative
   gradient inside the tab shell's narrower safe content area. Its right edge
   met a differently sampled part of the existing full-display background.
5. **Shared background correction.** A Profile-only folded destination scope
   lets the existing full-display tab backdrop remain visible. The shared
   destination and form shells become transparent within that scope. Cards,
   text and controls retain their existing horizontal safe-area reservation.
   Standalone routes and other form callers retain their background defaults.
6. **Themes.** Native captures of all seven folded destinations in both themes
   show continuous pearl/silver or graphite backgrounds through the status strip
   and lower-right region. No palette, global theme or system-UI placement changed.
7. **Bottom root causes.** Outer bottom SafeAreas shortened Settings scroll
   viewports at the inset line. Native keyboard review additionally exposed a
   retained offstage Edit form sharing a PrimaryScrollController with the visible
   page, causing Page Down to assert that multiple positions were attached.
8. **Scroll corrections.** Folded shells reserve the real bottom inset inside
   scroll padding, keeping long viewports at the display edge. Each coordinated
   compact destination now owns its primary controller; wide controllers remain
   separate. The retained Edit draft no longer captures another page's keyboard
   scroll position. No fixed-height spacer or nested form scroll was introduced.
9. **Final content.** All seven pages were checked individually in both themes.
   Native Support shows its final expanded card completely; Edit shows the full
   Save button. Preferences, Appearance and Password fit naturally with all final
   controls visible; Notifications artwork fits without forced scrolling.
10. **Details preserved.** Its existing dashboard and bottom-clearance behavior
    remain unchanged. Both native themes show all eight rows and the full final
    Fitness Profile card, with the corrected background behind them.
11. **Unfolded preserved.** The main heading, left identity/menu, default right
    Body Stats/Fitness Profile, explicit destinations and floating rail retain
    their existing layout. The default right pane has no redundant Details title.

### Files, validation and native evidence

12. **Source files modified:** `lib/screens/profile_screen.dart`,
    `lib/widgets/profile_components.dart`,
    `lib/widgets/digigym_page_shell.dart`,
    `lib/widgets/digigym_form_components.dart`,
    `lib/screens/app_appearance_screen.dart`,
    `lib/screens/workout_preferences_screen.dart`, and
    `lib/screens/getting_started_screen.dart`. This documentation is appended.
13. **New tests:** `test/duo_312_profile_test.dart` adds eight cases, four per
    theme, using the real Home/Profile implementation. Coverage includes repeated
    default/explicit posture changes, route/Back behavior, full-display backdrop
    and safe content bounds, final content, natural short-page height, keyboard
    scrolling after retaining Edit, and an unsaved keyboard-open form across
    posture changes. Existing 3.11 draft/password-state and wide-offset tests
    remain unchanged and pass.
14. **Focused results:** **101 tests passed across ten files** in the final run:
    the new 3.12 file; 3.11, 3.10, 3.9 and 3.7 refinement files; Profile navigation,
    dashboard and form tests; auth forms; and Android 2.4 refinements. This is a
    targeted run, not a rerun of the previous complete 194-test selection.
15. **Formatting/analysis:** eight touched Dart files formatted with zero changes
    on the final check; focused Flutter analysis reports **No issues found**.
    `git diff --check` passes. Two Hot Reloads used the existing Debug session;
    no new Flutter launch, rebuild, Hot Restart or reinstall was performed.
16. **Native evidence:** actual iOS 27.2 iPhone Duo screenshots and notes are in
    `/Users/isaac/Desktop/DigiGym-Duo-3.12-review`, outside Git. `screenshots.json`
    records dimensions and SHA-256 hashes. The default-fold bug was reproduced
    before editing. A temporary `Test Userx` draft survived unfolding/refolding,
    then was restored to `Test User` without Save. Native numeric keyboard focus
    was reviewed; keyboard-open Save reachability and fake password retention
    were asserted in widget tests. No real password was entered or submitted.

    Device Hub's pointer automation returned `noWindowsAvailable`. Light Support
    and Edit were reached with hardware scrolling; the user manually scrolled
    Dark Support to its end and that actual result was inspected/captured.
    Subsequent debug-log inspection exposed the shared-controller keyboard
    assertion above. After isolation, a native Tab/Page Down check with a retained
    Edit draft reached Support's end automatically, with no new exception.

    | Evidence | Actual simulator capture |
    | --- | --- |
    | Default unfolded / resulting folded menu, Light | `01-default-unfolded-profile-light.png`, `02-default-folded-main-profile-light.png` |
    | Folded Details, Light / Dark | `03-folded-profile-details-light.png`, `04-folded-profile-details-dark.png` |
    | Support top / final expanded card, Light | `05-folded-support-top-light.png`, `06-folded-support-expanded-bottom-light.png` |
    | Edit bottom controls, Light / Dark | `07-folded-edit-bottom-controls-light.png`, `20-folded-edit-bottom-controls-dark.png` |
    | Appearance, Light / Dark | `09-folded-appearance-light.png`, `16-folded-appearance-dark.png` |
    | Password bottom controls, Light / Dark | `10-folded-password-controls-light.png`, `22-folded-password-controls-dark.png` |
    | Explicit Preferences wide / folded bottom, Light | `11-explicit-preferences-unfolded-light.png`, `12-folded-preferences-return-bottom-light.png` |
    | Notifications retained / Dark | `13-folded-notifications-after-cycle-light.png`, `21-folded-notifications-dark.png` |
    | Retained draft / native numeric keyboard | `14-folded-edit-draft-after-cycle-light.png`, `15-folded-edit-numeric-keyboard-light.png` |
    | Default unfolded Dark / Preferences bottom Dark | `17-default-unfolded-profile-dark.png`, `18-folded-preferences-bottom-dark.png` |
    | Final expanded Support card, Dark (user-assisted) | `19-folded-support-expanded-bottom-dark.png` |
    | Native keyboard scroll after controller correction | `24-support-keyboard-scroll-after-controller-fix-light.png` |
    | Final folded main Profile, Light | `25-final-profile-after-scroll-controller-fix-light.png` |

17. **Known test limits:** the four previously documented legacy failures were
    not repaired or rerun. An exploratory run additionally encountered six old
    `ios_duo31_parity_test.dart` cases that still seek the former Discover tabs.
    All six reproduce on an isolated export of the unchanged checkpoint, before
    reaching the changed Profile presentation. The test file is unchanged;
    `legacy-parity-comparison.json` and both logs record the comparison. No
    full-suite pass is claimed. Final native logs after the controller correction
    contain no new layout, keyboard-scroll or unhandled exceptions.
18. **Git:** branch and HEAD are unchanged. Final intended inventory is eight
    modified tracked files (seven source files plus this report), one new test,
    and the two preserved untracked Swift `Package.resolved` files. Index is empty.
19. **No publication:** no stage, commit, push, merge, fetch, reset, clean, stash
    or rebase occurred. All work remains available for visual approval.
20. **Preservation:** protected worktree branches/HEADs/statuses and all inventoried
    tracked/nonignored files are unchanged. In the active tree all files outside
    the nine listed source/test/documentation paths retain their starting hashes,
    including Home, Workout, Meals, Groceries, backend/generated APIs, Android,
    offline code, theme definitions, assets and dependency locks. No live plan,
    profile, workout/profile preference, password or account data was submitted. Only the
    appearance preference was switched for review and restored to its initial Light.
21. **Environment:** final read-only checks confirm PostgreSQL accepts connections,
    Serverpod and the existing Flutter VM return HTTP 200, the original Debug/screen
    and Runner processes remain alive, and the same Duo simulator is booted. The
    verified database dump and private credential metadata remain unchanged;
    credential values were not opened. No backend source edit, SQL/migration,
    service restart, authentication change, simulator reset or local-plan write
    occurred. The app is left on **folded main Profile / Light Mode**, with software
    keyboard and keyboard capture off.


## Duo 3.13 — Complete Groceries Overhaul

DigiGym Duo 3.13 — Groceries overhaul review
November 25, 2026 (America/Los_Angeles)

1. Architecture
Extended the existing GroceryItem and GroceryListController rather than creating a competing list. One account-owned controller combines generated ingredient contributions, catalog items and custom entries. GroceryPlanSnapshot is the read-only bridge from existing meals/plans. Home owns the controller across tab changes; application recreation restores the same list from secure device storage. Recipe nutrition, Food Diary, workout completion and backend contracts remain independent.

2. Modified and added files
The exact Duo 3.13 paths are listed below. This list excludes the eight pre-existing Duo 3.12 modified files and its new test, except for the integration document to which this report is appended. Existing integration fixtures now inject isolated grocery storage. Existing grocery screen/filter/controller tests were updated only for the new explicit-generation, catalog, checkbox and progress contracts.

3. Catalog item count
90 unique, stable grocery catalog IDs; offline constants, without a new dependency or network API. Shopping defaults do not claim package sizes, allergy safety, dietary approval or nutrition.

4. Catalog categories
Produce: 22; Protein: 14; Dairy & Eggs: 11; Grains: 11; Pantry: 18; Frozen Foods: 6; Beverages: 8. Existing five category names and ordering are retained; the two new categories are appended.

5. Search and quick-add
Case-insensitive, multi-word name search updates locally on each change. Category and search intersect. A clear empty state offers custom entry. Each row has a separate compact plus for its default purchase amount; tapping its body opens the shared form for adjustment. Adds start unchecked. A short live confirmation appears in the catalog. The small recent list stores up to six entries and displays up to four when browsing all items.

6. Manual/custom items
Add Custom Item is available without any meal plan. Names, amounts, units and categories use the same form as catalog additions. Manual items join the existing shopping list and participate in filters, totals, checkoff, edit, removal and Undo. Recently added entries can be reused even after removal from the shopping list.

7. Editable quantities
Item-body taps open editing; a separate 48-point checkbox changes purchase state. Shared forms support name, positive quantity, unit and category. Plain decimals up to three fractional places are accepted, with a one-million-unit input ceiling; unsupported notation, nonpositive values and fractional count/whole inputs are rejected. Unit choices for an existing amount stay within its supported measurement family; a new custom item can choose its initial family. Examples include 3 to 6 whole bananas, count-based eggs, and lb/oz chicken amounts. Editing an item never changes entry count or its checkbox. Source quantity overrides are marked and preserved on matched future updates.

8. Units and accuracy
Central GroceryAmount/GroceryUnit logic supports g, kg, oz, lb; ml, L, US fl oz, US tbsp, US qt and US gal; plus count and whole. Quantities use integer millionths for stable decimal addition. Conversions are only within weight or within US volume. Count and whole are separate dimensions and are not automatically interconverted. No density, package yield, whole-produce weight equivalent or raw/cooked conversion was invented. Generated ingredients retain their original recipe quantities; display uses the existing rounded recipe labels until edited. Catalog purchase defaults are independent of recipe conversions. Thus a weighted avocado or shell-free egg ingredient remains a weight: there is no verified whole-item conversion in the current recipe data. Users can edit its purchase quantity in its supported family, or add a separate count/whole catalog item.

9. Aggregation and duplicates
Generated ingredients aggregate by trusted ingredient ID plus measurement dimension. A missing ID falls back only to trimmed, case-normalized exact names with collapsed whitespace. Compatible measures combine; incompatible dimensions remain separate entries. Raw/cooked products and distinct milk types remain distinct. Source references retain plan/day/item or recipe information and original ingredient quantities. Individual recipe contributions are idempotent by recipe ID. A catalog/manual re-add with a reliable exact match offers Increase amount, Add separately, or Cancel; increasing preserves the checkbox and updates the existing amount instead of silently duplicating it.

10. Shopping progress
Progress is purchasedCount / current items.length, with zero for an empty list. The lavender bar reflects every current list entry independent of quantity, source, status filter or category. Wording is “X / Y items checked off” and “Z left to buy.” Native review demonstrated 3 / 11 with 8 left to buy. Add, remove, check and uncheck all update the denominator/numerator appropriately; editing quantity leaves entry count unchanged. Workout progress is untouched.

11. Folded control
On the iPhone Duo outer display, the large summary Add Item is omitted and a 48 x 48 theme-green rounded-square plus sits immediately after the neutral category Filter control. All | To Buy | Purchased | Filter | plus fits on the native folded row. Readable text is retained; extreme text scaling can scroll the status chips instead of clipping them. The plus opens a dedicated safe-width, full-screen Add Groceries route, with the atmospheric background filling the display.

12. Unfolded control
The approved current two-column proportions remain .43/.57 with the same left summary/category navigation and right status/categorized list. The Add Item button stays in its original summary position and changes from 60 to 54 logical points (10% shorter), retaining more than the 48-point touch minimum. The catalog opens as a scrollable frosted landscape dialog, with a close action and no extra permanent tab. Modal/catalog and form overlays own their keyboard scroll controllers independently of the shopping list behind them.

13. Persistence
Production authenticated accounts use the already-installed FlutterSecureKeyValueStorage, with versioned JSON and serialized writes. Saved fields include all list entries, quantities/units/categories, checkboxes, source contributions/references, original recipe quantities, manual overrides, generated-item removal tombstones, ID sequence, source name/ID and small recent history. A failed/corrupt load blocks mutation and offers Retry rather than replacing saved data. Save errors remain visible with Retry saving. Queued writes are flushed in form flows and covered by reload/failure tests. No cross-device sync is claimed.

14. Account scoping
The storage key uses a UUID-v5 namespace of the stable current Serverpod account UUID, not email. The payload also validates the owner and version before applying it. No migration reads or attaches old account keys, old meal-plan selections, or old grocery data. Old local data is not deleted. Unidentified/demo compatibility controllers remain session-only and do not adopt an authenticated account’s store. The plan UI rejects a NutritionController belonging to a different account.

15. Recommended-plan integration and current limitation
The current Meals implementation does NOT persist a seven-day recommended plan or a recommended-plan activation flag. Recommendations are three recipe options. With no selected saved plan, Groceries honestly offers Use Recommended Meal Options, generating one serving of each actual current recommendation only after confirmation. It never calls these a weekly active plan, multiplies them by seven, invents meals, or changes active selection. A future Meals overhaul must expose an actual recommended weekly plan/active-source reference if that distinct feature is added.

16. Active custom-plan integration
When a saved custom plan is active, Groceries reads the existing account-scoped LocalMealPlanPreference/NutritionController selection, fetches all existing plan items, and resolves stored recipe sourceType/sourceId against the existing recipe catalog. Supported canonical serving quantities scale actual ingredients across all seven day labels. Empty days add nothing. Unknown/manual/online foods, unavailable recipe IDs, or unsupported serving bases are counted and skipped with a non-blocking explanation; names/calories alone never fabricate ingredient composition. The next Meals integration needs stable ingredient snapshots or trusted versioned recipe IDs plus serving bases for those unsupported entries. The current development account had no active saved meal plan; native review preserved that selection. Active custom-plan scenarios were verified with isolated integration fixtures, not by creating or activating real backend plans.

17. Generate and Update
Entering Groceries, rebuilding Home, changing profile preferences or changing the active plan does not regenerate or replace the list. Initial active custom plans offer Generate Shopping List; existing generated sources offer Update List. Every explicit preview gives source name and counts of new, updated and removed entries. Removal consequences and skipped meals are explained. Cancel applies nothing. Confirm applies the preview. Existing recommendation options remain available without forcing plan activation.

18. Preserved user changes
Plan updates replace only the active-plan contribution while retaining individual-recipe contributions and unrelated manual/catalog entries. Stable matched ingredients keep checkboxes. Overrides retain their edited name, amount and category on matched suggestions. Deliberately removed generated IDs remain tombstoned across updates, absent ingredients, plan switches and reloads. Repeated updates are idempotent. A changed requirement does not silently uncheck an item. The summary explicitly explains how matching state is retained and when obsolete suggestions are removed. Source labels reflect visible generated entries: a manual-only list does not retain a misleading old plan label, while generation metadata remains available for explicit updates.

19. Individual meals
The existing folded and embedded recipe details now optionally expose Add Ingredients to Groceries beside their existing flows. It previews actual recipe ingredients using the same aggregation/update logic and confirmation surface. It never invokes Log Meal or Add to Plan. Native review opened the Chicken Rice Bowl grocery preview (0 new, 4 compatible amount updates) and cancelled it; application of recipe contributions and idempotence were verified in isolated data tests. Diary logging remains independent.

20. Backend audit
Read-only inspection found no compatible grocery persistence API in the existing client/data-source/server endpoint layer. Existing meal-plan APIs store FoodPortion recipe references and nutrition, not arbitrary ingredient snapshots. No grocery endpoint was invented. No Serverpod schema, migration, production API, authentication, profile, workout History or streak implementation changed.

21. Remaining backend work
Server-owned grocery synchronization, cross-device conflict handling, ingredient snapshots/versioning for manual/online saved foods, and an actual recommended weekly-plan source remain future integration work. This phase provides account-scoped device persistence and existing recipe-backed plan generation. It does not claim cross-device synchronization or ingredient knowledge missing from Meals.

22. Native verification and screenshots
Used the existing Apple iPhone Duo (9374EE5D-0271-4C54-9CC3-9859BC02D31B), iOS 27.2, and digigym-duo-ios debug session. Five Hot Reloads and one Flutter Hot Restart; no simulator reset, reinstall, backend/database restart, or device reboot. Captured 25 unedited simulator PNGs outside Git; screenshots.json records paths, dimensions, sizes and SHA-256 values. Verified folded plus/catalog, live search, quick-add, custom creation, editing bananas to six whole, separate checkboxes, category browsing, All/To Buy/Purchased, real progress, explicit recommendation generation/update, manual-item survival, posture changes and the last catalog row (Coconut water) reachable by native keyboard scrolling. Native Hot Restart recreated Dart application state and reloaded the 12-entry list, three checkoffs, six-whole banana edit, custom item and source data from secure storage. Full OS process restart/device reboot was not performed, and is not described as natively tested. Model/widget tests cover fresh controller/application reconstruction. Native active-custom-plan application was not performed because no plan was active and real plan selection/data was preserved. Software-keyboard/large-text geometry was tested in widgets; native catalog input and scrolling used the hardware keyboard. No new native debug exceptions or overflow markers were found in the task’s log window.

Native cleanup: removed only the three new shopping entries (Duo313 review item, Bananas, Eggs); restored Avocado and Broccoli to unchecked. The final list contains the same nine actual recommended ingredients as the initial session list, now explicitly generated and saved, all unchecked. Small Recent Items history remains as designed. Light Mode, All status, All Items category, folded Groceries and keyboard-capture-off are the final visible state. No Food Diary entries or backend meal plans were created for review.

23. Tests
Final combined run: 165 passed across 18 focused files (final-verified-tests.log), including all three new Groceries test files, existing grocery controller/filter/screen tests, prior Duo 3.3 sidebar coverage, meal mapping/recommendations, nutrition data/math/Home indicators, Duo 3.11 and 3.12 navigation, Profile forms, authentication forms and Android 2.4 refinements. An additional 49-test grocery-only run passed after overlay isolation; the final combined run also includes the manual-only source-label regression. Coverage includes account separation, storage recreation, checkoffs, overrides, tombstones, recents, failed loads/saves, compatible/incompatible units, canonical recipe portion scaling, no-active/active-custom plans, skipped ingredient data, explicit confirmation/cancel, duplicate-safe updates, manual preservation and no Diary/plan mutation.

24. Formatting and analysis
Dart formatting completed for changed source/tests; final no-change formatting check and focused analysis are recorded in format-check.log and analysis-final.log. Final focused analysis: no issues found. git diff --check passes. No broad “entire application passes” claim is made.

25. Known legacy failures and scope
The four previously documented Profile/integration legacy assertions and six old iOS parity assertions from Duo 3.12 were not rerun or repaired in this scope; see the previous Duo 3.12 report and checkpoint parity comparison. Those older assumptions include former default editors, Discover tabs, recipe Back and active-timer navigation. Existing tests still assuming implicit grocery generation or a direct Add Item dialog need the new explicit catalog/setup contract when run; they are not claimed to have passed, nor relabeled as baseline failures. All selected, updated focused tests passed; no new failure remains in the 165-test run.

26. Git state
Branch: isaac/duo-3-integration. HEAD: f2edb34645571121853ffa0a9752ec96f9b56814, unchanged. All work is unstaged and uncommitted; the index is empty. Full final status is in git-status.txt. It includes the pre-existing Duo 3.12 changes and two unchanged untracked Swift Package.resolved files, which remain excluded from this feature work.

27. Duo 3.12 preservation
The seven pre-existing Profile/Settings implementation files and the new Duo 3.12 test remain byte-identical to task start. The existing integration document was verified against its initial SHA-256 before appending this report; all prior content remains verbatim. The complete Duo 3.12 navigation tests pass in the final combined run.

28. Protected worktrees
Initial/final branch, HEAD, Git status and tracked/nonignored file hashes match in team-integration, duo-responsive and offline-demo. No protected worktree was modified. The working tree diff contains only Groceries/shared data wiring, the permitted minimal recipe action, relevant tests/fixtures and this appended report. No Android-specific implementation was changed.

29. Services and recovery safety
PostgreSQL 16.13 is accepting connections on the existing persistent service; Serverpod returns HTTP 200 and the same Flutter debug service returns HTTP 200. Serverpod, PostgreSQL, Runner and debug-session processes remain alive with their existing PIDs. The verified logical database dump hash, frozen recovery backup seals and private credentials-file metadata are unchanged. Credential contents were never opened. No database reset, migration, backend restart, account operation, intentional Food Diary/meal-plan/workout backend write, or recovery-backup modification was performed.

30. Review boundary
No stage, commit, push, fetch, merge, reset, clean, stash or rebase was performed. Changes are ready for visual review. The feature’s remaining limitations are the existing Meals ingredient/recommended-weekly-plan data gaps and local-only synchronization boundary described above.

Exact Duo 3.13 modified/added implementation and test paths:
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/data/grocery_catalog.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/models/grocery_amount.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/models/grocery_item.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/models/meal.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/screens/add_groceries_screen.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/screens/grocery_item_editor.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/screens/grocery_screen.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/screens/home_screen.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/screens/meal_details_screen.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/screens/meal_page.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/screens/nutrition_workspace.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/services/grocery_list_controller.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/services/meal_plan_grocery_adapter.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/widgets/grocery_dialog.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/widgets/grocery_plan_actions.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/lib/widgets/grocery_shopping_card.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/duo_313_groceries_test.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/duo_313_grocery_widgets_test.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/duo_313_meal_grocery_integration_test.dart [new]
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/duo_33_refinements_test.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/duo_3_integration_test.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/grocery_list_controller_test.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/grocery_shopping_filters_test.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/test/meals_groceries_screen_test.dart
- /Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration/docs/duo_3_integration.md [append only]


## Duo 3.13.1 — Groceries UX refinements (2026-11-25)

The iPhone Duo summary now has one 48-point green square with a white plus in every supported pose and theme. The source text shares its top alignment; folded filters no longer include an extra plus. Generate Ingredients is offered only for usable suggestions; Update Ingredients requires both changed source requirements and a meaningful visible merge. Current sources and comparisons masked by shopping overrides/removals produce no no-op prompt. Existing version-1 contribution metadata remembers accepted comparisons without a storage migration.

Unfolded landscape uses the existing Add Groceries catalog inline in the right pane. The left column, shopping filters and scroll state remain. The same catalog session carries search/category state between the folded route and the inline pane; existing quantity forms survive posture transitions. Catalog, recents, duplicates, editing, aggregation, explicit updates, checkoffs and account-owned persistence are reused. A native cleanup finding also led to a guarded Undo-notification timer and a rapid-removal regression.

Validation: 185 focused tests passed across 19 files, including the previous 165-test selection and 20 new checks. Formatting verification: nine Dart files, zero changes. Focused analysis: no issues. Native iPhone Duo iOS 27.2 review covered Light/Dark folded/unfolded layouts, inline search and multiple additions, custom creation, quantities, filters, checkoffs, final-item reachability and persistence after Hot Restart. Source-change/update application used isolated fixtures to preserve actual meal selections. The original nine-item shopping list was restored after native review; small recent-item history remains as designed. The corrected Undo timing was verified in widgets and loaded by the final Hot Reload.

Full 23-point report, 16 native screenshots, three clearly labeled fixture images, test/analysis logs, exact Git status and preservation/service audits:
`/Users/isaac/Desktop/DigiGym-Duo-3.13.1-review/FINAL-REPORT.txt`

Branch and HEAD remain `isaac/duo-3-integration` / `f2edb34645571121853ffa0a9752ec96f9b56814`. No staging, commit, push or branch synchronization. Prior Duo 3.12/3.13 content, the two Swift resolution files, all protected worktrees, persistent PostgreSQL, Serverpod, private credential metadata and backup seals remain protected. Existing unrelated legacy test failures and the Meals weekly-plan/local-only data limitations are documented in the full report.
