-- Bootstrap/administrator; disposable migrated local database only.
-- Requires synthetic /source-files/utt_identifier_fixture.geojson.
\set ON_ERROR_STOP on
BEGIN;
DO $$BEGIN
  IF current_database() !~ '^utt_(identifier_|migration_test)' THEN
    RAISE EXCEPTION 'Use a disposable utt_identifier_* or utt_migration_test* database.';
  END IF;
END$$;
CREATE SCHEMA identifier_fixture;
DO $$BEGIN
  ASSERT mirror.object_base('berlin_alkis','alkis:land')='berlin_alkis_alkis_land';
  ASSERT octet_length(mirror.object_base('stadtstruktur','ua_stadtstruktur:sehr_langer_layer_name_mit_vielen_lesbaren_woertern'))<=48;
  ASSERT mirror.object_base('stadtstruktur','ua_stadtstruktur:sehr_langer_layer_name_mit_vielen_lesbaren_woertern')=
    mirror.object_base('stadtstruktur','ua_stadtstruktur:sehr_langer_layer_name_mit_vielen_lesbaren_woertern');
END$$;

CREATE SERVER identifier_vectors FOREIGN DATA WRAPPER ogr_fdw OPTIONS
  (datasource '/source-files/utt_identifier_fixture.geojson',format 'GeoJSON',updateable 'false');
CREATE FOREIGN TABLE identifier_fixture.identifier_features_source (
  fid bigint,geom public.geometry(Point,4326),id text,
  source_fid bigint OPTIONS (column_name 'fid'),
  row_id integer,import_id integer,utt_txn text,utt_key text
) SERVER identifier_vectors OPTIONS (layer 'utt_identifier_fixture');
SELECT mirror.register_foreign_layer('identifier_vectors','utt_identifier_fixture',
  'identifier_fixture.identifier_features_source'::regclass,'file',
  '/source-files/utt_identifier_fixture.geojson','identifier_features');
DO $$BEGIN
  ASSERT (SELECT fid=7 AND source_fid=987654321 AND source_row_id=99
    AND source_import_id=88 AND source_utt_txn='published range' AND source_utt_key='published key'
    FROM mirror.identifier_features_source);
END$$;
UPDATE mirror.registry SET stable_key=ARRAY['id'] WHERE source_name='identifier_vectors';
SELECT mirror.store_layer('identifier_vectors','utt_identifier_fixture',review=>true);
DO $$BEGIN
  ASSERT (SELECT status='staged' AND cardinality(validation_errors)=0 FROM mirror.import
    WHERE registry_row_id=(SELECT row_id FROM mirror.registry WHERE source_name='identifier_vectors'));
END$$;
SELECT mirror.accept_layer('identifier_vectors','utt_identifier_fixture');
DO $$BEGIN
  ASSERT (SELECT count(*)=1 FROM mirror.identifier_features);
  ASSERT (SELECT source_fid=987654321 AND source_row_id=99 FROM mirror.identifier_features);
  ASSERT EXISTS(SELECT FROM mirror.source_columns c JOIN mirror.registry r ON r.row_id=c.registry_row_id
    WHERE r.source_name='identifier_vectors' AND column_name='source_fid' AND source_column_name='fid');
  ASSERT EXISTS(SELECT FROM mirror.source_columns c JOIN mirror.registry r ON r.row_id=c.registry_row_id
    WHERE r.source_name='identifier_vectors' AND column_name='source_row_id' AND source_column_name='row_id');
  ASSERT EXISTS(SELECT FROM mirror.source_columns c JOIN mirror.registry r ON r.row_id=c.registry_row_id
    WHERE r.source_name='identifier_vectors' AND column_name='fid' AND source_column_name IS NULL);
  BEGIN
    UPDATE mirror.registry SET table_base='changed' WHERE source_name='identifier_vectors';
    RAISE EXCEPTION 'Physical name update unexpectedly succeeded';
  EXCEPTION WHEN raise_exception OR duplicate_table THEN
    IF SQLERRM NOT LIKE 'Registry identities and physical%' THEN RAISE; END IF;
  END;
