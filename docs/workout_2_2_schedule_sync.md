# Workout 2.2: selected-day synchronization

## Root cause and shared assignment

The server stores weekday choices. `WorkoutScheduling.week` already derives each
dated assignment, including its complete `WorkoutPlan`, using the existing local
catalogue. Weekly popups used this mapping; the main card, preview, and Exercises
tab independently used the static primary `WorkoutPlan.forUser` instead.

The Android Workout 2.1 path now holds a local selected date and uses that same
existing `AssignedWorkoutDay` throughout My Plan, Exercise Preview, View Plan,
and Exercises. Weekday taps still open the existing popup. Schedule notifications
recompute the selected assignment after edits. Leaving Workout resets the preview
to today; local-day rollover also resets it. No assignment or prescription rules
were changed. Demo, Duo, and other existing clients retain their previous path.

## Preview and execution boundaries

- Today's configured, non-recovery assignment can use the existing Play and
  completion workflow. The prescribed plan passed to the controller is the
  displayed plan, never an implicit primary-plan fallback.
- Other dates are read-only previews. Their full plans show chips and instructions
  without writable checkmarks or completion controls. They cannot submit under
  today's date. Play confirmation and open full-plan actions recheck date,
  assignment identity, and account before acting.
- Recovery remains optional and non-recording. Real rest days have no invented
  duration, exercises, Play, or save action. Unconfigured/unavailable schedules do
  not pretend to be primary-plan assignments.
- An active session's original snapshot is retained if the displayed assignment
  changes. Its existing timer/save/reconciliation controls remain separately
  available, including pending legacy streak retries after a confirmed save.

Exercise Preview reuses Workout 2.1 prescription formatting and chips through
`WorkoutExerciseList`'s read-only presentation. It adds no checklist, progress
counter, persistence, or logging action. Existing instructions remain expandable.

## Checklist and backend handoff

Selecting a date never calls checklist toggle/start or changes its active plan.
Existing account/date/plan/set storage and today's Home progress projection are
unchanged. Schedule edits cannot mutate active session snapshots or history.

No new backend data is needed to show existing assignments. Genesis and Yoni would
need an approved dated-session/execution contract before enabling past/future-day
logging or recovery credit. The current completion API is not a backdating API.
Do not infer detailed physical performance or verified adherence from checklist
marks or schedule selection. No endpoints, protocols, policies, or databases were
changed in this frontend stage.

## Validation

Focused fake-repository tests cover assignment/popup/preview consistency, Dark and
Light Mode at 320 logical pixels, date/plan guards, schedule edits, preserved
checklists and active sessions, and exact assigned-plan start/save payloads.
Android review uses the existing account's unchanged schedule; today is Rest Day,
Thursday is Lower Body Strength, and Friday is Recovery & Mobility. Review images
are ignored files under `build/workout22-review`. No real workout or schedule was
saved during manual verification.
