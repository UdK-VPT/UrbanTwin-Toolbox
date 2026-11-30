"""Compare canonical initialization with tagged upgrades on disposable local databases.

Run with ordinary libpq PG* credentials for host uttdb. UTT_TEST_TEMPLATE must be
an empty disposable tagged-v0.1.0 database with upstream schemas/extensions (including
pg_cron) installed. Four new utt_migration_test_paths_* databases are retained for
inspection; existing databases are never replaced. No live hosts are permitted.
"""
import difflib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]
MIGRATIONS = ROOT / 'uttdb/migrations'


def run(args, env, data=None):
    result = subprocess.run(args, input=data, env=env, text=True, capture_output=True)
    if result.returncode:
        raise RuntimeError(result.stdout + result.stderr)
    return result.stdout


def sql(env, statement):
    return run(['psql', '-X', '-w', '-At', '-v', 'ON_ERROR_STOP=1'], env, statement)


def wrapper(env, *args, directory=MIGRATIONS):
    command = [str(directory / 'dbmate.cmd')] if os.name == 'nt' else ['bash', str(directory / 'dbmate.sh')]
    return run(command + list(args), env)


def dump(env):
    return run(['pg_dump', '--schema-only', '--schema=mirror', '--schema=utt_pkg',
                '--schema=curation', '--exclude-table=mirror.workflow_preserved*',
                '--restrict-key=UttInstallationPaths'], env)


SEED = """
CREATE SCHEMA workflow_project;
CREATE TABLE workflow_project.results(id integer PRIMARY KEY, value text);
INSERT INTO workflow_project.results VALUES(1,'preserved project result');
GRANT SELECT ON workflow_project.results TO utt_developer;
CREATE TABLE mirror.workflow_preserved_source(id integer, value text);
INSERT INTO mirror.workflow_preserved_source VALUES(1,'first accepted value');
INSERT INTO mirror.registry(source_name,layer_name,source_type,source_url,table_base,stable_key)
VALUES('workflow','preserved','file','/source-files/test','workflow_preserved',ARRAY['id']);
SELECT mirror.store_layer('workflow','preserved');
UPDATE mirror.workflow_preserved_source SET value='second accepted value';
SELECT mirror.store_layer('workflow','preserved',true);
SELECT mirror.accept_layer('workflow','preserved');
"""
PRESERVATION = """
SELECT jsonb_build_object(
 'rows',(SELECT jsonb_agg(to_jsonb(t) ORDER BY row_id) FROM mirror.workflow_preserved_stored t),
 'imports',(SELECT jsonb_agg(to_jsonb(t) ORDER BY import_id) FROM mirror.import t),
 'registry',(SELECT jsonb_agg(to_jsonb(t) ORDER BY row_id) FROM mirror.registry t),
 'structures',(SELECT jsonb_agg(to_jsonb(t)-'source_column_name' ORDER BY structure_version,ordinal) FROM mirror.source_columns t),
 'project',(SELECT jsonb_agg(to_jsonb(t)) FROM workflow_project.results t),
 'project_acl',(SELECT relacl::text FROM pg_class WHERE oid='workflow_project.results'::regclass),
 'project_owner',(SELECT pg_get_userbyid(relowner) FROM pg_class WHERE oid='workflow_project.results'::regclass),
 'roles',(SELECT jsonb_agg(to_jsonb(r) ORDER BY rolname) FROM pg_roles r),
 'memberships',(SELECT jsonb_agg(to_jsonb(m) ORDER BY roleid,member,grantor) FROM pg_auth_members m));
"""


