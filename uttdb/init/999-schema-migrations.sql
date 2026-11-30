-- Final fresh-initialization step. Keep this explicit list synchronized with the
-- canonical implementation and consolidate development identifiers at release.
-- The 902 event policy supplies utt_admin ownership and developer SELECT only.
CREATE TABLE utt_pkg.schema_migrations (
  version varchar PRIMARY KEY,
  applied_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  from_tag text DEFAULT NULLIF(current_setting('utt.migration_from_tag', true), ''),
  to_tag text DEFAULT NULLIF(current_setting('utt.migration_to_tag', true), ''),
  execution_mode text NOT NULL DEFAULT 'migration'
    CHECK (execution_mode IN ('init', 'migration'))
);
COMMENT ON TABLE utt_pkg.schema_migrations IS 'UTT implementation history. Fresh initialization records incorporated changes as init; dbmate records incremental execution as migration. Not automatic schema verification. Developers read only.';
COMMENT ON COLUMN utt_pkg.schema_migrations.version IS 'Immutable migration timestamp identifier from the filename; not the time of application.';
COMMENT ON COLUMN utt_pkg.schema_migrations.applied_at IS 'Time this history entry was recorded during initialization or migration, not when each incorporated change was originally developed. Rolls back with a failed transaction.';
COMMENT ON COLUMN utt_pkg.schema_migrations.from_tag IS 'Starting Git release tag, explicitly supplied by the migration; NULL for the adoption baseline or untagged development changes.';
COMMENT ON COLUMN utt_pkg.schema_migrations.to_tag IS 'Resulting Git release tag, explicitly supplied by the migration; NULL for untagged development changes.';
COMMENT ON COLUMN utt_pkg.schema_migrations.execution_mode IS 'init: changes incorporated through canonical initialization SQL; migration: executed through dbmate. Default migration lets dbmate insert only version. Existing recorded migrations retain migration mode.';

INSERT INTO utt_pkg.schema_migrations (version, to_tag, execution_mode)
VALUES ('20261111000000', 'v0.1.0', 'init');
INSERT INTO utt_pkg.schema_migrations (version, execution_mode)
VALUES ('20261130130000', 'init');
INSERT INTO utt_pkg.schema_migrations (version, execution_mode)
VALUES ('20261130140000', 'init');
