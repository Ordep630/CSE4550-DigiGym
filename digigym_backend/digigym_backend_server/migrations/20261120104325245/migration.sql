BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "food_entry" ADD COLUMN "proteinGrams" double precision;
ALTER TABLE "food_entry" ADD COLUMN "carbohydrateGrams" double precision;
ALTER TABLE "food_entry" ADD COLUMN "fatGrams" double precision;
ALTER TABLE "food_entry" ADD COLUMN "portion" json;
ALTER TABLE "food_entry" ADD COLUMN "mealCategory" text;
ALTER TABLE "food_entry" ADD COLUMN "requestId" text;
CREATE UNIQUE INDEX "food_entry_owner_request_idx" ON "food_entry" USING btree ("authUserId", "requestId");
CREATE INDEX "food_entry_owner_consumed_idx" ON "food_entry" USING btree ("authUserId", "consumedAt");
--
-- ACTION CREATE TABLE
--
CREATE TABLE "meal_plan" (
    "id" bigserial PRIMARY KEY,
    "authUserId" uuid NOT NULL,
    "name" text NOT NULL,
    "createdAt" timestamp without time zone NOT NULL,
    "updatedAt" timestamp without time zone NOT NULL
);

-- Indexes
CREATE INDEX "meal_plan_owner_idx" ON "meal_plan" USING btree ("authUserId");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "meal_plan_item" (
    "id" bigserial PRIMARY KEY,
    "planId" bigint NOT NULL,
    "dayOfWeek" bigint NOT NULL,
    "mealCategory" text NOT NULL,
    "name" text NOT NULL,
    "portion" json NOT NULL
);

-- Indexes
CREATE INDEX "meal_plan_item_plan_day_idx" ON "meal_plan_item" USING btree ("planId", "dayOfWeek");

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "meal_plan"
    ADD CONSTRAINT "meal_plan_fk_0"
    FOREIGN KEY("authUserId")
    REFERENCES "serverpod_auth_core_user"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "meal_plan_item"
    ADD CONSTRAINT "meal_plan_item_fk_0"
    FOREIGN KEY("planId")
    REFERENCES "meal_plan"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR digigym_backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('digigym_backend', '20261120104325245', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261120104325245', "timestamp" = now();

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