END$$;
SELECT mirror.store_layer('identifier_vectors','utt_identifier_fixture');
DO $$BEGIN
  ASSERT (SELECT count(DISTINCT structure_version)=1 FROM mirror.import
    WHERE registry_row_id=(SELECT row_id FROM mirror.registry WHERE source_name='identifier_vectors'));
  ASSERT (SELECT count(*)=1 FROM mirror.identifier_features_stored);
END$$;

-- The existing registry reserves future relations, even before the first import.
CREATE FOREIGN TABLE identifier_fixture.conflicting_source (fid bigint,id text)
  SERVER identifier_vectors OPTIONS(layer 'other_layer');
DO $$BEGIN
  BEGIN
    PERFORM mirror.register_foreign_layer('identifier_vectors','other_layer',
      'identifier_fixture.conflicting_source'::regclass,'file',
      '/source-files/utt_identifier_fixture.geojson','identifier_features_stored');
    RAISE EXCEPTION 'Overlapping family unexpectedly succeeded';
  EXCEPTION WHEN raise_exception OR duplicate_table THEN
    IF SQLERRM NOT LIKE 'Physical object family%' THEN RAISE; END IF;
  END;
  ASSERT to_regclass('identifier_fixture.conflicting_source') IS NOT NULL;
END$$;

-- A physical alias must not steal an existing source column's name.
CREATE FOREIGN TABLE identifier_fixture.ambiguous_source (fid bigint,row_id integer,source_row_id integer)
  SERVER identifier_vectors OPTIONS(layer 'ambiguous');
DO $$BEGIN
  BEGIN
    PERFORM mirror.register_foreign_layer('identifier_vectors','ambiguous',
      'identifier_fixture.ambiguous_source'::regclass,'file',
      '/source-files/utt_identifier_fixture.geojson','identifier_ambiguous');
    RAISE EXCEPTION 'Ambiguous column alias unexpectedly succeeded';
  EXCEPTION WHEN raise_exception OR duplicate_table THEN
    IF SQLERRM NOT LIKE 'Reserved column%' THEN RAISE; END IF;
  END;
END$$;

-- Native column_name does not override ogr_fdw's integer-fid special case.
CREATE FOREIGN TABLE identifier_fixture.misleading_fid_source (fid bigint OPTIONS(column_name 'fid'))
  SERVER identifier_vectors OPTIONS(layer 'misleading');
DO $$BEGIN
  BEGIN
    PERFORM mirror.register_foreign_layer('identifier_vectors','misleading',
      'identifier_fixture.misleading_fid_source'::regclass,'file',
      '/source-files/utt_identifier_fixture.geojson','identifier_misleading');
    RAISE EXCEPTION 'Misleading fid mapping unexpectedly succeeded';
  EXCEPTION WHEN raise_exception OR duplicate_table THEN
    IF SQLERRM NOT LIKE 'Integer fid is reserved%' THEN RAISE; END IF;
  END;
END$$;

-- The normal file API still uses upstream discovery, with atomic rollback on a
-- duplicate fid; the overload can exclude a prepared layer from that DDL path.
DO $$BEGIN
  BEGIN
    PERFORM mirror.register_file_source('identifier_default_failure','/source-files/utt_identifier_fixture.geojson');
    RAISE EXCEPTION 'Duplicate-column discovery unexpectedly succeeded';
  EXCEPTION WHEN duplicate_column THEN NULL;
  END;
  ASSERT NOT EXISTS(SELECT FROM pg_foreign_server WHERE srvname='identifier_default_failure');
  ASSERT NOT EXISTS(SELECT FROM mirror.registry WHERE source_name='identifier_default_failure');
END$$;
CREATE SERVER identifier_file FOREIGN DATA WRAPPER ogr_fdw OPTIONS
  (datasource '/source-files/utt_identifier_fixture.geojson',format 'GeoJSON',updateable 'false');
