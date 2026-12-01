BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "completed_workout" ADD COLUMN "clientSessionId" uuid;
ALTER TABLE "completed_workout" ADD COLUMN "activeMilliseconds" bigint;
ALTER TABLE "completed_workout" ADD COLUMN "plannedSeconds" bigint;
ALTER TABLE "completed_workout" ADD COLUMN "outcome" text;
ALTER TABLE "completed_workout" ADD COLUMN "completionPolicyVersion" bigint;
ALTER TABLE "completed_workout" ADD COLUMN "planProvenance" text;
ALTER TABLE "completed_workout" ADD COLUMN "startedAt" timestamp without time zone;
ALTER TABLE "completed_workout" ADD COLUMN "endedAt" timestamp without time zone;
ALTER TABLE "completed_workout" ADD COLUMN "completionLocalDay" text;
ALTER TABLE "completed_workout" ADD COLUMN "completionUtcOffsetMinutes" bigint;
ALTER TABLE "completed_workout" ADD COLUMN "prescribedWorkUnits" bigint;
ALTER TABLE "completed_workout" ADD COLUMN "completedPrescribedWorkUnits" bigint;
ALTER TABLE "completed_workout" ADD COLUMN "recordedCompletion" double precision;
ALTER TABLE "completed_workout" ADD COLUMN "activityEligible" boolean;
ALTER TABLE "completed_workout" ADD COLUMN "planCompletionEligible" boolean;
ALTER TABLE "completed_workout" ADD COLUMN "planCalorieEstimate" double precision;
ALTER TABLE "completed_workout" ADD COLUMN "estimateMethod" text;
CREATE UNIQUE INDEX "completed_workout_owner_session_idx" ON "completed_workout" USING btree ("authUserId", "clientSessionId");
--
-- ACTION CREATE TABLE
--
CREATE TABLE "workout_exercise_record" (
    "id" bigserial PRIMARY KEY,
    "workoutId" bigint NOT NULL,
    "clientExerciseId" uuid NOT NULL,
    "exerciseKey" text,
    "name" text NOT NULL,
    "exerciseOrder" bigint NOT NULL,
    "kind" text NOT NULL,
    "originalPrescription" boolean NOT NULL,
    "plannedSetCount" bigint,
    "targetRepetitions" bigint,
    "targetDurationSeconds" bigint,
    "targetDistanceMeters" double precision,
    "restSeconds" bigint,
    "loadKind" text,
    "equipment" text
);

-- Indexes
CREATE UNIQUE INDEX "workout_exercise_identity_idx" ON "workout_exercise_record" USING btree ("workoutId", "clientExerciseId");
CREATE UNIQUE INDEX "workout_exercise_order_idx" ON "workout_exercise_record" USING btree ("workoutId", "exerciseOrder");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "workout_finalization_key" (
    "id" bigserial PRIMARY KEY,
    "authUserId" uuid NOT NULL,
    "clientSessionId" uuid NOT NULL,
    "requestDigest" text NOT NULL,
    "receipt" json NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "workout_finalization_owner_session_idx" ON "workout_finalization_key" USING btree ("authUserId", "clientSessionId");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "workout_set_record" (
    "id" bigserial PRIMARY KEY,
    "workoutId" bigint NOT NULL,
    "exerciseId" bigint NOT NULL,
    "clientSetId" uuid NOT NULL,
    "setOrder" bigint NOT NULL,
    "setType" text NOT NULL,
    "prescribedSlot" bigint,
    "repetitions" bigint,
    "durationSeconds" bigint,
    "distanceMeters" double precision,
    "weight" double precision,
    "weightUnit" text,
    "completedAt" timestamp without time zone NOT NULL,
    "notes" text,
    "effort" double precision
);

-- Indexes
CREATE UNIQUE INDEX "workout_set_identity_idx" ON "workout_set_record" USING btree ("workoutId", "clientSetId");
CREATE UNIQUE INDEX "workout_set_order_idx" ON "workout_set_record" USING btree ("exerciseId", "setOrder");
CREATE UNIQUE INDEX "workout_prescribed_slot_idx" ON "workout_set_record" USING btree ("exerciseId", "prescribedSlot");

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "workout_exercise_record"
    ADD CONSTRAINT "workout_exercise_record_fk_0"
    FOREIGN KEY("workoutId")
    REFERENCES "completed_workout"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "workout_finalization_key"
    ADD CONSTRAINT "workout_finalization_key_fk_0"
    FOREIGN KEY("authUserId")
    REFERENCES "serverpod_auth_core_user"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "workout_set_record"
    ADD CONSTRAINT "workout_set_record_fk_0"
    FOREIGN KEY("workoutId")
    REFERENCES "completed_workout"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;
ALTER TABLE ONLY "workout_set_record"
    ADD CONSTRAINT "workout_set_record_fk_1"
    FOREIGN KEY("exerciseId")
    REFERENCES "workout_exercise_record"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR digigym_backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('digigym_backend', '20261120215031054-workout-2-foundation', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261120215031054-workout-2-foundation', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_core
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_core', '20260824182354731', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182354731', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_idp
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_idp', '20260910193913364-string-rate-limit-keys', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260910193913364-string-rate-limit-keys', "timestamp" = now();


COMMIT;
