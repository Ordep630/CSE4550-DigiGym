# Workout 2.3 — UX refinements and streak review

Worktree: `/Users/isaac/Desktop/CSE4550-DigiGym-team-integration`  
Branch: `isaac/team-integration`  
Reviewed November 22, 2026. Existing uncommitted work was retained.

## Delivered behavior

- Android Workout now renders its shared fitness-level/History row and segmented tabs above the existing PageView. Previously each page contained another copy of those controls, causing the duplicated moving headers. The app bar and floating navigation remain unchanged. Pages retain their existing controller, full viewport width, vertical scrolling, PageStorage and checklist/selected-day state.
- Workout's synchronized Weekly Schedule sets `showDayPopup: false`: a tap updates the main assignment, preview and Exercises content immediately. The widget's default remains true, and Home's existing `showWorkoutDay` path is unchanged. Current-day badge styling is unchanged.
- The outlined, right-aligned book action now reads **Guide**. Its minimum visual height remains 38 logical pixels with the existing padded tap target. The surrounding gaps changed from 8/6 to 4/2 pixels, bringing the first exercise card up by 8 pixels. The original walkthrough destination and exercise cards are unchanged.
- More Workouts now reads: **Explore workouts suited to your goals. Your main plan stays unchanged.** Its heading and recommendation cards are unchanged.
- The streak popup has an 18-pixel semibold **Workout Streak** title, the original close control without the small header flame, a 60-pixel orange flame beside a 52-pixel count, and a smaller **Day streak** label. Reduced gaps and a single compact status line replace the tall stacked presentation. The seven-day row, History navigation, modal material, theme rules, 75% maximum viewport height and scrolling remain intact. The numeric value still comes from the same server request as Home's badge.

## Play investigation

No frontend eligibility regression was found for a supported workout assigned to today. The original 53-pixel circular Play widget, confirmation, timer, prescription snapshot, manual completion and save/retry paths were already present and remain unchanged. Focused tests verify that today's assigned lower-body plan starts and saves its own prescription, without requiring set checkmarks.

The isolated account currently has repeating days `[0, 2, 4, 5, 6]`. Its current Sunday assignment is **Recovery & Mobility**, following Saturday's strength opportunity under the existing scheduling rule. Recovery is explicitly non-recording, so hiding Play here is intentional. Past/future previews, genuine rest, missing assignments and an unresolved active session also must not create a second executable session. Existing resume/save/retry controls remain available for a retained session.

The supported-today Play screenshot uses an isolated widget fixture with fake data and a valid Sunday strength assignment. It is not a claim that the real account's recovery day became recordable. No real schedule was edited and no workout was saved during this review.

## Card measurements and future artwork

Pixel 10 Pro: physical 1280 × 2856, device pixel ratio 3, logical viewport 426.7 × 952. The live Flutter inspector reports a card width constraint of **386.6667**, height unconstrained (`0..Infinity`).

| State | Logical size | Width:height | Evidence |
|---|---:|---:|---|
| Today's supported strength, idle | 386.7 × 262 | 1.48:1 | Same widget at Pixel width, fake-data fixture |
| Tuesday strength, preview-only | 386.7 × 286 | 1.35:1 | Live Pixel render object |
| Today's Recovery & Mobility | 386.7 × 302 | 1.28:1 | Live Pixel render object |
| Monday genuine Rest Day | 386.7 × 148 | 2.61:1 | Live Pixel render object |

All three card types keep the existing **16-pixel corner radius and 20-pixel inner padding**. These are content-driven heights, not fixed image slots. Preview notices, title/description wrapping, saved/timer controls, text scaling and available width change the height. Standard Android uses the available width minus the existing 20-pixel gutters on each side; a wider orientation therefore widens the card and can reduce wrapped text height. Existing responsive layout paths are unchanged. No card dimensions were changed for artwork.

Recommended source canvases, with crop tolerance and quiet space behind text:

