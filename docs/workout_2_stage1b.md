# Workout 2.0 Stage 1B — recoverable logging and finalization

## Scope and rollout

Baseline: `b1ecefd47d137912e4e092e84403dab8d0de53f9` on
`isaac/team-integration`. This stage extends the existing
`WorkoutSessionController`; it does not replace it or change any screen.

The current Android Workout UI still uses `start`, `markCompleted`, the legacy
history save endpoint, version-1 `WorkoutRecordDetails`, and its existing streak
behavior. Detailed sessions are explicit opt-in through `startDetailedSession`.
`ServerpodDigiGymDataSource(detailedWorkoutsEnabled: false)` is the default.
No application composition root enables it in this change. This prevents the
current real-account workflow from calling an undeployed endpoint.

Before enabling detailed sessions, deploy Stage 1A's matching server and additive
migration `20261120215031054-workout-2-foundation` through a separately approved
rollout. Stage 1B itself needs no schema migration and changes no wire model or
endpoint signature. No development database was used for this stage.

## Controller contract

- `startDetailedSession`: accepts the original typed Stage 1A exercise snapshot,
  an optional planned duration and a labelled plan calorie estimate; creates a
  stable RFC UUID. The future UI must translate its actual prescription into this
  contract, including the appropriate strength/timed/cardio kind and load kind.
- `selectExercise`, `advanceExercise`: persist the current selection without
  claiming activity. Skipping an exercise does not remove it from the original
  denominator.
- `addAdditionalExercise`: accepts only additional, non-original exercises. The
  original prescription cannot be edited through these methods or their getters.
- `recordSet`: requires a stable UI `eventId` for one logical completion action;
  takes actual repetitions, duration/distance, optional weight plus unit, set
  type, timestamp, notes and effort. Each accepted event receives a stable UUID.
  Suggested/pre-filled values are never recorded automatically.
- `correctSet`: replaces actual values, retaining set UUID/order and original slot.
  Switching a set to warm-up removes its prescribed-slot claim. Values omitted
  from a correction are cleared; callers must submit the complete actual values.
- `undoSet`: removes a specific set idempotently. Its event tombstone remains, so
  delayed duplicate events cannot recreate it. A deliberate replacement uses a
  new UI event ID. Set ordering counters are retained across Undo and restart.
- `pauseDetailed`, `resumeDetailed`: await durable checkpointing. Existing sync
  `pause`/`resume` dispatch to these for detailed sessions, but the new UI should
  await the explicit methods and display failures.
- `finishDetailed` / `finish`, `retryFinalization` / `checkSave`: freeze, submit or
  reconcile detailed sessions. Concurrent Finish/retry calls are coalesced.
- `retryStorage`, `discard`, `prepareLogout`: retain their existing role and gain
  detailed-session handling. Logout refuses to drop an unpersisted local action.

`recordedSets`, `exercisePrescriptions`, `currentExerciseId`, `clientSessionId`,
`recordedProgress`, `recordedOutcome`, `finalizationReceipt`,
`pendingFinalizationJson`, `remoteSaveState`, `draftPersistenceState` and
`detailedError` expose state for the upcoming UI. DTO getters return copies.
An acknowledged set ID or `true` means the local write succeeded. Failed writes
return null/false, preserve the last durable visible state and retain the failed
candidate in memory for `retryStorage`. Invalid user input throws before writing.
A device killed while storage is failing can recover only the last successful
write; an unacknowledged action is never presented as safely saved.

## Durable draft

The existing secure key-value store and account key are reused:
`digigym.workout.session.v1.<accountId>`. A new envelope has `draftVersion: 2`,
`mode: detailed` and an explicit owner. It contains the typed activity snapshot,
original and additional exercise records, actual sets, active exercise UUID,
monotonic elapsed checkpoint, lifecycle phase, event ledger, next set orders,
remote-save state, exact pending JSON and optional server receipt.

