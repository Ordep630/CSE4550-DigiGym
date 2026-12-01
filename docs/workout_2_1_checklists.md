# Workout 2.1 local checklists

Android's standard, authenticated frontend shares one checklist controller between
Home and Workout. Demo and Duo retain their existing path. This is self-reported,
device-local prescription tracking, not detailed performance logging or a receipt.

## Storage and identity

The existing secure key/value adapter stores version 1 JSON under
`digigym.workout.checklist.v1.<account UUID>.<local yyyy-MM-dd>`. The document repeats
its owner and date and contains the active plan ID, per-plan marked set IDs,
started-plan IDs, and archived rounds. Ownership/date mismatches and read failures
block writes; errors are shown with a retry action. Serialized read/modify/write
operations publish marks only after storage succeeds. Failed writes retain the
previous durable state.

Plan IDs are deterministic UUID v5 values from ordered original prescriptions,
including names, targets, rest and instructions. Exercise order and set slot derive
stable set UUIDs, so duplicate names cannot share marks. Changed plans and dates
do not inherit a prior checklist; old marks remain stored. Home uses the last
interacted known plan, falling back to the current recommendation, never a sum of
different plans. Foreground, tab-return and midnight refresh handle local-day changes.

Successful explicit saves retain the checklist for reference. The first confirmed
Play preserves marks entered before starting the timer. A subsequent explicit Play,
or Play after a saved full log for that plan/date, archives existing marks before
starting a fresh round. Archives are retained locally; no archive browser is added.

## Home precedence

For the authenticated owner and current local day:

1. A saved detailed completed-as-planned outcome or qualifying legacy log wins.
   Legacy 100% means a workout was logged, not independently verified set adherence.
2. Existing valid policy-1 detailed partial progress retains its saved fraction.
3. Applicable local marks show `checked / prescribed sets marked` and that fraction.
4. Otherwise existing honest empty/ambiguous/unavailable statuses remain.

Percentages are never added. Local marks never contribute to weekly consistency,
monthly history indicators, calories, history rows, finalization or streak credit.
All marks checked does not save a workout. The existing explicit completion action
still works with any checklist count; pending/failed saves do not become history.
No timer or repository save behavior was changed.

## Backend handoff: Genesis and Yoni

No endpoint, migration or deployment is required for these local marks. They do not
synchronize across devices. Any future synchronization needs an approved ownership,
plan-version, session/round identity, conflict and retention contract. Checklist
booleans must not be converted into fabricated repetitions, weights, timed
performance, detailed outcomes or reward eligibility. Existing backend history and
the Stage 1A/1B detailed contract remain separate and unchanged.

Review images under `build/workout21-review` are ignored artifacts. The partial
Home image is an isolated widget fixture with fake repositories, because the real
Android test account already has a qualifying saved workout today. Real-account
history was preserved during review.