| Card | Source aspect | Suggested minimum export |
|---|---:|---:|
| Strength | 3:2 | 1200 × 800 |
| Recovery | 5:4 | 1280 × 1024 |
| Rest | 13:5 | 1300 × 500 |

These exceed the current 3× card bounds (1160 × 786, 1160 × 906 and 1160 × 444 respectively). A future background treatment must allow cropping/repositioning rather than dictate card height. No artwork or image widget was created.

## Exact two-versus-three discrepancy

Authenticated read-only inspection returned six existing history records and a server streak of **2**:

| Local date (America/Los_Angeles) | Existing saved evidence | Previous popup |
|---|---|---|
| November 20 | ID 1, Synthetic API connection check, detailed partial, 10 seconds active, activityEligible=true, planCompletionEligible=false | Check |
| November 21 | IDs 2–3 detailed partials plus ID 4 legacy completion | Check |
| November 22 | IDs 5–6 legacy completions | Check |

The old popup marked every distinct saved history date as completed. The number comes from `workoutStreak.getMyStreak`, a separate legacy compatibility counter. Legacy completion saving calls `recordCompletion`; detailed finalization explicitly does not issue that call or award streak/XP rewards. November 20's connectivity partial therefore appeared as a third check even though it did not contribute a legacy counter increment. The two legacy completion dates are November 21 and 22; multiple saves on November 22 do not increment twice. This is a source/meaning mismatch, not a discovered timezone shift or stale count. The record saved at `2026-11-21T07:40Z` is November 20 locally.

The popup now shows completion checks for November 21 and 22 and an outlined activity-only circle for November 20, with a short explanation that saved activity and streak credit can differ. It does not change the server's 2 to 3.

## What the frontend can establish safely

`workout_streak_activity.dart` classifies presentation evidence only; it does not calculate a streak:

- Positive saved IDs and the current account are required; future timestamps are excluded. Local checkmarks are not an input.
- Legacy saves retain the existing legacy classification, except explicitly false eligibility is never promoted to completion. Detailed completion checks require policy 1, completedAsPlanned and both saved eligibility flags true.
- Eligible detailed partial/activity-only records receive a distinct outlined marker, not a completion check or an invented streak award.
- Explicitly ineligible/no-activity records receive no completion credit.
- Today's reliably loaded rest/recovery assignment can receive a neutral sleep marker when there is no saved evidence. Today's open workout is not labeled missed. Existing saved evidence is not erased by a later schedule edit.
- An absent historical record remains **unknown**, not a guessed rest day or missed training opportunity. The current repeating pattern is never applied retroactively.
- Calendar dates use the existing device-local `completedAt.toLocal()` convention. Streak/day refreshes rebuild the displayed dates; account guards and the shared authoritative count are preserved.

## Numeric rest-day-aware streaks: backend handoff for Genesis and Yoni

**Not fully supported by existing frontend data. The numeric streak remains the server result.** The existing server calculator counts consecutive calendar dates and returns zero after a gap greater than one day. It reads neither weekly assignments nor historical rest/recovery decisions. Thus it can still expire a streak over rest days. No frontend workaround or second counter was introduced.

Required backend contract:

1. Store effective-dated/versioned assignment evidence for each training opportunity, including owner, local date/timezone/day boundary, plan identity, rest/recovery/recordable classification and relevant schedule revisions. Do not reconstruct history from today's edited weekday list.
2. Define authoritative streak qualification for legacy saves and detailed policy-versioned outcomes. `activityEligible` and `planCompletionEligible` are eligibility evidence, not an existing per-day streak award. Decide partial-session policy explicitly; exclude no-activity/ineligible outcomes and non-recording recovery. Repeated saves must remain idempotent per credited opportunity/day.
3. Calculate across finalized training opportunities: rest/recovery adds zero and cannot break the run; a reliably scheduled, elapsed missed training opportunity breaks it; today's still-open opportunity must not expire it early. Use calendar-day boundaries consistently across timezone/DST changes.
4. Return the shared authoritative count plus dated status/credit decisions (qualifying, neutral rest/recovery, elapsed miss, open, unknown), as-of date/timezone and policy version. Home's badge and popup must consume the same result. Handle legacy reconciliation and unknown historical assignments explicitly without inventing credit or rewriting the six existing records.
5. Cover the requested workout–rest–workout, missed-training, multiple-rest-day, optional-recovery and today-open cases, plus same-day duplicates, partial/no-activity, account isolation and timezone boundaries. Frontend tests here do not pretend to validate an unavailable historical backend calculation.

