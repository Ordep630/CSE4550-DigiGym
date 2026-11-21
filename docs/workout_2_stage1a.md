# Workout 2.0 Stage 1A: activity records and safe finalization

This is a backend foundation. The current Flutter controller, Workout interface,
schedules, and offline repository still use their legacy paths. There is no new
reward system or live-database deployment in this change.

## Records and ownership

`CompletedWorkout` remains the only history parent. All added metadata is nullable:
`clientSessionId`, `activeMilliseconds`, `plannedSeconds`, `outcome`,
`completionPolicyVersion`, `planProvenance`, `startedAt`, `endedAt`,
`completionLocalDay`, `completionUtcOffsetMinutes`, `prescribedWorkUnits`,
`completedPrescribedWorkUnits`, `recordedCompletion`, `activityEligible`,
`planCompletionEligible`, `planCalorieEstimate`, and `estimateMethod`.
Existing IDs and authenticated-owner relationships are unchanged.

`WorkoutExerciseRecord` freezes the submitted prescription under that history row:
client occurrence UUID, optional stable catalogue key, name, zero-based order,
strength/timed/cardio/unstructured kind, original/additional flag, planned count,
repetition/duration/distance targets, rest seconds, load kind, and optional equipment.
Unknown catalogue identities remain unknown. There is no editable competing plan
or history collection.

`WorkoutSetRecord` references the parent workout and exercise. It contains a
client UUID, order within the exercise, work/warm-up type, optional one-based
prescribed slot, actual reps/duration/distance, optional weight and kg/lb unit,
completion instant, optional notes, and optional 0–10 effort rating.

The server-only `WorkoutFinalizationKey` holds owner/session identity, a SHA-256
request fingerprint, and a typed receipt. It is a minimal retry tombstone, not a
second history. History deletion cascades all exercises/sets; the acknowledgement
survives so a retry cannot recreate deleted history. A receipt confirms a past
save, while `getWorkoutActivity` establishes current presence. Account deletion
cascades the receipt through the existing auth relationship.

## API and idempotency

Three authenticated additions to `workoutHistory`:

- `finalizeWorkout(WorkoutFinalizationRequest request)` → stable receipt.
- `getFinalizationReceipt(UuidValue clientSessionId)` → owned receipt or null.
- `getWorkoutActivity(int historyId)` → owned parent and typed activity or null.

Requests contain the session UUID, name, start/end instants, active milliseconds,
optional planned seconds, captured end-local day/UTC offset, exercise snapshots,
set records, and optional plan calorie estimate. They contain no owner, outcome,
completion percentage, or eligibility override. Exercise occurrence UUIDs are
distinct from optional stable catalogue keys. Additional exercises explicitly use
`originalPrescription: false` with no original target/count. Exercise ordering is
contiguous from zero; per-exercise set ordering is unique and may contain gaps.

Finalization locks the existing authenticated AuthUser row under PostgreSQL READ
COMMITTED, checks the retry key, validates the request, and inserts history,
children, and the receipt key in one transaction. The row lock serializes first
writes; database unique indexes independently protect owner/session identity,
exercise identity/order, set identity/order, and prescribed slots. Foreign keys
enforce parent existence and cascade deletion. Request validation binds each set
to an exercise in this submitted workout.

All recognized immutable fields are fingerprinted, including notes and estimates.
UTC-equivalent timestamps and array permutations with unchanged explicit ordering
fields canonicalize identically. Identical retries return the original history
ID and server receipt instant. Conflicting retries raise the typed
`WorkoutFinalizationException(code: 'conflict')`; invalid new payloads raise
`invalid`. There is no overwrite-on-conflict or client-only suppression.

The new path records submitted end time as `CompletedWorkout.completedAt`, and
server receipt time as `receipt.finalizedAt`. The local day must match the end
instant plus the captured UTC offset, including DST. Neither timezone/location
nor plan provenance is independently verified. `planProvenance` is always
`clientSubmitted`; a future trusted plan ID/signature can extend this contract.

## Policy 1 and lifecycle boundaries

Started/in-progress/paused lifecycle states and pending/unconfirmed persistence
states belong to the recoverable local draft in Stage 1B. Discard removes an
unsaved local draft and creates no completion. Finalization is terminal: the same
UUID cannot later be resumed or changed into a different outcome.

For structured strength, a unique original prescribed work-set slot earns one
unit when the actual valid set meets the target repetitions, if specified.
Eight qualifying slots out of twelve = 66.7%. Under-target logs are retained and
count as activity but do not fulfill the original slot. Missing/skipped work does
not disappear from the denominator. Warm-ups and extras have null prescribed
slots and cannot inflate completion or replace original work.

Timed/cardio intervals earn capped recorded/target duration or distance credit;
when both targets exist, the lesser fraction applies. Session progress averages
credit across original prescribed units. Fully fulfilled unit counts stay integers.
An original unstructured exercise, including strength without prescribed count,
or an empty original plan makes overall percentage unknown. Known structured
unit counts can still be retained alongside unknown overall progress.