Version 2 deliberately has no top-level version-1 history `details`. Older apps
must fail safely and retain this draft instead of mis-saving it through the
legacy endpoint. Existing version-1 drafts still decode through the old path.
A mismatched owner, malformed snapshot or inconsistent pending request remains
in storage with recovery disabled; it is never cleared or converted to legacy.

One queue serializes detailed edits, lifecycle changes, periodic checkpoints,
Finish/retry and discard. A candidate is written before publishing a defensive
copy. This prevents stale asynchronous writes and mutable DTO aliases from
replacing newer data or exposing an unpersisted receipt. A failed candidate
blocks later edits until retry or explicit discard. Successful discard is
serialized after earlier writes, so queued checkpoints cannot resurrect it.

Recovery restores a running draft paused at its last successful elapsed
checkpoint. It restores exercise selection, reps, weight, all UUIDs, event
receipts and prescription data. It adds no elapsed time for a terminated process.
Pending saves recover unconfirmed and do not automatically contact a server.
Wall-clock timestamps and local completion date/offset are captured separately
from monotonic active time. Stage 1A's validation bounds still apply, including a
seven-day maximum session interval and the need for a sensible device clock.

## Shared completion policy and outcomes

The pure `digigym_workout` package holds the Stage 1A policy and validation, with
typed record projections from both generated protocols. The server retains its
canonical digest and typed-error adapter. The client and server use the same
prescription/actual validation and progress calculation; the server remains the
save authority. This is self-reported activity, not proof of physical exercise
or independently verified original plan provenance.

Only unique, original prescribed work slots affect completion. Warm-ups and
extra/additional work cannot increase the denominator's credit. Strength slots
need the target repetitions; timed/cardio targets support proportional duration
or distance credit. Eight qualifying slots out of twelve yield 66.7%. Skipping
or adding alternatives does not shorten the original plan. Unstructured activity
has no invented percentage. Work metrics, loads/units, timestamp ranges, duplicate
slots/IDs and numeric bounds follow Stage 1A.

The local preview distinguishes `endedWithoutActivity`, `partiallyCompleted`,
`completedAsPlanned` and `activityRecorded`. Saved outcome/eligibility comes from
a validated server receipt. Legacy history has no fabricated detailed outcome.
The original plan calorie estimate remains explicitly unverified; detailed saves
do not label the full estimate as actual calories burned.

## Pending-save and retry state machine

Lifecycle phase, local persistence status, remote save state and recorded outcome
are separate. The detailed save flow is:

1. Capture the final active time and local-day information; validate the activity.
2. Encode one immutable request with existing session, exercise and set UUIDs.
3. Persist the exact pending JSON before any remote call.
4. Persist submitting state; query `getFinalizationReceipt(clientSessionId)`.
5. Submit the exact decoded frozen request through `finalizeWorkout(request)`.
6. Validate the receipt identity, policy version, progress and outcome; persist it
   locally before exposing confirmed saved state.
7. Read `getWorkoutActivity(historyId)` for owner-scoped history enrichment.
   A failed enrichment does not invalidate the receipt. Deleted rows are not
   reconstructed from a receipt.

A receipt lookup alone has no payload digest. Even if it finds a session UUID,
the controller replays the exact immutable request to obtain the original
receipt **or** the server's immutable-payload conflict. Accepting a UUID-only
lookup as proof of matching payload would hide conflicts. The Stage 1A database
constraints and transaction provide the final duplicate/concurrency protection.

Timeouts, network failures and lost responses retain the same pending bytes.
No IDs, timestamps, estimates, completion date or sets are rebuilt on retry.
A response lost after commit is reconciled through lookup plus identical replay,
without another history insertion. A restart during saving follows the same
flow. Conflicts and server rejections preserve the draft and expose recoverable
state; they never silently rewrite an immutable request. If server confirmation
succeeds but its local write fails, retrying storage can confirm the cached
receipt; after process restart, the pending request reconciles it again.

Explicit discard removes a local draft, not remote history. A future UI must
explain that an unconfirmed request may already have committed and offer an
appropriate recovery/export path for conflicts before asking to discard.

