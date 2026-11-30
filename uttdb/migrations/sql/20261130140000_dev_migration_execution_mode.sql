-- Existing databases may already have adopted the baseline and identifier fix.
-- migrate:up
ALTER TABLE utt_pkg.schema_migrations
  ADD COLUMN execution_mode text NOT NULL DEFAULT 'migration'
    CHECK (execution_mode IN ('init', 'migration'));
COMMENT ON TABLE utt_pkg.schema_migrations IS 'UTT implementation history. Fresh initialization records incorporated changes as init; dbmate records incremental execution as migration. Not automatic schema verification. Developers read only.';
COMMENT ON COLUMN utt_pkg.schema_migrations.applied_at IS 'Time this history entry was recorded during initialization or migration, not when each incorporated change was originally developed. Rolls back with a failed transaction.';
COMMENT ON COLUMN utt_pkg.schema_migrations.execution_mode IS 'init: changes incorporated through canonical initialization SQL; migration: executed through dbmate. Default migration lets dbmate insert only version. Existing recorded migrations retain migration mode.';

-- migrate:down
ALTER TABLE utt_pkg.schema_migrations DROP COLUMN execution_mode;
COMMENT ON TABLE utt_pkg.schema_migrations IS 'Applied UTT migrations, maintained by dbmate. Baseline adoption requires administrator verification; it does not install UTT. Developers read only.';
COMMENT ON COLUMN utt_pkg.schema_migrations.applied_at IS 'Time dbmate recorded this migration, not the original database installation time. Rolls back with a failed migration.';