No Serverpod source, endpoint, generated model, migration or database record was changed.

## Files changed by this task

Frontend:
- `lib/screens/workouts_screen.dart`
- `lib/screens/workout_exercises_screen.dart`
- `lib/screens/home_screen.dart` (streak-dialog data wiring only)
- `lib/widgets/workout_week_view.dart`
- `lib/widgets/workout_streak_dialog.dart`
- `lib/models/workout_streak_activity.dart` (new presentation helper)

Focused checks:
- `test/workout_assignment_sync_test.dart`
- `test/workout_final_polish_test.dart` (Guide assertions only)
- `test/workout_streak_dialog_test.dart`
- `test/workout_streak_activity_test.dart` (new)
- Existing `test/goldens/workout_streak_popup_{dark,light}_{android,iOS}.png` expectations (four). These refresh the shared popup's existing tests; no Duo/iOS integration was started.
- This report: `docs/workout_2_3_ux_and_streak_review.md`.

## Validation and review captures

Formatting and focused analysis: no issues. The final focused assignment/streak run passed 25 tests, including four existing popup screenshot comparisons. The separate Guide destination test passed. A fake-data supported-today review capture also passed its assignment test.

Checks include fixed shared header bounds through swipes, full page settling/tap selection, vertical scrolling, durable checklist state across tabs, direct schedule selection in both themes, correct prescriptions, rest/recovery/past/future restrictions, stale confirmation and midnight guards, assigned-plan timer/manual save, save-refresh races, account isolation, activity/completion distinctions, unknown historical dates, neutral/open presentation, signed-out/error/retry states, and a small-screen popup at 3× text scale.

Live Pixel Hot Reload succeeded without restart/rebuild. Dark and Light Mode were inspected. Home's weekday popup and streak-to-History navigation were verified. Original Dark Mode was restored. No history/schedule mutation was used for UI review.

Review folder: `/Users/isaac/Desktop/DigiGym-Workout-2.3-review/`

1. `01-fixed-header-after-swipe.png` — live Pixel.
2. `02-today-supported-fixture.png` — clearly isolated fake-data supported-today Play state.
3. `03-compact-guide.png` — live Pixel; original destination verified.
4. `04-direct-weekday-strength.png` and `04-direct-weekday-rest.png` — live direct selections without popup.
5. `05-streak-dark.png` — live compact popup with actual saved values.
6. `06-workout-light.png`, `07-streak-light.png` — brief Light Mode review.
7. `pixel-measurements.json` — live render constraints/sizes and unchanged header/tab bounds before/after swipe.

## Git and environment safety

Initial state: 36 modified tracked files, 25 untracked, nothing staged. Final state: 42 modified tracked files, 28 untracked, nothing staged; this includes the pre-existing work. A SHA-256 comparison against the task-start inventory found no removed baseline files and changes only in the files listed above. Floating navigation and global theme files match their task-start bytes. Home ring calculations, session/checklist persistence, scheduling rules, history filters, Monthly Activity, Meals, Groceries, Profile and backend source match their task-start bytes.

No commit, push, merge, rebase, reset, protected-worktree change, database edit or artwork generation. The existing Pixel emulator, Flutter session and isolated backend remain running at the original runtime and ports.
