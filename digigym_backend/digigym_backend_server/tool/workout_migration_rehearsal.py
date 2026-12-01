"""Rehearse Workout 2.0 only in a new disposable PostgreSQL cluster.

PG_BIN must name installed initdb/pg_ctl/psql binaries. No project connection
configuration, credentials, backups, or existing runtime directories are read.
"""
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile

BASELINE = '20261120104325245'
MIGRATION = '20261120215031054-workout-2-foundation'
OWNER = '00000000-0000-4000-8000-000000000120'


def main():
    pg = Path(os.environ['PG_BIN'])
    migrations = Path(__file__).resolve().parents[1] / 'migrations'

    def run(args, *, input=None, success=True):
        result = subprocess.run([str(x) for x in args], input=input, text=True, capture_output=True)
        if success and result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout.strip() if success else result

    # Keep Unix socket paths below macOS's short sockaddr_un limit.
    with tempfile.TemporaryDirectory(prefix='dgw-migration-', dir='/private/tmp') as temporary:
        root = Path(temporary)
        data, sockets = root / 'data', root / 'socket'
        sockets.mkdir()
        with socket.socket() as sock:
            sock.bind(('127.0.0.1', 0))
            port = sock.getsockname()[1]
        run([pg/'initdb', '-D', data, '-U', 'postgres', '-A', 'trust', '--no-locale', '--encoding=UTF8'])
        run([pg/'pg_ctl', '-D', data, '-l', root/'postgres.log', '-o', f'-p {port} -k {sockets} -h 127.0.0.1', '-w', 'start'])
        try:
            def sql(query, db='postgres', success=True):
                return run([pg/'psql', '-X', '-qAt', '-v', 'ON_ERROR_STOP=1', '-h', '127.0.0.1', '-p', port, '-U', 'postgres', '-d', db], input=query, success=success)
            def snapshot(db, table, columns='*'):
                return json.loads(sql(f"SELECT coalesce(json_agg(row_to_json(r)), '[]') FROM (SELECT {columns} FROM {table} ORDER BY id) r", db))
            def seed(db):
                sql(f'''
INSERT INTO serverpod_auth_core_user(id,"createdAt","scopeNames",blocked) VALUES ('{OWNER}','2026-11-19 12:00:00','["user"]',false);
INSERT INTO serverpod_auth_core_profile("authUserId","userName","fullName",email) VALUES ('{OWNER}','synthetic','Synthetic User','workout@example.test');
INSERT INTO digigym_user("authUserId",name,age,height,weight,"fitnessLevel","fitnessGoal","workoutTime","dietaryPreference","bodyType") VALUES ('{OWNER}','Synthetic',28,178,75,'intermediate','buildMuscle',30,'No Preference','Average');
INSERT INTO completed_workout("authUserId","workoutName","durationMinutes",details,"completedAt") VALUES
 ('{OWNER}','Legacy array',30,'[{{"name":"Squat","sets":"2 x 10"}}]','2026-11-19 12:00:00'),
 ('{OWNER}','Legacy v1',20,'{{"version":1,"sessionId":"legacy","caloriesBurned":123.5,"activeMilliseconds":5000,"plannedSeconds":1200,"exercises":[]}}','2026-11-19 13:00:00');
INSERT INTO workout_schedule("authUserId","workoutDays") VALUES ('{OWNER}','[1,3,5]');
INSERT INTO workout_streak("authUserId","currentStreak","lastCompletedDate") VALUES ('{OWNER}',3,'2026-11-19');
INSERT INTO food_entry("authUserId",name,calories,"consumedAt") VALUES ('{OWNER}','Legacy food',200,'2026-11-19 12:00:00');
INSERT INTO meal_plan("authUserId",name,"createdAt","updatedAt") VALUES ('{OWNER}','Preserved plan',now(),now());
INSERT INTO meal_plan_item("planId","dayOfWeek","mealCategory",name,portion) SELECT id,1,'Lunch','Synthetic serving','{{"quantity":1,"unit":"serving","referenceQuantity":1,"referenceUnit":"serving","referenceCalories":200}}' FROM meal_plan;
''', db)
            tables = ['serverpod_auth_core_user','serverpod_auth_core_profile','digigym_user','workout_schedule','workout_streak','food_entry','meal_plan','meal_plan_item']
            old_columns='id,"authUserId","workoutName","durationMinutes",details,"completedAt"'
            baseline = (migrations/BASELINE/'definition.sql').read_text()
            migration = (migrations/MIGRATION/'migration.sql').read_text()
            latest = (migrations/MIGRATION/'definition.sql').read_text()
            sql(baseline)
            seed('postgres')
            before={t:snapshot('postgres',t) for t in tables}
            legacy=snapshot('postgres','completed_workout',old_columns)
            sql(migration)
            assert {t:snapshot('postgres',t) for t in tables} == before
            assert snapshot('postgres','completed_workout',old_columns) == legacy
            assert sql('SELECT count(*) FROM completed_workout WHERE "clientSessionId" IS NULL AND outcome IS NULL AND "recordedCompletion" IS NULL AND "activityEligible" IS NULL') == '2'
            # The old endpoint's insert shape remains valid after the upgrade.
            next_id=sql(f'''INSERT INTO completed_workout("authUserId","workoutName","durationMinutes",details,"completedAt") VALUES ('{OWNER}','Legacy after upgrade',0,'[]',now()) RETURNING id''')
            assert int(next_id) > max(row['id'] for row in legacy)
            assert sql('SELECT count(*) FROM workout_exercise_record') == '0'
            assert sql('SELECT count(*) FROM workout_set_record') == '0'
            assert sql('SELECT count(*) FROM workout_finalization_key') == '0'
            sql('CREATE DATABASE workout_fresh')
            sql(latest,'workout_fresh')
            seed('workout_fresh')
            assert sql("SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('workout_exercise_record','workout_set_record','workout_finalization_key')",'workout_fresh') == '3'
            # Inject failure into an in-memory copy, never the generated SQL file.
            sql('CREATE DATABASE workout_migration_rollback')
            sql(baseline,'workout_migration_rollback')
            seed('workout_migration_rollback')
            failed=sql(migration.replace('COMMIT;', 'SELECT 1/0;\nCOMMIT;'), 'workout_migration_rollback', success=False)
            assert failed.returncode != 0
            assert sql("SELECT count(*) FROM information_schema.columns WHERE table_name='completed_workout' AND column_name='clientSessionId'",'workout_migration_rollback') == '0'
            assert snapshot('workout_migration_rollback','completed_workout',old_columns) == legacy
            assert sql("SELECT count(*) FROM information_schema.tables WHERE table_name='workout_exercise_record'",'workout_migration_rollback') == '0'
            print(json.dumps({'syntheticOnly':True,'realDatabaseAccessed':False,'baseline':BASELINE,'migration':MIGRATION,'freshInstall':'passed','upgrade':'passed','migrationRollback':'passed','preservedTables':tables+['completed_workout'],'legacyWorkoutsPreserved':len(legacy),'legacyNewFieldsRemainNull':True,'legacyInsertAfterUpgrade':'passed','newTablesEmptyOnUpgrade':True},indent=2))
        finally:
            run([pg/'pg_ctl','-D',data,'-m','fast','-w','stop'])


if __name__ == '__main__':
    main()
