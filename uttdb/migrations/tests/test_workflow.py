"""Integration checks: Python + psql + the wrapper; disposable tagged database only.

Set DATABASE_URL to an initialized database named utt_migration_test*, using its
bootstrap login. The database must not have a migration history yet. The tests
leave fixture data and migration history in this disposable database.
"""
import os
import platform
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class Workflow(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not os.environ.get('DATABASE_URL'):
            raise RuntimeError('Set DATABASE_URL to a disposable initialized utt_migration_test* database.')
        cls.env = os.environ.copy()
        cls.env['PGCONNECT_TIMEOUT'] = '10'
        cls.env['PGOPTIONS'] = '-c statement_timeout=30000 -c lock_timeout=5000'
        name = cls.sql('SELECT current_database();').stdout.strip()
        if not name.startswith('utt_migration_test'):
            raise RuntimeError('Refusing tests: database name must start with utt_migration_test.')
        if cls.sql("SELECT to_regclass('utt_pkg.schema_migrations') IS NULL;").stdout.strip() != 't':
            raise RuntimeError('Use an initialized disposable database with no migration history.')
        cls.temporary = tempfile.TemporaryDirectory(prefix='utt migrations ')
        cls.addClassCleanup(cls.temporary.cleanup)
        cls.root = Path(cls.temporary.name) / 'repository' / 'uttdb' / 'migrations'
        shutil.copytree(ROOT, cls.root, ignore=shutil.ignore_patterns('tests', '__pycache__', '.env'))
        # This suite tests dbmate adoption/ordering, independently of later UTT fixes.
        for migration in (cls.root / 'sql').glob('*.sql'):
            if migration.name != '20261111000000_baseline_v0-1-0.sql':
                migration.unlink()
        (cls.root / '.env').write_text('# Test connection supplied through environment variables.\n', encoding='utf-8')
        if os.name == 'nt':
            cls.wrapper = [str(cls.root / 'dbmate.cmd')]
        else:
            cls.wrapper = ['bash', str(cls.root / 'dbmate.sh')]
    @classmethod
    def sql(cls, statement, check=True):
        return subprocess.run(['psql', '--dbname', cls.env['DATABASE_URL'], '-X', '-w', '-At', '-v', 'ON_ERROR_STOP=1'],
                              input=statement, text=True, capture_output=True, env=cls.env, check=check)

    def wrapper_run(self, *args, success=True, env=None):
        result = subprocess.run(self.wrapper + list(args), cwd=self.temporary.name,
                                env=env or self.env, text=True, capture_output=True,
                                shell=(os.name == 'nt'))
        if success:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def test_03_baseline_preserves_data_and_project_objects(self):
        self.sql("""
            CREATE SCHEMA migration_project_fixture;
            CREATE TABLE migration_project_fixture.results(id integer PRIMARY KEY, value text);
            INSERT INTO migration_project_fixture.results VALUES(1,'keep this research result');
            CREATE TABLE mirror.migration_fixture_features_source(id integer, value text);
            INSERT INTO mirror.migration_fixture_features_source VALUES(1,'accepted value');
            INSERT INTO mirror.registry(source_name,layer_name,source_type,source_url,table_base,stable_key)
              VALUES('migration_fixture','features','file','/source-files/test','migration_fixture_features',ARRAY['id']);
            SELECT mirror.store_layer('migration_fixture','features');
        """)
        dump_command = ['pg_dump', '--dbname', self.env['DATABASE_URL'], '--schema-only',
                        '--exclude-table=utt_pkg.schema_migrations', '--restrict-key=UttMigrationTest']
        before = subprocess.run(dump_command, env=self.env, text=True, capture_output=True, check=True).stdout
        administrator_env = self.env.copy()
        administrator_env['PGOPTIONS'] += ' -c role=utt_admin'
        self.wrapper_run('migrate', env=administrator_env)
        recorded_at = self.sql('SELECT applied_at FROM utt_pkg.schema_migrations;').stdout.strip()
        self.wrapper_run('migrate')
        self.wrapper_run('status', '--exit-code')
        after = subprocess.run(dump_command, env=self.env, text=True, capture_output=True, check=True).stdout
        self.assertEqual(before, after, 'Baseline adoption changed existing database structures or privileges.')
        self.assertEqual(self.sql('SELECT version FROM utt_pkg.schema_migrations;').stdout.strip(), '20261111000000')
        self.assertTrue(recorded_at)
        self.assertEqual(self.sql('SELECT applied_at FROM utt_pkg.schema_migrations;').stdout.strip(), recorded_at)
        self.assertEqual(self.sql("SELECT from_tag IS NULL,to_tag FROM utt_pkg.schema_migrations;").stdout.strip(), 't|v0.1.0')
        self.assertEqual(self.sql("SELECT obj_description('utt_pkg.schema_migrations'::regclass) IS NOT NULL;").stdout.strip(), 't')
        self.assertEqual(self.sql('SELECT value FROM migration_project_fixture.results;').stdout.strip(), 'keep this research result')
        self.assertEqual(self.sql('SELECT value FROM mirror.migration_fixture_features;').stdout.strip(), 'accepted value')
        self.assertEqual(self.sql("SELECT status FROM mirror.import WHERE registry_row_id=(SELECT row_id FROM mirror.registry WHERE source_name='migration_fixture');").stdout.strip(), 'accepted')
        self.assertEqual(self.sql("SELECT pg_get_userbyid(relowner),has_table_privilege('utt_developer',oid,'SELECT'),has_table_privilege('utt_developer',oid,'UPDATE') FROM pg_class WHERE oid='utt_pkg.schema_migrations'::regclass;").stdout.strip(), 'utt_admin|t|f')
        self.wrapper_run('rollback', success=False)
        self.assertEqual(self.sql('SELECT count(*) FROM utt_pkg.schema_migrations;').stdout.strip(), '1')

    def test_04_ordering_and_missing_history(self):
        path = self.root / 'sql' / '20261110000000_dev_out_of_order.sql'
        path.write_text('-- migrate:up\nSELECT 1;\n-- migrate:down\nSELECT 1;\n', encoding='utf-8')
        try:
            result = self.wrapper_run('migrate', success=False)
            self.assertIn('out of order', result.stderr)
        finally:
            path.unlink()
        self.sql("INSERT INTO utt_pkg.schema_migrations(version) VALUES('20261112000000');")
        try:
            self.wrapper_run('status', success=False)
            self.wrapper_run('migrate', success=False)
        finally:
            self.sql("DELETE FROM utt_pkg.schema_migrations WHERE version='20261112000000';")

    def test_05_failed_migration_is_atomic(self):
        path = self.root / 'sql' / '20261112000000_dev_failure_fixture.sql'
        path.write_text('-- migrate:up\nCREATE TABLE migration_project_fixture.must_roll_back(id int);\nSELECT 1/0;\n-- migrate:down\nDROP TABLE migration_project_fixture.must_roll_back;\n', encoding='utf-8')
        try:
            self.wrapper_run('migrate', success=False)
            self.assertEqual(self.sql("SELECT to_regclass('migration_project_fixture.must_roll_back') IS NULL;").stdout.strip(), 't')
            self.assertEqual(self.sql('SELECT count(*) FROM utt_pkg.schema_migrations;').stdout.strip(), '1')
        finally:
            path.unlink()

    def test_06_cache_corruption_and_filename_checks(self):
        self.wrapper_run('--version')
        # A shared checkout may cache binaries for Windows and Linux together.
        system = {'Windows': 'windows', 'Linux': 'linux', 'Darwin': 'macos'}[platform.system()]
        machine = (self.env.get('PROCESSOR_ARCHITEW6432') or platform.machine()).lower()
        architecture = {'x86_64': 'amd64', 'amd64': 'amd64', 'aarch64': 'arm64',
                        'arm64': 'arm64', 'i386': '386', 'i686': '386', 'armv7l': 'arm'}[machine]
        version = (self.root / 'dbmate.version').read_text().strip()
        binaries = [p for p in (self.root / '.bin' / version / system / architecture).glob('dbmate-*') if p.is_file()]
        self.assertTrue(binaries, 'Run the wrapper once to populate its cache.')
        for binary in binaries:
            original = binary.read_bytes()
            replacement = binary.with_suffix('.replacement')
            mode = binary.stat().st_mode
            try:
                replacement.write_bytes(original + b'corrupt')
                replacement.chmod(mode)
                replacement.replace(binary)
                self.wrapper_run('--version', success=False)
            finally:
                replacement.write_bytes(original)
                replacement.chmod(mode)
                replacement.replace(binary)
        path = self.root / 'sql' / '20261111000000_dev_duplicate.sql'
        path.write_text('-- migrate:up\nSELECT 1;\n-- migrate:down\nSELECT 1;\n', encoding='utf-8')
        try:
            self.wrapper_run('status', success=False)
        finally:
            path.unlink()
        self.wrapper_run('migrate', '--strict=false', success=False)
        self.wrapper_run('drop', success=False)
        self.assertFalse((self.root / 'schema.sql').exists())

    def test_07_release_tags_and_development_defaults(self):
        path = self.root / 'sql' / '20261112000000_update_v0-1-0_to_v0-1-1.sql'
        path.write_text("-- migrate:up\nSET LOCAL utt.migration_from_tag='v0.1.0';\nSET LOCAL utt.migration_to_tag='v0.1.1';\n-- migrate:down\nSELECT 1;\n", encoding='utf-8')
        development_path = self.root / 'sql' / '20261113000000_dev_metadata_fixture.sql'
        development_path.write_text('-- migrate:up\nSELECT 1;\n-- migrate:down\nSELECT 1;\n', encoding='utf-8')
        try:
            # Both files run on the same dbmate connection, in separate transactions.
            self.wrapper_run('migrate')
            self.assertEqual(self.sql("SELECT applied_at IS NOT NULL,from_tag,to_tag FROM utt_pkg.schema_migrations WHERE version='20261112000000';").stdout.strip(), 't|v0.1.0|v0.1.1')
            self.assertEqual(self.sql("SELECT applied_at IS NOT NULL,from_tag IS NULL,to_tag IS NULL FROM utt_pkg.schema_migrations WHERE version='20261113000000';").stdout.strip(), 't|t|t')
            self.wrapper_run('rollback')
            self.wrapper_run('rollback')
        finally:
            path.unlink()
            development_path.unlink()

    def test_08_local_env_and_warned_root_fallback(self):
        local_env = self.root / '.env'
        root_env = self.root.parents[1] / '.env'
        caller_env = Path(self.temporary.name) / '.env'
        wrong_connection = 'DATABASE_URL=postgresql://127.0.0.1:1/unused\n'
        caller_env.write_text(wrong_connection, encoding='utf-8')
        password = self.env.get('PGPASSWORD', '').replace('\\', '\\\\').replace("'", "\\'")
        configured = ("UTT_TEST_URL='" + self.env['DATABASE_URL'] + "'\n"
                      'DATABASE_URL=${UTT_TEST_URL}\n'
                      "PGPASSWORD='" + password + "'\n"
                      'DBMATE_MIGRATIONS_DIR=/wrong/migration/directory\n'
                      'DBMATE_STRICT=false\n')
        from_file = self.env.copy()
        from_file.pop('DATABASE_URL', None)
        from_file.pop('PGPASSWORD', None)
        try:
            local_env.write_text(configured, encoding='utf-8')
            root_env.write_text(wrong_connection, encoding='utf-8')
            result = self.wrapper_run('status', '--exit-code', env=from_file)
            self.assertNotIn('WARNING', result.stderr)
            local_env.write_text(wrong_connection, encoding='utf-8')
            self.wrapper_run('status', '--exit-code')  # Process overrides still win.
            root_env.write_text(configured, encoding='utf-8')
            result = self.wrapper_run('status', env=from_file, success=False)
            self.assertNotIn('using repository-root .env', result.stderr)
            local_env.unlink()
            result = self.wrapper_run('status', '--exit-code', env=from_file)
            self.assertIn('WARNING', result.stderr)
            self.assertIn('using repository-root .env', result.stderr)
            root_env.unlink()
            result = self.wrapper_run('status', success=False)
            self.assertIn('No connection file', result.stderr)
        finally:
            local_env.write_text('# Test connection supplied through environment variables.\n', encoding='utf-8')
            root_env.unlink(missing_ok=True)
            caller_env.unlink(missing_ok=True)


if __name__ == '__main__':
    unittest.main(verbosity=2)
