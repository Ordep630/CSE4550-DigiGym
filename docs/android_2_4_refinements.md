# DigiGym 2.4 — Android rest/recovery presentation and Meals refinements

Checkpoint `25b6bd44a4b52b60ab8c685a47ccd65eba1cb067` remains the branch HEAD. This refinement is uncommitted on `isaac/team-integration`.

## Home schedule presentation

`DashboardPage` listens to the existing authenticated `WorkoutScheduleController` and resolves **today's device-local date** through `WorkoutScheduling.week`, the same assignment logic used by Workout 2.2. The schedule must belong to the displayed account, be loaded/configured, and have no current error. Workout's selected preview date is not used. Missing/unreliable schedule data or unavailable/loading history retains the established available/unavailable display.

`DailyOverviewData.workoutDay` is a separate presentation enum: training, rest, recovery. Existing history eligibility and saved-progress precedence remain in use. Saved qualifying activity keeps the original green projection even if the current assignment is rest/recovery. Local marks must belong to the account/date and, when today's assignment is reliable, match its supported non-recovery plan. Unrelated/old strength marks cannot turn a rest/recovery assignment green.

With ready history and no qualifying saved activity, a genuine rest assignment shows **Rest Day / Time to recover**; optional non-recording recovery shows **Recovery Day / Light movement & recovery**. The outer ring uses steel `#9CA8B3` in Dark Mode and slate `#5C6873` in Light Mode, with a subdued sleep icon. Only its rendered schedule indicator is full. `workoutProgress` is not set to 1, no saved completion is manufactured, and ring semantics describe a scheduled status without credit.

The existing 15-pixel stroke, 3.5-pixel gaps, radii, rounded styling, empty center and subtle finish are retained. Orange/blue values and rendering are unchanged. Rest/recovery creates no history, checklist mutation, weekly active day, Monthly Activity mark, reward or streak increment. Schedule notifications and existing date/account refreshes update the display; no new persistence or schedule algorithm was added.

## Workout Streak popup

On the standard authenticated Android path, the smaller semibold **Workout Streak** title and original X remain. The small header flame stays removed. The approved orange flame is stacked above the prominent count, **Day streak**, and encouragement, with compact gaps. A restored graphite/pearl glass status card sits below the seven-day legend with a small status glyph, semibold message and muted supporting text.

The status card distinguishes saved completion, saved activity only, no qualifying completion, reliable current rest/recovery, and no recorded workout. Local checkmarks cannot trigger a saved-workout claim. Rest and recovery wording explicitly avoids completion or reward credit. Saved evidence takes priority over an edited schedule.

The large bottom History button is replaced by a 48-pixel orange icon beside **Your Last 7 Days**, with the accessible tooltip **View Workout History**. It returns the same modal result and opens the existing complete Workout History screen. The scroll view and existing 75% maximum viewport height remain; no fixed height was added. The existing non-Android composition is retained through the opt-in flag.

**Known backend limitation:** the displayed count still comes from the existing authoritative server endpoint, shared with Home's badge. The server counts consecutive calendar days and does not have historical assignment snapshots. Rest-neutral numeric streaks remain pending Genesis/Yoni's versioned assignment history, authoritative eligibility/credit policy and dated status contract, as documented in Workout 2.3. This frontend does not infer past rest days, replace the count, award credit or rewrite records. November 20's activity-only marker remains distinct from November 21/22 completion marks.

## Meals content styling

Android Discover opts into the shared recommendation card's refined presentation. Calories retain their 17-pixel size and use semibold weight with the existing `HomeActivityColors` tokens: Dark `#FF8800`, Light `#C45412`. Food-category glyphs retain their artwork and dimensions, using theme `onSurfaceVariant` gray; containers use a neutral `onSurface` tint at 5.5% opacity. Card geometry, glass, meal names, serving text, macro chips, chevrons and actions remain unchanged. Other callers retain the component's default presentation.

Android Diary entry names, calorie text and P/C/F values use semibold weight. Only the serving quantity is emphasized within its existing line; unit and timestamp remain secondary. Existing nutrient-label colors and compact chip layout are preserved. No nutritional values, saved food records, form logic, selection/logging, date selector, Add Food, tabs, calorie progress/flame artwork or navigation styling changed. Demo/Duo/iOS paths are not enabled for these refinements.

## Changed files

Frontend:
- `lib/models/daily_overview.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/nutrition_workspace.dart`
- `lib/widgets/daily_overview_card.dart`
- `lib/widgets/meal_recommendation_card.dart`
- `lib/widgets/workout_streak_dialog.dart`

Verification/documentation:
- `test/android_24_refinements_test.dart` (new)
- `test/ui_consistency_test.dart` (Diary semibold expectation)
- `test/workout_streak_dialog_test.dart` (stacked layout, status card, History icon checks)
- `test/goldens/workout_streak_popup_dark_android.png`
- `test/goldens/workout_streak_popup_light_android.png`
- `docs/android_2_4_refinements.md` (this handoff)

## Verification

52 focused checks passed: 48 relevant unit/widget checks plus four popup screenshot comparisons. Only the two Android expectations were refreshed; iOS expectations are unchanged. The new nine tests cover neutral/green geometry in both themes, preserved orange/blue values, saved legacy/detailed/partial precedence, supported local marks, stale dates/plans, missing owner/schedule/history, schedule notification updates, no credit or writes, dynamic rest/recovery status cards, calorie colors, icon styling, Diary hierarchy and retained meal logging navigation/data. Existing Home refresh/account/date, streak eligibility, save races, popup error/retry, 3× text scrolling and Meals/navigation checks also pass.

Changed Dart files were formatted and focused analysis is clean. The existing Pixel 10 Pro session received Hot Reload without restart or rebuild. Live Dark/Light checks confirmed Meals and streak styling, accessible History navigation, and unchanged saved calorie values. Original Dark Mode was restored. The real account already has qualifying saved activity on its recovery day; Home correctly remains green. Neutral-state review images therefore use isolated fake-repository fixtures, not changes to real history or the schedule.

Review folder: `/Users/isaac/Desktop/DigiGym-2.4-review/`

- `01-home-workout-fixture.png` — isolated scheduled training day.
- `02-home-rest-fixture.png` — isolated genuine rest day.
- `03-home-recovery-fixture.png` — isolated non-recording recovery day.
- `04-streak-dark.png` — live actual count/history.
- `05-discover-dark.png` — live Discover.
- `06-diary-dark.png` — live Diary.
- `07-home-rest-light-fixture.png` — isolated Light Mode neutral state.
- `08-discover-light.png` — live Light Mode Discover.
- `09-streak-light.png` — live Light Mode popup.

## Safety

No commit/push/merge/rebase/reset, dependency, backend source, endpoint, migration, database, artwork, Profile, Groceries, Workout screen or protected-worktree change. Floating navigation, global themes and calorie progress/flame files match task-start bytes. The three intentionally uncommitted earlier detailed-workout files also match task-start bytes. The original emulator, Flutter Debug app and isolated backend remain running; no duplicate service or database reset was used.
