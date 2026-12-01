BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "meal_plan" ADD COLUMN "requestId" text;
CREATE UNIQUE INDEX "meal_plan_owner_request_idx" ON "meal_plan" USING btree ("authUserId", "requestId");
--
-- ACTION ALTER TABLE
--
ALTER TABLE "meal_plan_item" ADD COLUMN "requestId" text;
CREATE UNIQUE INDEX "meal_plan_item_request_idx" ON "meal_plan_item" USING btree ("planId", "requestId");

--
-- MIGRATION VERSION FOR digigym_backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('digigym_backend', '20261130162711923-plan-request-identities', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261130162711923-plan-request-identities', "timestamp" = now();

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