def main():
    env = os.environ.copy()
    if env.get('PGHOST') != 'uttdb' or env.get('PGPORT', '5432') != '5432' or env.get('DATABASE_URL'):
        raise RuntimeError('Use libpq credentials for local uttdb:5432 only; unset DATABASE_URL.')
    template = env.get('UTT_TEST_TEMPLATE', '')
    if not template or template == 'uttdb':
        raise RuntimeError('Set UTT_TEST_TEMPLATE to an empty disposable tagged reference, never uttdb.')
    expected = [p.name.split('_', 1)[0] for p in sorted((MIGRATIONS / 'sql').glob('*.sql'))]
    snapshots = {}
    for mode, prior in [('fresh', 0), ('upgrade', 0), ('baseline', 1), ('identifier', 2)]:
        name = 'utt_migration_test_paths_' + mode
        run(['createdb', '--template=' + template, name], env)
        db = dict(env, PGDATABASE=name)
        # Strip only UTT from the disposable clone; upstream schemas/extensions stay.
        sql(db, '''DROP EVENT TRIGGER utt_shared_privileges;
          DROP SCHEMA curation,mirror,utt_pkg CASCADE;
          DROP POLICY utt_admin_job_visibility ON cron.job;''')
        files = sorted((ROOT / 'uttdb/init').glob('*.sql'))
        for path in files:
            if mode == 'fresh':
                definition = path.read_text(encoding='utf-8')
            elif path.name == '999-schema-migrations.sql':
                continue
            else:
                definition = run(['git', '-C', str(ROOT), 'show', 'v0.1.0:uttdb/init/' + path.name], env)
            sql(db, definition)
            if mode == 'fresh' and path.name == '903-mirror-setup.sql':
                sql(db, """DO $$ BEGIN
                  ASSERT to_regnamespace('curation') IS NULL;
                  ASSERT (SELECT count(*)=19 FROM pg_proc WHERE pronamespace='mirror'::regnamespace);
                  ASSERT to_regprocedure('mirror.store_layer(text,text,boolean,text,text)') IS NOT NULL;
                END $$;""")
        before = None
        if mode != 'fresh':
            sql(db, SEED)
            before = sql(db, PRESERVATION)
        db['DATABASE_URL'] = 'postgresql://uttdb:5432/' + name + '?sslmode=disable'
        recorded = None
        if prior:
            with tempfile.TemporaryDirectory(prefix='utt prior migrations ') as directory:
                copied = Path(directory) / 'migrations'
                shutil.copytree(MIGRATIONS, copied, ignore=shutil.ignore_patterns('tests', '.env'))
                (copied / '.env').write_text('# libpq credentials and URL supplied by test\n')
                for path in sorted((copied / 'sql').glob('*.sql'))[prior:]:
                    path.unlink()
                wrapper(db, 'migrate', directory=copied)
            recorded = sql(db, 'SELECT version,applied_at,from_tag,to_tag FROM utt_pkg.schema_migrations ORDER BY version;')
        wrapper(db, 'migrate')
        status = wrapper(db, 'status', '--exit-code')
        if before is not None:
            assert sql(db, PRESERVATION) == before, 'Research/history/permissions changed: ' + mode
        if recorded:
            prefix = ','.join("'" + v + "'" for v in expected[:prior])
            assert sql(db, 'SELECT version,applied_at,from_tag,to_tag FROM utt_pkg.schema_migrations WHERE version IN (' + prefix + ') ORDER BY version;') == recorded
        rows = sql(db, 'SELECT version,execution_mode FROM utt_pkg.schema_migrations ORDER BY version;').splitlines()
        execution = 'init' if mode == 'fresh' else 'migration'
        assert rows == [v + '|' + execution for v in expected], rows
        sql(db, """BEGIN;
          INSERT INTO utt_pkg.schema_migrations(version) VALUES('test_default');
          DO $$ BEGIN
            ASSERT (SELECT execution_mode='migration' FROM utt_pkg.schema_migrations WHERE version='test_default');
            BEGIN
              INSERT INTO utt_pkg.schema_migrations(version,execution_mode) VALUES('test_invalid','other');
              RAISE EXCEPTION 'Invalid execution mode was allowed';
            EXCEPTION WHEN check_violation THEN NULL;
            END;
          END $$;
          ROLLBACK;""")
        assert sql(db, "SELECT pg_get_userbyid(relowner),has_table_privilege('utt_developer',oid,'SELECT'),has_table_privilege('utt_developer',oid,'UPDATE') FROM pg_class WHERE oid='utt_pkg.schema_migrations'::regclass;").strip() == 'utt_admin|t|f'
        snapshots[mode] = dump(db)
        print(mode + ': history, status, ownership, privileges and preservation PASS', flush=True)
        for test in (['mirror.sql', 'mirror-geometries.sql', 'source-columns.sql', 'privileges.sql', 'curation-berlin.sql', 'spatial-relations.sql', 'mirror-files.sql', 'mirror-file-retirement.sql'] if mode == 'fresh' else ['privileges.sql']):
            if (ROOT / 'tests' / test).exists():
                run(['psql', '-X', '-w', '-v', 'ON_ERROR_STOP=1', '-f', str(ROOT / 'tests' / test)], db)
        run(['psql', '-X', '-w', '-v', 'ON_ERROR_STOP=1', '-f', str(MIGRATIONS / 'tests/identifiers.sql')], db)
        print(mode + ': applicable regression suites PASS', flush=True)
    for mode in ['upgrade', 'baseline', 'identifier']:
        if snapshots[mode] != snapshots['fresh']:
            difference = ''.join(difflib.unified_diff(snapshots['fresh'].splitlines(True), snapshots[mode].splitlines(True), fromfile='fresh', tofile=mode))
            raise AssertionError('Core definitions/ownership/privileges differ:\n' + difference)
    print('All four installation paths have identical core schema dumps (including comments, owners and grants).', flush=True)


if __name__ == '__main__':
    main()