## Repository and compatibility boundaries

`DetailedWorkoutDataSource` is an optional capability beside the unchanged legacy
`DigiGymDataSource`. Its three methods are implemented by the production adapter
through the existing injected `DigiGymApi`; no shared widget uses the global
Serverpod client. The adapter is disabled until explicitly enabled against a
matching deployed backend.

The offline repository has no detailed capability and does not fall back to a
network source. Its existing timer, seeded history, save/reset and legacy path
remain local. A later demo set-logging implementation can add this capability
without changing the legacy interface. This change does not enable detailed
logging in the actual Android or demo UI.

Detailed finalization never invokes legacy `recordCompletion`. Stage 1A
eligibility is not a reward award. Existing earned streaks and legacy behavior
remain unchanged. A coordinated client/server cutover is still required to close
the legacy endpoint's eligibility loophole and apply receipt-backed rewards
exactly once. No XP, achievements, new reward tables or automatic double credit
are introduced here.

## Validation

Focused controller/contract tests use injected wall/monotonic clocks, UUIDs,
storage and repositories. They exercise work/warm-up/extra/timed records,
correction/Undo and duplicate events, invalid metrics, partial/full/empty/open
outcomes, original-plan retention, durable ordering, storage failure, account
isolation, interrupted recovery, discard, exact retries, timeout/late commit,
concurrent Finish, immutable conflict, pending restart, receipt-write failure,
production adapter gating/routing, legacy saves and offline demo isolation.

The existing pure backend policy suite checks parity after policy extraction.
No database-backed test or migration is needed: there is no endpoint, transaction,
wire-model or schema change. Stage 1A's prior disposable-database fresh/upgrade/
rollback evidence remains applicable. No development server/database, iOS/Duo
validation, visual suite or physical-device installation is used in Stage 1B.

### Final results

- 62 focused Flutter controller, contract and legacy/demo tests passed; no skips
  or failures. The new detailed-session file contributes 40 of these tests.
- 43 existing pure backend workout-policy tests passed after extraction.
- Flutter app plus focused test analysis, generated client analysis and focused
  server/shared-policy analysis passed with no issues.
- Formatting verification passed for all nine changed/new Dart source files.
- Stage 1A wire definitions, generated bindings, endpoint/service implementation
  and migrations are unchanged. No regeneration is necessary for this stage.
- No emulator, iOS/Duo, visual or database-backed suite was run. Endpoint adapter
  tests use injected fakes; no new live-endpoint claim is made.
- Work remains uncommitted and unstaged, with 9 tracked modifications and 6 new
  files (15 files total) on `isaac/team-integration`.

### Exact changed-file inventory

All paths below are within
`/Users/isaac/Desktop/CSE4550-DigiGym-team-integration`:

1. `lib/services/workout_session_controller.dart`
2. `lib/models/workout_session_draft.dart`
3. `lib/services/workout_submission.dart`
4. `lib/services/digigym_data_source.dart`
5. `lib/services/serverpod_digigym_data_source.dart`
6. `lib/services/digigym_api.dart`
7. `digigym_backend/digigym_workout/lib/digigym_workout.dart`
8. `digigym_backend/digigym_workout/pubspec.yaml`
9. `digigym_backend/digigym_backend_server/lib/src/workout/workout_finalization_rules.dart`
10. `digigym_backend/digigym_backend_server/pubspec.yaml`
11. `digigym_backend/pubspec.yaml`
12. `pubspec.yaml`
13. `pubspec.lock`
14. `test/workout_detailed_session_test.dart`
15. `docs/workout_2_stage1b.md`

Stage 1C/UI work still needs explicit typed plan mapping, actual set-entry controls,
stable per-action event identities, awaited persistence feedback, correction/Undo,
pending recovery/conflict presentation and honest outcome labels. Detailed demo
repository support, deployment enablement and receipt-backed reward cutover are
separate follow-ups. There is no new notification/foreground-service behavior.