CREATE FOREIGN TABLE identifier_fixture.identifier_file_features_source (
  fid bigint,geom public.geometry(Point,4326),id text,
  source_fid bigint OPTIONS(column_name 'fid'),row_id integer,import_id integer,utt_txn text,utt_key text
) SERVER identifier_file OPTIONS(layer 'utt_identifier_fixture');
SELECT * FROM mirror.register_file_source('identifier_file','/source-files/utt_identifier_fixture.geojson',
  'GeoJSON',NULL,ARRAY['identifier_fixture.identifier_file_features_source'::regclass]);
DO $$BEGIN
  ASSERT EXISTS(SELECT FROM mirror.registry WHERE source_name='identifier_file'
    AND layer_name='utt_identifier_fixture' AND table_base='identifier_file_features'
    AND extent IS NOT NULL);
  ASSERT (SELECT source_fid=987654321 AND source_row_id=99 FROM mirror.identifier_file_features_source);
END$$;

-- Different long original layer names can shorten to the same physical candidate.
-- These are catalogue-only adapters: no source data is read for registration.
CREATE FOREIGN TABLE identifier_fixture.long_one_source (fid bigint)
  SERVER identifier_vectors OPTIONS(layer 'example:extremely_long_original_layer_name_with_identical_prefix_one');
CREATE FOREIGN TABLE identifier_fixture.long_two_source (fid bigint)
  SERVER identifier_vectors OPTIONS(layer 'example:extremely_long_original_layer_name_with_identical_prefix_two');
SELECT mirror.register_foreign_layer('identifier_vectors',
  'example:extremely_long_original_layer_name_with_identical_prefix_one',
  'identifier_fixture.long_one_source'::regclass,'file','/source-files/utt_identifier_fixture.geojson');
DO $$BEGIN
  BEGIN
    PERFORM mirror.register_foreign_layer('identifier_vectors',
      'example:extremely_long_original_layer_name_with_identical_prefix_two',
      'identifier_fixture.long_two_source'::regclass,'file','/source-files/utt_identifier_fixture.geojson');
    RAISE EXCEPTION 'Shortened-name collision unexpectedly succeeded';
  EXCEPTION WHEN raise_exception OR duplicate_table THEN
    IF SQLERRM NOT LIKE 'Physical object family%' THEN RAISE; END IF;
  END;
END$$;
SELECT mirror.register_foreign_layer('identifier_vectors',
  'example:extremely_long_original_layer_name_with_identical_prefix_two',
  'identifier_fixture.long_two_source'::regclass,'file','/source-files/utt_identifier_fixture.geojson','identifier_other_layer');

-- A possibly truncated upstream name must not be mistaken for its full original.
DO $$DECLARE long_name text:=repeat('sourceword_',6); BEGIN
  EXECUTE format('CREATE FOREIGN TABLE identifier_fixture.long_column_source (%I text) SERVER identifier_vectors OPTIONS(layer %L)',
    long_name,'long_column_layer');
  BEGIN
    PERFORM mirror.register_foreign_layer('identifier_vectors','long_column_layer',
      'identifier_fixture.long_column_source'::regclass,'file','/source-files/utt_identifier_fixture.geojson','identifier_long_column');
    RAISE EXCEPTION 'Potentially truncated column unexpectedly accepted';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'Column % is near the identifier byte limit%' THEN RAISE; END IF;
  END;
  EXECUTE format('ALTER FOREIGN TABLE identifier_fixture.long_column_source ALTER COLUMN %I OPTIONS (ADD column_name %L)',long_name,long_name||'original_suffix');
  EXECUTE format('ALTER FOREIGN TABLE identifier_fixture.long_column_source RENAME COLUMN %I TO published_long_name',long_name);
END$$;
SELECT mirror.register_foreign_layer('identifier_vectors','long_column_layer',
  'identifier_fixture.long_column_source'::regclass,'file','/source-files/utt_identifier_fixture.geojson','identifier_long_column');
ROLLBACK;
