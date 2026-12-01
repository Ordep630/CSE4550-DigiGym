"""Fresh/upgrade checks in a newly created disposable PostgreSQL cluster only.

Set PG_BIN to a directory containing initdb, pg_ctl and psql. No existing data
directory, password file, account or running backend is used by this tool.
"""
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile


def main():
    pg = Path(os.environ["PG_BIN"])
    server = Path(__file__).resolve().parents[1]
    migrations = server / "migrations"
    latest = "20261120104325245"
    uid = "00000000-0000-4000-8000-000000000120"

    def run(args):
        result = subprocess.run([str(arg) for arg in args], capture_output=True, text=True)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout.strip()

    with tempfile.TemporaryDirectory(prefix="dgm2-migration-", dir="/tmp") as temporary:
        root = Path(temporary)
        data, sockets = root / "data", root / "run"
        sockets.mkdir()
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        run([pg / "initdb", "-D", data, "-U", "postgres", "-A", "trust", "--no-locale", "--encoding=UTF8"])
        run([pg / "pg_ctl", "-D", data, "-l", root / "postgres.log", "-o", f"-p {port} -k {sockets} -h 127.0.0.1", "-w", "start"])
        try:
            def sql(command=None, file=None, database="postgres"):
                args = [pg / "psql", "-X", "-qAt", "-v", "ON_ERROR_STOP=1", "-h", "127.0.0.1", "-p", str(port), "-U", "postgres", "-d", database]
                return run(args + (["-f", file] if file else ["-c", command]))

            sql(file=migrations / "20261111003833247" / "definition.sql")
            sql(f"""
                INSERT INTO serverpod_auth_core_user(id,"createdAt","scopeNames",blocked)
                VALUES ('{uid}', '2026-11-19 12:00:00', '["user"]', false);
                INSERT INTO serverpod_auth_core_profile("authUserId","userName","fullName",email)
                VALUES ('{uid}','migration-user','Synthetic Migration User','migration@example.test');
                INSERT INTO digigym_user("authUserId",name,age,height,weight,"fitnessLevel","fitnessGoal","workoutTime","dietaryPreference","bodyType")
                VALUES ('{uid}','Synthetic Migration User',28,178,75,'intermediate','buildMuscle',30,'No Preference','Average');
                INSERT INTO completed_workout("authUserId","workoutName","durationMinutes",details,"completedAt")
                VALUES ('{uid}','Preserved workout',30,'[]','2026-11-19 12:00:00');
                INSERT INTO workout_schedule("authUserId","workoutDays") VALUES ('{uid}','[1,3,5]');
                INSERT INTO workout_streak("authUserId","currentStreak","lastCompletedDate") VALUES ('{uid}',3,'2026-11-19');
            """)
            tables = ["serverpod_auth_core_user", "serverpod_auth_core_profile", "digigym_user", "completed_workout", "workout_schedule", "workout_streak"]

            def snapshot(table):
                return json.loads(sql(f'SELECT coalesce(json_agg(row_to_json(t)),\'[]\') FROM (SELECT * FROM "{table}" ORDER BY id) t'))

            before = {table: snapshot(table) for table in tables}
            sql(file=migrations / "20261119193954432" / "migration.sql")
            sql(f"""INSERT INTO food_entry("authUserId",name,calories,"consumedAt") VALUES
                ('{uid}','Legacy breakfast',235,'2026-03-08 07:59:59'),
                ('{uid}','Legacy snack',140,'2026-11-01 09:30:00');""")
            legacy_columns = 'id,"authUserId",name,calories,"consumedAt"'
            def food_snapshot():
                return json.loads(sql(f"SELECT json_agg(row_to_json(t)) FROM (SELECT {legacy_columns} FROM food_entry ORDER BY id) t"))
            legacy = food_snapshot()
            sql(file=migrations / latest / "migration.sql")
            assert {table: snapshot(table) for table in tables} == before
            assert food_snapshot() == legacy
            assert sql('SELECT count(*) FROM food_entry WHERE "proteinGrams" IS NULL AND "carbohydrateGrams" IS NULL AND "fatGrams" IS NULL AND portion IS NULL AND "mealCategory" IS NULL AND "requestId" IS NULL') == "2"
            next_id = sql(f"INSERT INTO food_entry(\"authUserId\",name,calories,\"consumedAt\") VALUES ('{uid}','New legacy call',50,now()) RETURNING id")
            assert int(next_id) > max(row["id"] for row in legacy)

            sql("CREATE DATABASE nutrition_fresh_install")
            sql(file=migrations / latest / "definition.sql", database="nutrition_fresh_install")
            assert sql("SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('food_entry','meal_plan','meal_plan_item')", database="nutrition_fresh_install") == "3"
            print(json.dumps({"syntheticOnly": True, "freshInstall": "passed", "upgradeChain": ["20261111003833247", "20261119193954432", latest],
                "preservedTables": tables, "legacyEntriesPreserved": 2, "unknownMacrosRemainNull": True,
                "legacyInsertAfterUpgrade": "passed", "realDatabaseAccessed": False}, indent=2))
        finally:
            run([pg / "pg_ctl", "-D", data, "-m", "fast", "-w", "stop"])


if __name__ == "__main__":
    main()
