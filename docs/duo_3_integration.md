# Duo 3.0 integration review

Integration branch: `isaac/duo-3-integration` in
`/Users/isaac/Desktop/CSE4550-DigiGym-duo-3-integration`.
Functional foundation: Android `6ca789a73a0e110e6aa83753f4e3f3107ebbc250`
(includes `25b6bd44a4b5`). Visual/layout reference: Duo
`ec155a37dba9a0aace1ea98f672a156a31d6fe19`.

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
