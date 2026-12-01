BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "account_document" (
    "id" bigserial PRIMARY KEY,
    "authUserId" uuid NOT NULL,
    "namespace" text NOT NULL,
    "payload" text NOT NULL,
    "revision" bigint NOT NULL,
    "updatedAt" timestamp without time zone NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "account_document_owner_namespace_idx" ON "account_document" USING btree ("authUserId", "namespace");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "account_mutation" (
    "id" bigserial PRIMARY KEY,
    "authUserId" uuid NOT NULL,
    "namespace" text NOT NULL,
    "operationId" uuid NOT NULL,
    "expectedRevision" bigint NOT NULL,
    "digest" text NOT NULL,
    "revision" bigint NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "account_mutation_owner_operation_idx" ON "account_mutation" USING btree ("authUserId", "operationId");

--
-- ACTION ALTER TABLE
--
ALTER TABLE "meal_plan_item" ADD COLUMN "recipeSnapshot" text;
--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "account_document"
    ADD CONSTRAINT "account_document_fk_0"
    FOREIGN KEY("authUserId")
    REFERENCES "serverpod_auth_core_user"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "account_mutation"
    ADD CONSTRAINT "account_mutation_fk_0"
    FOREIGN KEY("authUserId")
    REFERENCES "serverpod_auth_core_user"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR digigym_backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('digigym_backend', '20261130160515930-account-persistence', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261130160515930-account-persistence', "timestamp" = now();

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
