-- UTT v0.1.0 adoption marker, not an installation script.
-- Prerequisite: the administrator has verified this database against tagged v0.1.0.
-- This file neither installs UTT nor checks database compatibility.

-- migrate:up
-- Only enrich dbmate's history; the UTT v0.1.0 structures already exist.
ALTER TABLE utt_pkg.schema_migrations
  ADD COLUMN applied_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  ADD COLUMN from_tag text DEFAULT NULLIF(current_setting('utt.migration_from_tag', true), ''),
  ADD COLUMN to_tag text DEFAULT NULLIF(current_setting('utt.migration_to_tag', true), '');
-- Transaction-local values are consumed when dbmate inserts its history row.
SET LOCAL utt.migration_from_tag = '';
SET LOCAL utt.migration_to_tag = 'v0.1.0';

COMMENT ON TABLE utt_pkg.schema_migrations IS 'Applied UTT migrations, maintained by dbmate. Baseline adoption requires administrator verification; it does not install UTT. Developers read only.';
COMMENT ON COLUMN utt_pkg.schema_migrations.version IS 'Immutable migration timestamp identifier from the filename; not the time of application.';
COMMENT ON COLUMN utt_pkg.schema_migrations.applied_at IS 'Time dbmate recorded this migration, not the original database installation time. Rolls back with a failed migration.';
COMMENT ON COLUMN utt_pkg.schema_migrations.from_tag IS 'Starting Git release tag, explicitly supplied by the migration; NULL for the adoption baseline or untagged development changes.';
COMMENT ON COLUMN utt_pkg.schema_migrations.to_tag IS 'Resulting Git release tag, explicitly supplied by the migration; NULL for untagged development changes.';

-- migrate:down
DO $$
BEGIN
  RAISE EXCEPTION 'Baseline adoption cannot be rolled back; restore a backup or apply a reviewed forward migration.';
END;
$$;