Outcomes are `endedWithoutActivity` (empty/warm-up-only), `partiallyCompleted`,
`completedAsPlanned`, and `activityRecorded` (activity without an overall target).
Partial and empty sessions remain saveable. Activity eligibility requires at least
one valid work record; planned-completion eligibility requires full original
recorded completion. There is no elapsed-time threshold used as proof of exercise.
Manual strength logs with zero active-timer milliseconds can still be valid.

The server validates a submitted original snapshot; it cannot establish whether
that was the plan Flutter displayed at start or whether physical exercise occurred.
Stage 1B must freeze and preserve the original draft, occurrence UUIDs, and targets
through modifications, recovery, and finalization.

Resource/consistency bounds: 100 exercises, 1000 set records, one million UTF-8 JSON
bytes, 200-character names, 120-character keys/equipment, 2000-character set notes,
1–100 planned sets per exercise, 1–10,000 reps, up to seven days of session/planned/
set duration, up to 10,000,000 metres, 0–2000 kg or 4409.25 lb, 0–10 effort, and up
to 24 hours prescribed rest. Values must be finite. Weight needs its unit and an
external/assisted load kind; bodyweight sets can omit load. Active time cannot
exceed the session interval by more than one second. Set instants and durations
must fit the session. Start year must be 2000 or later; end may be at most five
minutes ahead of the server. UTC offset is bounded to ±14 hours. These are input
bounds, not judgments about legitimate physical performance.

## Legacy history and calorie compatibility

Existing `completeWorkout`, history-list, and deletion signatures remain unchanged.
Old calls leave all new fields null and create no synthetic detail rows. There is
no backfill of sets, outcomes, percentages, or eligibility.

New history summaries preserve the version-1 JSON shape, including session/time/
exercise fields. Legacy arrays and v1 rows remain unchanged, and Flutter's existing
`WorkoutRecordDetails` decoder is untouched. New generated clients tolerate absent
nullable fields on old rows. Older readers can still read the summary but cannot
show actual detailed performance or honest outcomes; Stage 1B must consume the
typed records/outcome before enabling the new workflow.

Existing saved `caloriesBurned` values and the current calorie algorithm are
unchanged. New finalization stores its optional plan estimate explicitly as
`planCalorieEstimate`, labelled `clientPlanEstimateUnverified`. Its v1
`caloriesBurned` value is null, so partial work does not receive the full plan
estimate through the old burned-calorie aggregate. No measured/activity-aware
energy estimate is introduced.

## Reward/streak boundary and required rollout

Stage 1A issues **no new streak, XP, PR, or achievement rewards**. Eligibility is
written exclusively by validated finalization. Legacy saves or
`recordCompletion(localDay)` cannot create or modify that eligibility.

The legacy day counter and earned streaks are preserved. Its existing direct-call
loophole remains on that compatibility path; this counter must never be used as
Workout 2.0 eligibility or proof. Before enabling new rewards, coordinate client/
server cutover: consume validated receipts with unique owner/session/reward-policy
keys and transactional award updates, introduce receipt-based streak writes,
gate/retire unverified writes for the new policy, and explicitly carry forward
earned legacy streak baselines. Do not enable rewards that can also be obtained
through the legacy counter. No partially enforced new reward system is deployed.

## Migration and validation

Migration: `20261120215031054-workout-2-foundation`, generated with Serverpod 4.0.2.
It adds nullable metadata and three tables with unique indexes and cascading FKs.
No earlier migration is rewritten. The CLI required `--force` only for its warning
about adding a unique index to the existing parent: every legacy session column
starts null, and PostgreSQL distinct-null semantics preserve those rows. The
synthetic upgrade explicitly verifies multiple old owner/null combinations.

No live migration or deployment is authorized. The existing development database
has not been migrated by this task. Matching server/client deployment and the
actual outstanding migration chain need a separately approved rollout.

Integration tests use a newly created temporary server directory, synthetic
passwords, temporary embedded PostgreSQL cluster and per-group database. They do
not load private project passwords or use existing runtime directories. Wrapping
test rollbacks are disabled so concurrent calls and committed retries use real
transactions. A test-only database trigger injects a middle-child failure.

`tool/workout_migration_rehearsal.py` creates/stops its own temporary cluster. It
checks fresh install, upgrade from Meals schema `20261120104325245`, unchanged
synthetic auth users/SDK profiles/fitness profiles/history/schedules/streaks/food/
meal plans, unchanged old JSON/calorie snapshots, null new legacy fields, old
insertion compatibility, and migration rollback after an in-memory fault injection.
It never edits generated SQL.

```sh
# From digigym_backend/digigym_backend_server, with installed PostgreSQL binaries.
PG_BIN=/path/to/postgresql/bin python3 tool/workout_migration_rehearsal.py
dart test test/unit/workout_finalization_rules_test.dart \
  test/unit/streak_calculator_test.dart test/integration/workout_finalization_test.dart
```

Stage 1B still needs typed local drafts, persistent UUIDs, data-source/production
adapter integration, immutable pending uploads, retry/receipt reconciliation,
local corrections before finalization, typed history/outcome rendering and
captured local-day/offset handling. Rest notifications, foreground services,
active-screen redesign, PRs, and rewards remain outside this stage.
