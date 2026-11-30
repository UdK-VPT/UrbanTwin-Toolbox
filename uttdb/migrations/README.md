# UTT database migrations

These workstation entry points run pinned [dbmate 2.38.2](https://github.com/amacneil/dbmate/releases/tag/v2.38.2)
against an explicitly selected PostgreSQL database. They are independent of Docker;
neither the tooling nor its cache is copied into the UTTDB image. Database startup
does not run migrations.

From this directory, copy `.env.example` to `.env`, edit the database URL and
password, then run the wrapper:

```powershell
Copy-Item .env.example .env
# Edit .env with your connection and password.
.\dbmate.cmd status
.\dbmate.cmd migrate
```

```sh
cp .env.example .env
# Edit .env with your connection and password.
bash dbmate.sh status
bash dbmate.sh migrate
```

Configure [.env.example](.env.example)'s two active settings in your private `.env`:

```dotenv
DATABASE_URL=postgresql://postgres@localhost:5432/uttdb?sslmode=disable
PGPASSWORD='your-database-password'
```

Use `uttdb:5432` inside the devcontainer, or your exposed hostname/port from a
workstation. The template also includes a remote TLS example. Keep `.env` out of
Git; the repository ignore rules already cover it. Do not overwrite an existing
configured `.env` when updating the repository.

The wrappers always prefer **`uttdb/migrations/.env`**. If it is missing, they use
**root `.env` and print a warning** identifying that fallback. They select one file,
without merging them; an incomplete local file does not fall back to root settings.
If neither file exists, connection commands stop and explain how to create the
local file. `--version`, `--help` and `new` do not require a connection file.
Dbmate reads the selected file natively; it is never executed as shell code.
Existing process environment variables still take precedence over file entries.
Paths are resolved relative to the wrapper, independently of your working directory.

Bash requires `curl` and either `sha256sum` or `shasum`. It supports Linux amd64,
arm64, 386 and armv7, and macOS amd64/arm64. Windows requires PowerShell 5.1 or later
and an x64 process/OS. Upstream does not publish a native Windows ARM64 binary.
No package manager or language runtime is needed by the migration wrappers.

From the migrations directory on Windows, use `.\dbmate.cmd --version`,
`.\dbmate.cmd status` or `.\dbmate.cmd migrate`. This works from PowerShell or
Command Prompt. The small `.cmd` launcher calls `dbmate.ps1` with `RemoteSigned`
for that process only, without changing the saved execution policy. Organization
Group Policy still takes precedence. Direct `.ps1` invocation remains available
when the PowerShell session already permits local scripts.

`dbmate.version` pins the release; `checksums.sha256` pins the official GitHub release
asset SHA256 digests. Change them together when deliberately upgrading dbmate.
The wrappers download into temporary files, verify before installation and verify
cached executables on every invocation. `.bin/<version>/<platform>/<architecture>/`
is ignored by Git. A checksum failure stops execution; remove the affected cached
binary to download it again. The first invocation requires HTTPS access to GitHub.

The SQL directory is fixed to `sql/` and history to `utt_pkg.schema_migrations`.
Automatic schema dumps are disabled. Strict ordering and missing-file checks are
mandatory; a PostgreSQL advisory lock serializes migrations with a 30-second wait.
Supported commands are `migrate`, `status` (`--exit-code` or `--quiet`), `rollback`,
`new NAME`, `--version` and `--help`; `migrate`/`rollback` accept `--verbose`.
Configuration override flags and database creation/deletion commands are excluded.

## Who fills the migration history?

The adoption baseline only adds history metadata: `applied_at` records insertion
time automatically, and nullable `from_tag`/`to_tag` record an explicitly supplied
release transition. It does not install or verify UTT. Release migrations set
`utt.migration_from_tag` and `utt.migration_to_tag` with `SET LOCAL` in their up block;
the history defaults consume these values before the transaction commits. The
baseline records `NULL` to `v0.1.0`; untagged development migrations leave the tags NULL.

Dbmate inserts only `version`. **PostgreSQL fills the other columns**, using the
defaults installed by the baseline:

| Column | Supplied by |
|---|---|
| `version` | Dbmate, from the migration filename's timestamp prefix. |
| `applied_at` | PostgreSQL's `clock_timestamp()` default when the history row is inserted. |
| `from_tag`, `to_tag` | PostgreSQL defaults reading the migration's transaction-local `SET LOCAL` values; NULL when absent/empty. |

These extra columns are a small UTT customization, not built-in dbmate metadata.
The Bash, PowerShell and CMD wrappers do not insert or update history rows, timestamps
or tags. They only configure and invoke dbmate. The migration SQL and PostgreSQL
defaults handle the metadata in the same transaction as dbmate's history insert.

The [User Guide](../../docs/user-guide.md#database-baseline-and-upgrades) explains
connections, baseline adoption, upgrades and release consolidation. The
[Architecture](../../docs/architecture.md#database-migration-history) describes
the boundary between initialization, migration history and research data.

## Integration checks

`tests/` is development-only. Run the checks during development and release
validation, then remove this directory before squash-merging into `main`.

Tests require Python 3, PostgreSQL 18 clients (`psql` and `pg_dump`), a populated wrapper cache, and a disposable database
initialized from tagged `v0.1.0` with upstream schemas and extensions present. Its
name must start with `utt_migration_test` and it must have no migration history.
Use a login with inherited `utt_admin` privileges or the bootstrap login.
The suite adds accepted source history and project fixtures to that database;
discard the entire test database afterward. It never resets a research database.

Supply its connection using `DATABASE_URL`, preferably with the password separately
in `PGPASSWORD` or a PostgreSQL password file, then run from the repository root:

```sh
python3 uttdb/migrations/tests/test_workflow.py
```

On Windows use `python` instead. The suite selects the native wrapper and tests
baseline recording, data and structure preservation, repeat runs,
history ownership/timestamps/release tags, strict ordering, missing files, atomic failure, cache corruption,
duplicate identifiers and refusal to roll back the adoption baseline. It copies
tooling into a temporary directory, so test migrations never enter `sql/` here.
