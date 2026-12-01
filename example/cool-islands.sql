-- CO2OL ISLANDS source workflow. Run as an individual utt_admin member.
-- WFS registration completed on the deployment on 2026-11-30 (239 layers).
-- Registration blocks below are reconstruction recipes; do not replay them there.
-- Apply this checkout's migrations before using the storage workflow.
-- Local capture tests use GDAL_HTTP_TIMEOUT=1800 on the WFS servers; allow long
-- client queries for large layers. Storage results below refer to local uttdb only.
-- Each step commits separately; run without an outer transaction.
-- After a failed step, run ROLLBACK; and retry only that step.

-- 1. Standard WFS registrations
-- -----------------------------
-- Entry 3 is covered by entry 1. Entry 9 uses its ALKIS land-use layer.
-- Entries 12 and 13 share one service, registered in the next section.

-- Entry 1: ALKIS Berlin - Gesamtdatensatz (ci-source-list-v13.md).
-- Register the service and discover its layers. Registration does not store
-- accepted feature history; configure stable keys before importing each layer.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'berlin_alkis', 'https://gdi.berlin.de/services/wfs/alkis'
  );
COMMIT;

-- Entry 2: ALKIS Berlin Gebäude (ci-source-list-v13.md).
-- The dedicated service advertises one layer, alkis_gebaeude:gebaeude.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'berlin_alkis_gebaeude', 'https://gdi.berlin.de/services/wfs/alkis_gebaeude'
  );
COMMIT;

-- Entry 4: Statistische Einheiten im INSPIRE-Datenmodell (RBS-Blöcke).
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'berlin_bloecke', 'https://gdi.berlin.de/services/wfs/su_blk'
  );
COMMIT;

-- Entry 5: Adressen Regionales Bezugssystem (RBS).
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'berlin_adressen', 'https://gdi.berlin.de/services/wfs/adressen_rbs'
  );
COMMIT;

-- Entry 7: Stadtstruktur (Umweltatlas).
-- Requires UTT v0.1.1: overlong physical candidates
-- omit the namespace and shorten at word boundaries. Inspect returned table_base
-- names; original layer identities remain unchanged. Ambiguity requires an alias.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'stadtstruktur', 'https://gdi.berlin.de/services/wfs/ua_stadtstruktur'
  );
COMMIT;

-- Entry 8: Städtebauliche Dichte – GFZ/GRZ 2019.
-- Short source name keeps generated names within 48 bytes.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'gfz', 'https://gdi.berlin.de/services/wfs/ua_staedtebauliche_dichte2019'
  );
COMMIT;

-- Entry 10: Straßenabschnitte (Detailnetz Berlin).
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'detailnetz', 'https://gdi.berlin.de/services/wfs/detailnetz'
  );
COMMIT;

-- Entry 11: Wasserschutzgebiete.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'wasserschutz', 'https://gdi.berlin.de/services/wfs/wsg'
  );
COMMIT;

-- Entry 14: Gebäudealter der Wohnbebauung.
-- Short source name keeps generated names within 48 bytes.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'alter', 'https://gdi.berlin.de/services/wfs/ua_gebaeudealter'
  );
COMMIT;

-- Entry 15: Landeseigentum.
-- Short source name keeps generated names within 48 bytes.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'land', 'https://gdi.berlin.de/services/wfs/landesgrundvermoegen'
  );
COMMIT;

-- Entry 16: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'eigentum', 'https://gdi.berlin.de/services/wfs/eigentumstruktur'
  );
COMMIT;

-- Entry 17: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'solar', 'https://gdi.berlin.de/services/wfs/ua_solarpotenzial_solarrechner'
  );
COMMIT;

-- Entry 18: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'pv', 'https://gdi.berlin.de/services/wfs/ua_solaranlagen_pv'
  );
COMMIT;

-- Entry 19: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'boden', 'https://gdi.berlin.de/services/wfs/ua_bodengesellschaften_2020'
  );
COMMIT;

-- Entry 20: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'geothermie', 'https://gdi.berlin.de/services/wfs/ua_geothermisches_potenzial'
  );
COMMIT;

-- Entry 22: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'vs', 'https://gdi.berlin.de/services/wfs/ua_versiegelung_2021'
  );
COMMIT;

-- Entry 23: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'denkmale', 'https://gdi.berlin.de/services/wfs/denkmale'
  );
COMMIT;

-- Entry 24: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'flurabstand', 'https://gdi.berlin.de/services/wfs/ua_flurabstand_2020'
  );
COMMIT;

-- Entry 25: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'gwstand', 'https://gdi.berlin.de/services/wfs/ua_grundwassergl_2020'
  );
COMMIT;

-- Entry 26: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'messstellen', 'https://gdi.berlin.de/services/wfs/gwm'
  );
COMMIT;

-- Entry 27: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'grundwasserguete', 'https://gdi.berlin.de/services/wfs/ua_grundwasserguete_2000'
  );
COMMIT;

-- Entry 28: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'grundwassertemperatur', 'https://gdi.berlin.de/services/wfs/ua_grundwassertemperatur_2024'
  );
COMMIT;

-- Entry 29: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'gwneu', 'https://gdi.berlin.de/services/wfs/ua_grundwasserneubildung_2022'
  );
COMMIT;

-- Entry 30: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'bohrdaten', 'https://gdi.berlin.de/services/wfs/bohrdaten'
  );
COMMIT;

-- Entry 31: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'schnitte', 'https://gdi.berlin.de/services/wfs/geol_schnitte'
  );
COMMIT;

-- Entry 32: WFS registration; completed as aki_admin on 2026-11-30.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'durchlaessigkeit', 'https://gdi.berlin.de/services/wfs/ua_wasserdurchlaessigkeit'
  );
COMMIT;

-- Entry 33: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'rupel', 'https://gdi.berlin.de/services/wfs/geologie_rupelton'
  );
COMMIT;

-- Entry 35: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'baeume', 'https://gdi.berlin.de/services/wfs/baumbestand'
  );
COMMIT;

-- Entry 36: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'energienetze', 'https://gdi.berlin.de/services/wfs/ea_energienetze'
  );
COMMIT;

-- Entry 37: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'fernwaerme', 'https://gdi.berlin.de/services/wfs/ua_fernwaerme'
  );
COMMIT;

-- Entry 38: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'strom', 'https://gdi.berlin.de/services/wfs/ua_stromverbrauch'
  );
COMMIT;

-- Entry 39: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'gas', 'https://gdi.berlin.de/services/wfs/ua_gas'
  );
COMMIT;

-- Entry 40: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'anlagen', 'https://gdi.berlin.de/services/wfs/ea_geothermie'
  );
COMMIT;

-- Entry 41: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'bodenfilter', 'https://gdi.berlin.de/services/wfs/ua_boden_filter_2020'
  );
COMMIT;

-- 2. WFS registrations requiring source-specific preparation
-- ----------------------------------------------------------

-- Entry 6: Gebäudehöhen (Umweltatlas).
-- Requires UTT v0.1.1. The XML feature identifier and
-- published gml_id property differ. Explicitly omit GDAL's extra XML-ID field;
-- retain the published gml_id. Do not use this option if both identifiers are needed.
BEGIN;
  CREATE SERVER gebaeudehoehen FOREIGN DATA WRAPPER ogr_fdw OPTIONS (
    datasource 'WFS:https://gdi.berlin.de/services/wfs/ua_gebaeudehoehen',
    format 'WFS',updateable 'false',open_options 'EXPOSE_GML_ID=NO',
    config_options 'GDAL_HTTP_TIMEOUT=300 GDAL_HTTP_CONNECTTIMEOUT=10');
  SELECT * FROM mirror.register_wfs_source(
    'gebaeudehoehen', 'https://gdi.berlin.de/services/wfs/ua_gebaeudehoehen'
  );
COMMIT;

-- Entry 12 and 13: Wärmeplan and Nahwärmenetze (one shared service).
-- Requires UTT v0.1.1. Three layers publish an integer
-- fid alongside OGR's technical fid. Native column_name mappings retain both.
-- Definitions were inspected with upstream ogr_fdw_info on 2026-11-30. Verify
-- them against the published schema before using this recipe with later revisions.
BEGIN;
  CREATE SERVER wp FOREIGN DATA WRAPPER ogr_fdw OPTIONS (
    datasource 'WFS:https://gdi.berlin.de/services/wfs/waermeplanung',
    format 'WFS',updateable 'false',
    config_options 'GDAL_HTTP_TIMEOUT=300 GDAL_HTTP_CONNECTTIMEOUT=10');
  CREATE SCHEMA ci_ogr_adapters;
  CREATE FOREIGN TABLE ci_ogr_adapters.wp_ubahn_source (
    fid bigint,
    geom geometry(MultiPoint,25833),
    gml_id character varying,
    potenzial character varying,
    typ character varying,
    info character varying,
    bahnhof character varying,
    abw_nutz character varying,
    linie character varying,
    beg_u_mess character varying,
    lage character varying,
    abw_leist_kw character varying,
    abw_menge_kwha character varying,
    flaechenverf_bau_anl character varying,
    tunnel_hoehe character varying,
    source_fid bigint OPTIONS (column_name 'fid')
  ) SERVER wp OPTIONS(layer 'waermeplanung:cb_abwaerme_ubahn');
  CREATE FOREIGN TABLE ci_ogr_adapters.wp_gewerbe_abwaerme_source (
    fid bigint,
    geom geometry(MultiPoint,25833),
    gml_id character varying,
    potenzial character varying,
    typ character varying,
    abw_nutz character varying,
    abw_hoehe character varying,
    info character varying,
    source_fid bigint OPTIONS (column_name 'fid')
  ) SERVER wp OPTIONS(layer 'waermeplanung:ca_abwaerme_gew_ind');
  CREATE FOREIGN TABLE ci_ogr_adapters.wp_isu_abwaerme_source (
    fid bigint,
    geom geometry(MultiSurface,25833),
    gml_id character varying,
    potenzial character varying,
    typ character varying,
    info character varying,
    source_fid bigint OPTIONS (column_name 'fid'),
    schl5 character varying
  ) SERVER wp OPTIONS(layer 'waermeplanung:cc_abwaerme_isu5');
  SELECT * FROM mirror.register_wfs_source(
    'wp','https://gdi.berlin.de/services/wfs/waermeplanung',
    ARRAY['ci_ogr_adapters.wp_ubahn_source'::regclass,
          'ci_ogr_adapters.wp_gewerbe_abwaerme_source'::regclass,
          'ci_ogr_adapters.wp_isu_abwaerme_source'::regclass]);
  DROP SCHEMA ci_ogr_adapters RESTRICT;
COMMIT;

-- Entry 21: WFS registration; completed as aki_admin on 2026-11-30.
-- One advertised raw layer name exceeds PostgreSQL's 63-byte limit.
-- Prepare only that layer with a short name and its full native layer binding.
-- Other layers retain normal GDAL discovery; no source rows are ingested.
BEGIN;
  CREATE SERVER klima FOREIGN DATA WRAPPER ogr_fdw OPTIONS(datasource 'WFS:https://gdi.berlin.de/services/wfs/ua_klimaanalyse_2022',format 'WFS',updateable 'false',config_options 'GDAL_HTTP_TIMEOUT=300 GDAL_HTTP_CONNECTTIMEOUT=10');
  CREATE SCHEMA ci_ogr_adapters;
  CREATE FOREIGN TABLE ci_ogr_adapters.klima_kaltlufteinwirkung_siedlung_2022_source (
    fid bigint,
    geom Geometry(MultiSurface,25833),
    gml_id varchar,
    id integer,
    art varchar
  ) SERVER klima
  OPTIONS (layer 'ua_klimaanalyse_2022:td_kak_kaltlufteinwirkbereich_siedlungsfl_2022');
  SELECT * FROM mirror.register_wfs_source('klima','https://gdi.berlin.de/services/wfs/ua_klimaanalyse_2022',ARRAY['ci_ogr_adapters.klima_kaltlufteinwirkung_siedlung_2022_source'::regclass]);
  DROP SCHEMA ci_ogr_adapters RESTRICT;
COMMIT;

-- Entry 34: WFS registration; completed as aki_admin on 2026-11-30.
-- Automatic word-boundary shortening loses the year on several layer families.
-- Import schemas natively, then give each adapter a readable name including its year
-- before whole-service registration. Original layer options and field types remain.
BEGIN;
  CREATE SERVER flaechennutzung FOREIGN DATA WRAPPER ogr_fdw OPTIONS(datasource 'WFS:https://gdi.berlin.de/services/wfs/ua_flaechennutzung',format 'WFS',updateable 'false',config_options 'GDAL_HTTP_TIMEOUT=300 GDAL_HTTP_CONNECTTIMEOUT=10');
  CREATE SCHEMA ci_ogr_adapters;
  IMPORT FOREIGN SCHEMA ogr_all FROM SERVER flaechennutzung INTO ci_ogr_adapters OPTIONS(launder_table_names 'false',launder_column_names 'false');
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2021" RENAME TO flaechennutzung_gruen_freiflaechen_2021_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2022" RENAME TO flaechennutzung_gruen_freiflaechen_2022_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2023" RENAME TO flaechennutzung_gruen_freiflaechen_2023_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2024" RENAME TO flaechennutzung_gruen_freiflaechen_2024_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:c_reale_nutzung_2021" RENAME TO flaechennutzung_reale_nutzung_2021_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:c_reale_nutzung_2022" RENAME TO flaechennutzung_reale_nutzung_2022_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:c_reale_nutzung_2023" RENAME TO flaechennutzung_reale_nutzung_2023_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:c_reale_nutzung_2024" RENAME TO flaechennutzung_reale_nutzung_2024_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2021" RENAME TO flaechennutzung_bebaute_flaechen_2021_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2022" RENAME TO flaechennutzung_bebaute_flaechen_2022_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2023" RENAME TO flaechennutzung_bebaute_flaechen_2023_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2024" RENAME TO flaechennutzung_bebaute_flaechen_2024_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2021" RENAME TO flaechennutzung_vegetationsbedeckung_2021_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2022" RENAME TO flaechennutzung_vegetationsbedeckung_2022_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2023" RENAME TO flaechennutzung_vegetationsbedeckung_2023_source;
  ALTER FOREIGN TABLE ci_ogr_adapters."ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2024" RENAME TO flaechennutzung_vegetationsbedeckung_2024_source;
  SELECT * FROM mirror.register_wfs_source(
    'flaechennutzung','https://gdi.berlin.de/services/wfs/ua_flaechennutzung',
    ARRAY(SELECT c.oid::regclass FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
          WHERE n.nspname='ci_ogr_adapters' AND c.relkind='f' ORDER BY c.relname));
  DROP SCHEMA ci_ogr_adapters RESTRICT;
COMMIT;

-- 3. Stable-key definitions
-- -------------------------
-- Successful full-snapshot checks on local Docker uttdb only.
-- Every listed key passed non-NULL and uniqueness validation before acceptance.
-- Prefer source UUIDs and domain codes; no OGR fid keys are used.
-- One snapshot cannot prove that a publisher preserves its IDs in later updates.

-- alter: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial/cadastral feature code
    ('ua_gebaeudealter:ua_gebaeudealter_baualter', ARRAY['schluessel']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'alter'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- anlagen: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ea_geothermie:summe_der_anlagen', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'anlagen'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- baeume: 2 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published GIS object identifier
    ('baumbestand:anlagenbaeume', ARRAY['gisid']::text[]),
    -- Published GIS object identifier
    ('baumbestand:strassenbaeume', ARRAY['gisid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'baeume'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- berlin_adressen: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- RBS address identifier
    ('adressen_rbs:adressen_rbs', ARRAY['adr_ident']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'berlin_adressen'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- berlin_alkis: 17 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published source UUID
    ('alkis:bauwerkeflaechen', ARRAY['uuid']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('alkis:bauwerkelinien', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('alkis:besondereflurstuecksgrenzen', ARRAY['gml_id']::text[]),
    -- Published cadastral/administrative code within this layer
    ('alkis:bezirk', ARRAY['lan','gem']::text[]),
    -- Published source UUID
    ('alkis:festlegungenflaechen', ARRAY['uuid']::text[]),
    -- Published cadastral/administrative code within this layer
    ('alkis:flur', ARRAY['lan','gmk','fln']::text[]),
    -- Recovered accepted evidence after orchestration restart
    ('alkis:flurstuecke', ARRAY['fsko']::text[]),
    -- Published source UUID
    ('alkis:gebaeudeflaechen', ARRAY['uuid']::text[]),
    -- Published source UUID
    ('alkis:gebaeudelinien', ARRAY['uuid']::text[]),
    -- Published cadastral/administrative code within this layer
    ('alkis:gemarkung', ARRAY['lan','gmk']::text[]),
    -- Published source UUID
    ('alkis:gewaesservegetationflaechen', ARRAY['uuid']::text[]),
    -- Published source UUID
    ('alkis:gewaesservegetationlinien', ARRAY['uuid']::text[]),
    -- Published cadastral/administrative code within this layer
    ('alkis:land', ARRAY['lan']::text[]),
    -- Published source UUID
    ('alkis:ortsteile', ARRAY['uuid']::text[]),
    -- Published source UUID
    ('alkis:relief', ARRAY['uuid']::text[]),
    -- Published source UUID
    ('alkis:tatsaechlichenutzungflaechen', ARRAY['uuid']::text[]),
    -- Published source UUID
    ('alkis:vegetationpunkte', ARRAY['uuid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'berlin_alkis'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- berlin_alkis_gebaeude: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published source UUID
    ('alkis_gebaeude:gebaeude', ARRAY['uuid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'berlin_alkis_gebaeude'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- berlin_bloecke: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- INSPIRE namespace and local identifier
    ('su_blk:AreaStatisticalUnit', ARRAY['namespace','localId']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'berlin_bloecke'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- boden: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published ISU spatial-unit code
    ('ua_bodengesellschaften_2020:bodengesellschaften2020', ARRAY['isu_schl5']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'boden'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- bodenfilter: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published ISU spatial-unit code
    ('ua_boden_filter_2020:filter2020', ARRAY['isu_schl5']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'bodenfilter'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- bohrdaten: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial/cadastral feature code
    ('bohrdaten:bohrpunkte', ARRAY['schluessel']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'bohrdaten'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- denkmale: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published GIS object identifier
    ('denkmale:denkmale', ARRAY['gisid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'denkmale'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- detailnetz: 3 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published Detailnetz object identifier
    ('detailnetz:a_verbindungspunkte', ARRAY['dnkn__sdatenid']::text[]),
    -- Published Detailnetz object identifier
    ('detailnetz:b_bauwerke', ARRAY['dnbr__sdatenid']::text[]),
    -- Published Detailnetz object identifier
    ('detailnetz:c_strassenabschnitte', ARRAY['dnez__sdatenid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'detailnetz'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- durchlaessigkeit: 3 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_wasserdurchlaessigkeit:a_wasserdurchlaessigkeit_bp', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_wasserdurchlaessigkeit:b_wasserdurchlaessigkeit', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_wasserdurchlaessigkeit:c_wasserdurchlaessigkeit_1m', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'durchlaessigkeit'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- eigentum: 6 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published planning-area code
    ('eigentumstruktur:a_eigentum_einzel_2025', ARRAY['plr_schl']::text[]),
    -- Published planning-area code
    ('eigentumstruktur:b_eigentum_jurist_privat_2025', ARRAY['plr_schl']::text[]),
    -- Published planning-area code
    ('eigentumstruktur:c_eigentum_stadtwohn_2025', ARRAY['plr_schl']::text[]),
    -- Published planning-area code
    ('eigentumstruktur:d_eigentum_genossen_2025', ARRAY['plr_schl']::text[]),
    -- Published planning-area code
    ('eigentumstruktur:e_eigentum_gemeinwohl_2025', ARRAY['plr_schl']::text[]),
    -- Published planning-area code
    ('eigentumstruktur:f_eigentum_jurist_2025', ARRAY['plr_schl']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'eigentum'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- energienetze: 2 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published GIS object identifier
    ('ea_energienetze:netz_fw_puff_', ARRAY['gisid']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ea_energienetze:netz_gas_puff', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'energienetze'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- fernwaerme: 3 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published block/district/postcode identifier
    ('ua_fernwaerme:a_verbrauchfwblock', ARRAY['blknr']::text[]),
    -- Published block/district/postcode identifier
    ('ua_fernwaerme:b_verbrauchfwbez', ARRAY['id_bezirk']::text[]),
    -- Published block/district/postcode identifier
    ('ua_fernwaerme:c_verbrauchfwplz', ARRAY['plz']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'fernwaerme'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- flaechennutzung: 16 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2021', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2022', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2023', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2024', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2021', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2022', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2023', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2024', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:c_reale_nutzung_2021', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:c_reale_nutzung_2022', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:c_reale_nutzung_2023', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:c_reale_nutzung_2024', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2021', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2022', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2023', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2024', ARRAY['schluessel']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'flaechennutzung'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- flurabstand: 2 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_flurabstand_2020:a_panketal', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_flurabstand_2020:b_hauptgrundwasserleiter_gespannt_2020', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'flurabstand'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- gas: 3 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published block/district/postcode identifier
    ('ua_gas:a_sp08_10_3verbrauchgasblock', ARRAY['blknr']::text[]),
    -- Published block/district/postcode identifier
    ('ua_gas:b_sp08_10_3verbrauchgasbez', ARRAY['id_bezirk']::text[]),
    -- Published block/district/postcode identifier
    ('ua_gas:c_sp08_10_3verbrauchgasplz', ARRAY['plz']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'gas'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- gebaeudehoehen: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published building GML identity plus GIS part identifier; parent GML IDs repeat across building parts
    ('ua_gebaeudehoehen:gebaeudehoehen', ARRAY['gml_id','gisid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'gebaeudehoehen'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- geothermie: 24 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:aa_geopot_wlf40_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ab_geopot_wlf40_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ba_geopot_wlf60_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:bb_geopot_wlf60_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ca_geopot_wlf80_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:cb_geopot_wlf80_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:da_geopot_wlf100_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:db_geopot_wlf100_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ea_geopot_180040_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:eb_geopot_180040_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:fa_geopot_180060_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:fb_geopot_180060_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ga_geopot_180080_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:gb_geopot_180080_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ha_geopot_1800100_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:hb_geopot_1800100_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ia_geopot_240040_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ib_geopot_240040_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ja_geopot_240060_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:jb_geopot_240060_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:ka_geopot_240080_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:kb_geopot_240080_fl', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:la_geopot_2400100_p', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_geothermisches_potenzial:lb_geopot_2400100_fl', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'geothermie'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- gfz: 3 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial/cadastral feature code
    ('ua_staedtebauliche_dichte2019:a_gfz_2019', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_staedtebauliche_dichte2019:b_grz_2019', ARRAY['schluessel']::text[]),
    -- Published planning-area code
    ('ua_staedtebauliche_dichte2019:c_gfz_plr_2019', ARRAY['plr']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'gfz'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- grundwasserguete: 10 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published GIS object identifier
    ('ua_grundwasserguete_2000:a_messstellen', ARRAY['gisid']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:b_gewasser', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:c_elek_leitfaehigkeit', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:d_chlor', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:e_sulfat', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:f_ammonium', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:g_chem_sauerstoffverbrauch', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:h_kalium', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:i_ortho_phosphat', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwasserguete_2000:j_bor', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'grundwasserguete'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- grundwassertemperatur: 12 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:aa_gwtemp20_2024_mess', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:ab_gwtemp20_2024', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:ba_gwtemp40_2024_mess', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:bb_gwtemp40_2024', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:ca_gwtemp60_2024_mess', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:cb_gwtemp60_2024', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:da_gwtemp80_2024_mess', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:db_gwtemp80_2024', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:ea_gwtemp100m_2024_mess', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:eb_gwtemp100_2024', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:fa_gwtemp_20_100_2024_mess', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassertemperatur_2024:fb_gwtemp20_100_2024', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'grundwassertemperatur'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- gwneu: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial-unit code
    ('ua_grundwasserneubildung_2022:gwneu_2022', ARRAY['code']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'gwneu'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- gwstand: 6 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassergl_2020:ba_hgwl_gwms_pkt', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassergl_2020:bb_hgwl_gwms_li', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassergl_2020:bc_hgwl_gwms_pol', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassergl_2020:ca_pgwl_gwms_pkt', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassergl_2020:cb_pgwl_gwms_li', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_grundwassergl_2020:cc_pgwl_gwms_pol', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'gwstand'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- klima: 45 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published source UUID
    ('ua_klimaanalyse_2022:aa_ua_lufttemp_alkisgeb_2022', ARRAY['uuid']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_klimaanalyse_2022:ab_ua_lufttemp_gebsonst_2022', ARRAY['gml_id']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:ba_ua_windfeld_2m_22h_2022_20m', ARRAY['schl']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:bb_ua_windfeld_2m_22h_2022_100m', ARRAY['schl']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:bc_ua_kaltluftvol_siedlg_22h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:bd_ua_kaltluftvol_str_22h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:be_ua_kaltluftvol_grfrei_22h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:da_ua_windfeld_2m_04h_2022_20m', ARRAY['schl']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:db_ua_windfeld_2m_04h_2022_100m', ARRAY['schl']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:dc_ua_kaltluftvol_siedlg_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:dd_ua_kaltluftvol_str_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:de_ua_kaltluftvol_grfrei_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:fa_ua_lufttemp_siedlg_t2m_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:fb_ua_lufttemp_str_t2m_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:fc_ua_lufttemp_grfrei_t2m_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:ha_ua_lufttemp_siedlg_t2m_14h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:hb_ua_lufttemp_str_t2m_14h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:hc_ua_lufttemp_grfrei_t2m_14h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:ja_ua_oberfltemp_siedlg_t2m_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:jb_ua_oberfltemp_str_t2m_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:jc_ua_oberfltemp_grfrei_t2m_04h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:la_ua_oberfltemp_siedlg_t2m_14h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:lb_ua_oberfltemp_str_t2m_14h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:lc_ua_oberfltemp_grfrei_t2m_14h_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:na_ua_abkuehl_siedlg_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:nb_ua_abkuehl_str_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:nc_ua_abkuehl_grfrei_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:pa_ua_pet_siedlg_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:pb_ua_pet_str_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:pc_ua_pet_grfrei_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:ra_ua_utci_siedlg_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:rb_ua_utci_str_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:rc_ua_utci_grfrei_2022', ARRAY['schl5']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_klimaanalyse_2022:ta_kak_luftaustausch_2022', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_klimaanalyse_2022:tb_kak_laermschutz_2022', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_klimaanalyse_2022:td_kak_kaltlufteinwirkbereich_siedlungsfl_2022', ARRAY['gml_id']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:te_kak_klimarelevante_bebauung_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:tf_kak_windfeldveraenderung_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:tg_kak_siedlungsraum_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:th_kak_verkehrsfl_2022', ARRAY['schl5']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_klimaanalyse_2022:ti_kak_kaltluftabfluss_2022', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_klimaanalyse_2022:tj_kak_gruen_kvs_hoch_2022', ARRAY['gml_id']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:tk_kak_leitbahnkorridor_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:tl_kak_gruenfl_2022', ARRAY['schl5']::text[]),
    -- Published climate grid/spatial-unit code
    ('ua_klimaanalyse_2022:tm_kak_gew_2022', ARRAY['schl5']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'klima'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- land: 3 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published source UUID
    ('landesgrundvermoegen:d_fme_haupt', ARRAY['uuid']::text[]),
    -- Published source UUID
    ('landesgrundvermoegen:e_fme_bezirk', ARRAY['uuid']::text[]),
    -- Published source UUID
    ('landesgrundvermoegen:f_andere_bereiche', ARRAY['uuid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'land'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- messstellen: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published monitoring-station inventory identifier
    ('gwm:grundwassermessstellen', ARRAY['invid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'messstellen'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- pv: 12 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_solaranlagen_pv:a_sp08_09_1pvstandgr30kw', ARRAY['gml_id']::text[]),
    -- Published postcode identifier for aggregated layer
    ('ua_solaranlagen_pv:b_sp08_09_1pvstandkl30kw', ARRAY['plz']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_solaranlagen_pv:c_sp08_09_1pvstand_oeh', ARRAY['gml_id']::text[]),
    -- Published installation-register and monument identifiers
    ('ua_solaranlagen_pv:d_sp08_09_1pvstandgr30kw_denk', ARRAY['mastr_id','denkmal_id']::text[]),
    -- Published postcode identifier for aggregated layer
    ('ua_solaranlagen_pv:e_sp08_09_1pvstandkl30kw_denk', ARRAY['plz']::text[]),
    -- Published district identifier for aggregated layer
    ('ua_solaranlagen_pv:f_sp08_09_1pvsummebez', ARRAY['id_bezirk']::text[]),
    -- Published postcode identifier for aggregated layer
    ('ua_solaranlagen_pv:g_sp08_09_1pvsummeplz', ARRAY['plz']::text[]),
    -- Published district identifier for aggregated layer
    ('ua_solaranlagen_pv:h_sp08_09_1pvsummebez_oeh', ARRAY['id_bezirk']::text[]),
    -- Published district identifier for aggregated layer
    ('ua_solaranlagen_pv:i_sp08_09_1pvsummebez_denk', ARRAY['id_bezirk']::text[]),
    -- Published district identifier for aggregated layer
    ('ua_solaranlagen_pv:j_sp_08_09_01_pvstromeinbez', ARRAY['id_bezirk']::text[]),
    -- Published postcode identifier for aggregated layer
    ('ua_solaranlagen_pv:k_sp_08_09_01_pvstromeinplz', ARRAY['plz']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_solaranlagen_pv:l_sp_08_09_01_pvdeckungbez', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'pv'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- rupel: 2 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('geologie_rupelton:a_geologie_rupelton_li', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('geologie_rupelton:b_geologie_rupelton_fl', ARRAY['gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'rupel'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- schnitte: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published GIS object identifier
    ('geol_schnitte:geol_schnitte', ARRAY['gisid']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'schnitte'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- solar: 2 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('ua_solarpotenzial_solarrechner:c_gebaeude', ARRAY['gml_id']::text[]),
    -- Published building identifier plus WFS roof-feature identifier; a building may have multiple roof features
    ('ua_solarpotenzial_solarrechner:d_photovoltaik_potenzial', ARRAY['uid_gebaeude','gml_id']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'solar'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- stadtstruktur: 8 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:a_stadtstruktur_2021', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:a_stadtstruktur_2022', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:a_stadtstruktur_2023', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:a_stadtstruktur_2024', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:b_stadtstruktur_differenziert_2021', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:b_stadtstruktur_differenziert_2022', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:b_stadtstruktur_differenziert_2023', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_stadtstruktur:b_stadtstruktur_differenziert_2024', ARRAY['schluessel']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'stadtstruktur'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- strom: 5 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published block/district/postcode identifier
    ('ua_stromverbrauch:a_verbrauchstromblock', ARRAY['blknr']::text[]),
    -- Published block/district/postcode identifier
    ('ua_stromverbrauch:b_verbrauchstrombez', ARRAY['id_bezirk']::text[]),
    -- Published block/district/postcode identifier
    ('ua_stromverbrauch:c_verbrauchstromplz', ARRAY['plz']::text[]),
    -- Published block/district/postcode identifier
    ('ua_stromverbrauch:verbrauchstrombez_detail', ARRAY['id_bezirk']::text[]),
    -- Published block/district/postcode identifier
    ('ua_stromverbrauch:verbrauchstromplz_detail', ARRAY['plz']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'strom'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- vs: 3 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial/cadastral feature code
    ('ua_versiegelung_2021:versieg2021', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_versiegelung_2021:versieg2021_str', ARRAY['schluessel']::text[]),
    -- Published spatial/cadastral feature code
    ('ua_versiegelung_2021:versieg2021_veraenderung', ARRAY['schluessel']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'vs'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- wasserschutz: 1 accepted layer.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published spatial/cadastral feature code
    ('wsg:wsg', ARRAY['schluessel']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'wasserschutz'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- wp: 33 accepted layers.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:aa_waermeversorgungsgeb_2045', ARRAY['schl5']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:ab_waermeversorgungsgeb_2040', ARRAY['schl5']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:ac_waermeversorgungsgeb_2035', ARRAY['schl5']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:ad_waermeversorgungsgeb_2030', ARRAY['schl5']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:ae_waermeversorgungsgeb_2025', ARRAY['schl5']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:ba_waermeverbrauchsdichte', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bb_waermeliniendichte', ARRAY['str_gis_id']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bc_endenergie_hauptquelle', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bd_endenergie_oel', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:be_endenergie_gas', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bf_endenergie_kohle', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bg_endenergie_biomasse', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bh_endenergie_elektrizitaet', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bi_endenergie_solarthermie', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bj_endenergie_fernwaerme', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bja_waermeerzeuger_gesamt', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bk_waermeerzeuger_oel', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bl_waermeerzeuger_gas', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bm_waermeerzeuger_kohle', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bn_waermeerzeuger_biomasse', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bo_waermeerzeuger_waermepumpe', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bp_waermeerzeuger_solarthermie', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:br_gebaeudetyp', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bs_baualter', ARRAY['blocknr']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:bu_nahwaermenetz', ARRAY['schl5']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('waermeplanung:ca_abwaerme_gew_ind', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('waermeplanung:cb_abwaerme_ubahn', ARRAY['gml_id']::text[]),
    -- Published WFS/GML feature identifier; persistence across updates not independently proven
    ('waermeplanung:cc_abwaerme_isu5', ARRAY['gml_id']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:cd_hinweise_geothermie', ARRAY['schl5']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:ce_potenzial_geothermie', ARRAY['schl5']::text[]),
    -- Published source UUID
    ('waermeplanung:cf_solarthermie_standort', ARRAY['uuid']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:cg_potenzial_solarthermie', ARRAY['schl5']::text[]),
    -- Published block/street/ISU spatial-unit identifier
    ('waermeplanung:ch_abwaermepot_kanalnetz', ARRAY['schl5']::text[])
  ) AS keys(layer_name,key_columns)
  WHERE registry.source_name = 'wp'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- 4. Capture complete layers
-- --------------------------
-- Each listed full snapshot was successfully accepted in local Docker uttdb.
-- The test used review=>true, checked WFS row counts, then called accept_layer.
-- Replay calls below use ordinary automatic acceptance; inspect import status.
-- Configure the stable keys above before replaying these calls.
-- Inspect mirror.import after each call; failed or staged attempts are not success.

-- alter / ua_gebaeudealter:ua_gebaeudealter_baualter
-- Local accepted snapshot: 13091 rows; 2026-11-30T19:48:22.593717+00:00.
BEGIN;
  SELECT mirror.store_layer('alter', 'ua_gebaeudealter:ua_gebaeudealter_baualter');
COMMIT;

-- anlagen / ea_geothermie:summe_der_anlagen
-- Local accepted snapshot: 1 rows; 2026-11-30T19:48:21.704996+00:00.
BEGIN;
  SELECT mirror.store_layer('anlagen', 'ea_geothermie:summe_der_anlagen');
COMMIT;

-- baeume / baumbestand:anlagenbaeume
-- Local accepted snapshot: 527780 rows; 2026-11-30T19:51:32.495597+00:00.
BEGIN;
  SELECT mirror.store_layer('baeume', 'baumbestand:anlagenbaeume');
COMMIT;

-- baeume / baumbestand:strassenbaeume
-- Local accepted snapshot: 434765 rows; 2026-11-30T19:53:27.484967+00:00.
BEGIN;
  SELECT mirror.store_layer('baeume', 'baumbestand:strassenbaeume');
COMMIT;

-- berlin_adressen / adressen_rbs:adressen_rbs
-- Local accepted snapshot: 404355 rows; 2026-11-30T19:55:10.263037+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_adressen', 'adressen_rbs:adressen_rbs');
COMMIT;

-- berlin_alkis / alkis:bauwerkeflaechen
-- Local accepted snapshot: 178949 rows; 2026-11-30T19:56:32.959085+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:bauwerkeflaechen');
COMMIT;

-- berlin_alkis / alkis:bauwerkelinien
-- Local accepted snapshot: 682663 rows; 2026-11-30T19:58:31.310625+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:bauwerkelinien');
COMMIT;

-- berlin_alkis / alkis:besondereflurstuecksgrenzen
-- Local accepted snapshot: 159750 rows; 2026-11-30T20:00:51.010312+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:besondereflurstuecksgrenzen');
COMMIT;

-- berlin_alkis / alkis:bezirk
-- Local accepted snapshot: 12 rows; 2026-11-30T20:01:16.085483+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:bezirk');
COMMIT;

-- berlin_alkis / alkis:festlegungenflaechen
-- Local accepted snapshot: 130912 rows; 2026-11-30T20:17:17.89283+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:festlegungenflaechen');
COMMIT;

-- berlin_alkis / alkis:flur
-- Local accepted snapshot: 1486 rows; 2026-11-30T20:01:31.959629+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:flur');
COMMIT;

-- berlin_alkis / alkis:flurstuecke
-- Local accepted snapshot: 403586 rows; 2026-11-30T20:02:07.624635+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:flurstuecke');
COMMIT;

-- berlin_alkis / alkis:gebaeudeflaechen
-- Local accepted snapshot: 784263 rows; 2026-11-30T20:06:16.471339+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gebaeudeflaechen');
COMMIT;

-- berlin_alkis / alkis:gebaeudelinien
-- Local accepted snapshot: 133079 rows; 2026-11-30T20:09:17.470674+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gebaeudelinien');
COMMIT;

-- berlin_alkis / alkis:gemarkung
-- Local accepted snapshot: 97 rows; 2026-11-30T20:10:59.55095+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gemarkung');
COMMIT;

-- berlin_alkis / alkis:gewaesservegetationflaechen
-- Local accepted snapshot: 12532 rows; 2026-11-30T20:17:36.075607+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gewaesservegetationflaechen');
COMMIT;

-- berlin_alkis / alkis:gewaesservegetationlinien
-- Local accepted snapshot: 2366 rows; 2026-11-30T20:17:37.962713+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gewaesservegetationlinien');
COMMIT;

-- berlin_alkis / alkis:land
-- Local accepted snapshot: 1 rows; 2026-11-30T20:11:04.468376+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:land');
COMMIT;

-- berlin_alkis / alkis:ortsteile
-- Local accepted snapshot: 97 rows; 2026-11-30T20:11:05.840152+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:ortsteile');
COMMIT;

-- berlin_alkis / alkis:relief
-- Local accepted snapshot: 133629 rows; 2026-11-30T20:11:17.013295+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:relief');
COMMIT;

-- berlin_alkis / alkis:tatsaechlichenutzungflaechen
-- Local accepted snapshot: 106979 rows; 2026-11-30T20:17:38.703584+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:tatsaechlichenutzungflaechen');
COMMIT;

-- berlin_alkis / alkis:vegetationpunkte
-- Local accepted snapshot: 34688 rows; 2026-11-30T20:11:53.298356+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:vegetationpunkte');
COMMIT;

-- berlin_alkis_gebaeude / alkis_gebaeude:gebaeude
-- Local accepted snapshot: 784263 rows; 2026-11-30T20:13:07.342672+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_alkis_gebaeude', 'alkis_gebaeude:gebaeude');
COMMIT;

-- berlin_bloecke / su_blk:AreaStatisticalUnit
-- Local accepted snapshot: 15973 rows; 2026-11-30T20:19:47.064089+00:00.
BEGIN;
  SELECT mirror.store_layer('berlin_bloecke', 'su_blk:AreaStatisticalUnit');
COMMIT;

-- boden / ua_bodengesellschaften_2020:bodengesellschaften2020
-- Local accepted snapshot: 25649 rows; 2026-11-30T20:19:54.419558+00:00.
BEGIN;
  SELECT mirror.store_layer('boden', 'ua_bodengesellschaften_2020:bodengesellschaften2020');
COMMIT;

-- bodenfilter / ua_boden_filter_2020:filter2020
-- Local accepted snapshot: 25649 rows; 2026-11-30T20:20:02.27711+00:00.
BEGIN;
  SELECT mirror.store_layer('bodenfilter', 'ua_boden_filter_2020:filter2020');
COMMIT;

-- bohrdaten / bohrdaten:bohrpunkte
-- Local accepted snapshot: 162171 rows; 2026-11-30T20:20:14.773493+00:00.
BEGIN;
  SELECT mirror.store_layer('bohrdaten', 'bohrdaten:bohrpunkte');
COMMIT;

-- denkmale / denkmale:denkmale
-- Local accepted snapshot: 9578 rows; 2026-11-30T20:20:33.916088+00:00.
BEGIN;
  SELECT mirror.store_layer('denkmale', 'denkmale:denkmale');
COMMIT;

-- detailnetz / detailnetz:a_verbindungspunkte
-- Local accepted snapshot: 31165 rows; 2026-11-30T20:20:37.704561+00:00.
BEGIN;
  SELECT mirror.store_layer('detailnetz', 'detailnetz:a_verbindungspunkte');
COMMIT;

-- detailnetz / detailnetz:b_bauwerke
-- Local accepted snapshot: 1005 rows; 2026-11-30T20:20:40.969544+00:00.
BEGIN;
  SELECT mirror.store_layer('detailnetz', 'detailnetz:b_bauwerke');
COMMIT;

-- detailnetz / detailnetz:c_strassenabschnitte
-- Local accepted snapshot: 43508 rows; 2026-11-30T20:20:44.890354+00:00.
BEGIN;
  SELECT mirror.store_layer('detailnetz', 'detailnetz:c_strassenabschnitte');
COMMIT;

-- durchlaessigkeit / ua_wasserdurchlaessigkeit:a_wasserdurchlaessigkeit_bp
-- Local accepted snapshot: 130005 rows; 2026-11-30T20:20:56.050087+00:00.
BEGIN;
  SELECT mirror.store_layer('durchlaessigkeit', 'ua_wasserdurchlaessigkeit:a_wasserdurchlaessigkeit_bp');
COMMIT;

-- durchlaessigkeit / ua_wasserdurchlaessigkeit:b_wasserdurchlaessigkeit
-- Local accepted snapshot: 16402 rows; 2026-11-30T20:21:14.465703+00:00.
BEGIN;
  SELECT mirror.store_layer('durchlaessigkeit', 'ua_wasserdurchlaessigkeit:b_wasserdurchlaessigkeit');
COMMIT;

-- durchlaessigkeit / ua_wasserdurchlaessigkeit:c_wasserdurchlaessigkeit_1m
-- Local accepted snapshot: 7953 rows; 2026-11-30T20:21:18.430661+00:00.
BEGIN;
  SELECT mirror.store_layer('durchlaessigkeit', 'ua_wasserdurchlaessigkeit:c_wasserdurchlaessigkeit_1m');
COMMIT;

-- eigentum / eigentumstruktur:a_eigentum_einzel_2025
-- Local accepted snapshot: 542 rows; 2026-11-30T20:21:20.791208+00:00.
BEGIN;
  SELECT mirror.store_layer('eigentum', 'eigentumstruktur:a_eigentum_einzel_2025');
COMMIT;

-- eigentum / eigentumstruktur:b_eigentum_jurist_privat_2025
-- Local accepted snapshot: 542 rows; 2026-11-30T20:21:22.454971+00:00.
BEGIN;
  SELECT mirror.store_layer('eigentum', 'eigentumstruktur:b_eigentum_jurist_privat_2025');
COMMIT;

-- eigentum / eigentumstruktur:c_eigentum_stadtwohn_2025
-- Local accepted snapshot: 542 rows; 2026-11-30T20:21:25.231443+00:00.
BEGIN;
  SELECT mirror.store_layer('eigentum', 'eigentumstruktur:c_eigentum_stadtwohn_2025');
COMMIT;

-- eigentum / eigentumstruktur:d_eigentum_genossen_2025
-- Local accepted snapshot: 542 rows; 2026-11-30T20:21:27.033216+00:00.
BEGIN;
  SELECT mirror.store_layer('eigentum', 'eigentumstruktur:d_eigentum_genossen_2025');
COMMIT;

-- eigentum / eigentumstruktur:e_eigentum_gemeinwohl_2025
-- Local accepted snapshot: 542 rows; 2026-11-30T20:21:28.725446+00:00.
BEGIN;
  SELECT mirror.store_layer('eigentum', 'eigentumstruktur:e_eigentum_gemeinwohl_2025');
COMMIT;

-- eigentum / eigentumstruktur:f_eigentum_jurist_2025
-- Local accepted snapshot: 542 rows; 2026-11-30T20:21:31.474461+00:00.
BEGIN;
  SELECT mirror.store_layer('eigentum', 'eigentumstruktur:f_eigentum_jurist_2025');
COMMIT;

-- energienetze / ea_energienetze:netz_fw_puff_
-- Local accepted snapshot: 3 rows; 2026-11-30T20:21:34.373181+00:00.
BEGIN;
  SELECT mirror.store_layer('energienetze', 'ea_energienetze:netz_fw_puff_');
COMMIT;

-- energienetze / ea_energienetze:netz_gas_puff
-- Local accepted snapshot: 1 rows; 2026-11-30T20:21:36.385762+00:00.
BEGIN;
  SELECT mirror.store_layer('energienetze', 'ea_energienetze:netz_gas_puff');
COMMIT;

-- fernwaerme / ua_fernwaerme:a_verbrauchfwblock
-- Local accepted snapshot: 16390 rows; 2026-11-30T20:21:38.520397+00:00.
BEGIN;
  SELECT mirror.store_layer('fernwaerme', 'ua_fernwaerme:a_verbrauchfwblock');
COMMIT;

-- fernwaerme / ua_fernwaerme:b_verbrauchfwbez
-- Local accepted snapshot: 12 rows; 2026-11-30T20:21:41.054611+00:00.
BEGIN;
  SELECT mirror.store_layer('fernwaerme', 'ua_fernwaerme:b_verbrauchfwbez');
COMMIT;

-- fernwaerme / ua_fernwaerme:c_verbrauchfwplz
-- Local accepted snapshot: 191 rows; 2026-11-30T20:21:42.271006+00:00.
BEGIN;
  SELECT mirror.store_layer('fernwaerme', 'ua_fernwaerme:c_verbrauchfwplz');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2021
-- Local accepted snapshot: 26397 rows; 2026-11-30T20:21:46.096089+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2021');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2022
-- Local accepted snapshot: 26422 rows; 2026-11-30T20:21:52.715296+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2022');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2023
-- Local accepted snapshot: 26431 rows; 2026-11-30T20:21:59.402608+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2023');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2024
-- Local accepted snapshot: 26613 rows; 2026-11-30T20:22:06.496585+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:a_reale_nutzung_bebaute_flaechen_2024');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2021
-- Local accepted snapshot: 26397 rows; 2026-11-30T20:22:13.295617+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2021');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2022
-- Local accepted snapshot: 26422 rows; 2026-11-30T20:22:20.056135+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2022');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2023
-- Local accepted snapshot: 26431 rows; 2026-11-30T20:22:26.824982+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2023');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2024
-- Local accepted snapshot: 26613 rows; 2026-11-30T20:22:33.655408+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:b_gruen_und_freiflaechenbestand_2024');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:c_reale_nutzung_2021
-- Local accepted snapshot: 26397 rows; 2026-11-30T20:22:40.494102+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:c_reale_nutzung_2021');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:c_reale_nutzung_2022
-- Local accepted snapshot: 26422 rows; 2026-11-30T20:22:47.31015+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:c_reale_nutzung_2022');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:c_reale_nutzung_2023
-- Local accepted snapshot: 26431 rows; 2026-11-30T20:22:54.034747+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:c_reale_nutzung_2023');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:c_reale_nutzung_2024
-- Local accepted snapshot: 26613 rows; 2026-11-30T20:23:00.778244+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:c_reale_nutzung_2024');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2021
-- Local accepted snapshot: 26397 rows; 2026-11-30T20:23:07.482658+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2021');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2022
-- Local accepted snapshot: 26422 rows; 2026-11-30T20:23:14.230362+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2022');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2023
-- Local accepted snapshot: 26431 rows; 2026-11-30T20:23:20.99782+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2023');
COMMIT;

-- flaechennutzung / ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2024
-- Local accepted snapshot: 26613 rows; 2026-11-30T20:23:28.963986+00:00.
BEGIN;
  SELECT mirror.store_layer('flaechennutzung', 'ua_flaechennutzung:d_reale_nutzung_vegetationsbedeckung_2024');
COMMIT;

-- flurabstand / ua_flurabstand_2020:a_panketal
-- Local accepted snapshot: 1 rows; 2026-11-30T20:23:33.214157+00:00.
BEGIN;
  SELECT mirror.store_layer('flurabstand', 'ua_flurabstand_2020:a_panketal');
COMMIT;

-- flurabstand / ua_flurabstand_2020:b_hauptgrundwasserleiter_gespannt_2020
-- Local accepted snapshot: 707 rows; 2026-11-30T20:23:34.591236+00:00.
BEGIN;
  SELECT mirror.store_layer('flurabstand', 'ua_flurabstand_2020:b_hauptgrundwasserleiter_gespannt_2020');
COMMIT;

-- gas / ua_gas:a_sp08_10_3verbrauchgasblock
-- Local accepted snapshot: 16390 rows; 2026-11-30T20:23:37.122244+00:00.
BEGIN;
  SELECT mirror.store_layer('gas', 'ua_gas:a_sp08_10_3verbrauchgasblock');
COMMIT;

-- gas / ua_gas:b_sp08_10_3verbrauchgasbez
-- Local accepted snapshot: 12 rows; 2026-11-30T20:23:39.805761+00:00.
BEGIN;
  SELECT mirror.store_layer('gas', 'ua_gas:b_sp08_10_3verbrauchgasbez');
COMMIT;

-- gas / ua_gas:c_sp08_10_3verbrauchgasplz
-- Local accepted snapshot: 189 rows; 2026-11-30T20:23:40.977674+00:00.
BEGIN;
  SELECT mirror.store_layer('gas', 'ua_gas:c_sp08_10_3verbrauchgasplz');
COMMIT;

-- gebaeudehoehen / ua_gebaeudehoehen:gebaeudehoehen
-- Local accepted snapshot: 954230 rows; 2026-11-30T20:29:04.224446+00:00.
BEGIN;
  SELECT mirror.store_layer('gebaeudehoehen', 'ua_gebaeudehoehen:gebaeudehoehen');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:aa_geopot_wlf40_p
-- Local accepted snapshot: 14559 rows; 2026-11-30T20:32:26.455238+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:aa_geopot_wlf40_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ab_geopot_wlf40_fl
-- Local accepted snapshot: 6322 rows; 2026-11-30T20:32:29.634175+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ab_geopot_wlf40_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ba_geopot_wlf60_p
-- Local accepted snapshot: 9066 rows; 2026-11-30T20:32:33.254154+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ba_geopot_wlf60_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:bb_geopot_wlf60_fl
-- Local accepted snapshot: 3488 rows; 2026-11-30T20:32:35.835365+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:bb_geopot_wlf60_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ca_geopot_wlf80_p
-- Local accepted snapshot: 5769 rows; 2026-11-30T20:32:38.979357+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ca_geopot_wlf80_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:cb_geopot_wlf80_fl
-- Local accepted snapshot: 2250 rows; 2026-11-30T20:32:41.435136+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:cb_geopot_wlf80_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:da_geopot_wlf100_p
-- Local accepted snapshot: 1535 rows; 2026-11-30T20:32:44.242355+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:da_geopot_wlf100_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:db_geopot_wlf100_fl
-- Local accepted snapshot: 1272 rows; 2026-11-30T20:32:46.067679+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:db_geopot_wlf100_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ea_geopot_180040_p
-- Local accepted snapshot: 14559 rows; 2026-11-30T20:32:49.853544+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ea_geopot_180040_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:eb_geopot_180040_fl
-- Local accepted snapshot: 2861 rows; 2026-11-30T20:32:52.926128+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:eb_geopot_180040_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:fa_geopot_180060_p
-- Local accepted snapshot: 9066 rows; 2026-11-30T20:32:56.285829+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:fa_geopot_180060_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:fb_geopot_180060_fl
-- Local accepted snapshot: 1833 rows; 2026-11-30T20:32:58.866118+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:fb_geopot_180060_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ga_geopot_180080_p
-- Local accepted snapshot: 5769 rows; 2026-11-30T20:33:01.823079+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ga_geopot_180080_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:gb_geopot_180080_fl
-- Local accepted snapshot: 1396 rows; 2026-11-30T20:33:03.99079+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:gb_geopot_180080_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ha_geopot_1800100_p
-- Local accepted snapshot: 1535 rows; 2026-11-30T20:33:06.566815+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ha_geopot_1800100_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:hb_geopot_1800100_fl
-- Local accepted snapshot: 772 rows; 2026-11-30T20:33:08.473706+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:hb_geopot_1800100_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ia_geopot_240040_p
-- Local accepted snapshot: 14559 rows; 2026-11-30T20:33:12.086205+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ia_geopot_240040_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ib_geopot_240040_fl
-- Local accepted snapshot: 2124 rows; 2026-11-30T20:33:15.253907+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ib_geopot_240040_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ja_geopot_240060_p
-- Local accepted snapshot: 9066 rows; 2026-11-30T20:33:18.654407+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ja_geopot_240060_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:jb_geopot_240060_fl
-- Local accepted snapshot: 1593 rows; 2026-11-30T20:33:21.059146+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:jb_geopot_240060_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:ka_geopot_240080_p
-- Local accepted snapshot: 5769 rows; 2026-11-30T20:33:23.861825+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:ka_geopot_240080_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:kb_geopot_240080_fl
-- Local accepted snapshot: 1168 rows; 2026-11-30T20:33:25.901682+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:kb_geopot_240080_fl');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:la_geopot_2400100_p
-- Local accepted snapshot: 1535 rows; 2026-11-30T20:33:28.366163+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:la_geopot_2400100_p');
COMMIT;

-- geothermie / ua_geothermisches_potenzial:lb_geopot_2400100_fl
-- Local accepted snapshot: 691 rows; 2026-11-30T20:33:30.037984+00:00.
BEGIN;
  SELECT mirror.store_layer('geothermie', 'ua_geothermisches_potenzial:lb_geopot_2400100_fl');
COMMIT;

-- gfz / ua_staedtebauliche_dichte2019:a_gfz_2019
-- Local accepted snapshot: 25352 rows; 2026-11-30T20:33:33.020428+00:00.
BEGIN;
  SELECT mirror.store_layer('gfz', 'ua_staedtebauliche_dichte2019:a_gfz_2019');
COMMIT;

-- gfz / ua_staedtebauliche_dichte2019:b_grz_2019
-- Local accepted snapshot: 25352 rows; 2026-11-30T20:33:38.360419+00:00.
BEGIN;
  SELECT mirror.store_layer('gfz', 'ua_staedtebauliche_dichte2019:b_grz_2019');
COMMIT;

-- gfz / ua_staedtebauliche_dichte2019:c_gfz_plr_2019
-- Local accepted snapshot: 448 rows; 2026-11-30T20:33:42.102355+00:00.
BEGIN;
  SELECT mirror.store_layer('gfz', 'ua_staedtebauliche_dichte2019:c_gfz_plr_2019');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:a_messstellen
-- Local accepted snapshot: 1208 rows; 2026-11-30T20:33:43.25707+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:a_messstellen');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:b_gewasser
-- Local accepted snapshot: 281 rows; 2026-11-30T20:33:44.630106+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:b_gewasser');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:c_elek_leitfaehigkeit
-- Local accepted snapshot: 144 rows; 2026-11-30T20:33:45.865562+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:c_elek_leitfaehigkeit');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:d_chlor
-- Local accepted snapshot: 157 rows; 2026-11-30T20:33:47.096153+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:d_chlor');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:e_sulfat
-- Local accepted snapshot: 146 rows; 2026-11-30T20:33:48.373938+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:e_sulfat');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:f_ammonium
-- Local accepted snapshot: 387 rows; 2026-11-30T20:33:49.65903+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:f_ammonium');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:g_chem_sauerstoffverbrauch
-- Local accepted snapshot: 157 rows; 2026-11-30T20:33:50.944387+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:g_chem_sauerstoffverbrauch');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:h_kalium
-- Local accepted snapshot: 158 rows; 2026-11-30T20:33:52.148741+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:h_kalium');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:i_ortho_phosphat
-- Local accepted snapshot: 251 rows; 2026-11-30T20:33:53.306159+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:i_ortho_phosphat');
COMMIT;

-- grundwasserguete / ua_grundwasserguete_2000:j_bor
-- Local accepted snapshot: 151 rows; 2026-11-30T20:33:54.470257+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwasserguete', 'ua_grundwasserguete_2000:j_bor');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:aa_gwtemp20_2024_mess
-- Local accepted snapshot: 244 rows; 2026-11-30T20:33:55.556631+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:aa_gwtemp20_2024_mess');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:ab_gwtemp20_2024
-- Local accepted snapshot: 54 rows; 2026-11-30T20:33:56.636759+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:ab_gwtemp20_2024');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:ba_gwtemp40_2024_mess
-- Local accepted snapshot: 228 rows; 2026-11-30T20:33:57.661031+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:ba_gwtemp40_2024_mess');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:bb_gwtemp40_2024
-- Local accepted snapshot: 36 rows; 2026-11-30T20:33:58.804403+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:bb_gwtemp40_2024');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:ca_gwtemp60_2024_mess
-- Local accepted snapshot: 190 rows; 2026-11-30T20:33:59.837902+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:ca_gwtemp60_2024_mess');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:cb_gwtemp60_2024
-- Local accepted snapshot: 30 rows; 2026-11-30T20:34:00.883939+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:cb_gwtemp60_2024');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:da_gwtemp80_2024_mess
-- Local accepted snapshot: 165 rows; 2026-11-30T20:34:01.878611+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:da_gwtemp80_2024_mess');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:db_gwtemp80_2024
-- Local accepted snapshot: 26 rows; 2026-11-30T20:34:02.924436+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:db_gwtemp80_2024');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:ea_gwtemp100m_2024_mess
-- Local accepted snapshot: 150 rows; 2026-11-30T20:34:03.931771+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:ea_gwtemp100m_2024_mess');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:eb_gwtemp100_2024
-- Local accepted snapshot: 29 rows; 2026-11-30T20:34:05.00404+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:eb_gwtemp100_2024');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:fa_gwtemp_20_100_2024_mess
-- Local accepted snapshot: 150 rows; 2026-11-30T20:34:06.057331+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:fa_gwtemp_20_100_2024_mess');
COMMIT;

-- grundwassertemperatur / ua_grundwassertemperatur_2024:fb_gwtemp20_100_2024
-- Local accepted snapshot: 25 rows; 2026-11-30T20:34:07.13501+00:00.
BEGIN;
  SELECT mirror.store_layer('grundwassertemperatur', 'ua_grundwassertemperatur_2024:fb_gwtemp20_100_2024');
COMMIT;

-- gwneu / ua_grundwasserneubildung_2022:gwneu_2022
-- Local accepted snapshot: 57802 rows; 2026-11-30T20:34:14.748992+00:00.
BEGIN;
  SELECT mirror.store_layer('gwneu', 'ua_grundwasserneubildung_2022:gwneu_2022');
COMMIT;

-- gwstand / ua_grundwassergl_2020:ba_hgwl_gwms_pkt
-- Local accepted snapshot: 1665 rows; 2026-11-30T20:34:22.54415+00:00.
BEGIN;
  SELECT mirror.store_layer('gwstand', 'ua_grundwassergl_2020:ba_hgwl_gwms_pkt');
COMMIT;

-- gwstand / ua_grundwassergl_2020:bb_hgwl_gwms_li
-- Local accepted snapshot: 1763 rows; 2026-11-30T20:34:24.234491+00:00.
BEGIN;
  SELECT mirror.store_layer('gwstand', 'ua_grundwassergl_2020:bb_hgwl_gwms_li');
COMMIT;

-- gwstand / ua_grundwassergl_2020:bc_hgwl_gwms_pol
-- Local accepted snapshot: 536 rows; 2026-11-30T20:34:26.728153+00:00.
BEGIN;
  SELECT mirror.store_layer('gwstand', 'ua_grundwassergl_2020:bc_hgwl_gwms_pol');
COMMIT;

-- gwstand / ua_grundwassergl_2020:ca_pgwl_gwms_pkt
-- Local accepted snapshot: 94 rows; 2026-11-30T20:34:28.149038+00:00.
BEGIN;
  SELECT mirror.store_layer('gwstand', 'ua_grundwassergl_2020:ca_pgwl_gwms_pkt');
COMMIT;

-- gwstand / ua_grundwassergl_2020:cb_pgwl_gwms_li
-- Local accepted snapshot: 140 rows; 2026-11-30T20:34:29.172984+00:00.
BEGIN;
  SELECT mirror.store_layer('gwstand', 'ua_grundwassergl_2020:cb_pgwl_gwms_li');
COMMIT;

-- gwstand / ua_grundwassergl_2020:cc_pgwl_gwms_pol
-- Local accepted snapshot: 51 rows; 2026-11-30T20:34:30.196036+00:00.
BEGIN;
  SELECT mirror.store_layer('gwstand', 'ua_grundwassergl_2020:cc_pgwl_gwms_pol');
COMMIT;

-- klima / ua_klimaanalyse_2022:aa_ua_lufttemp_alkisgeb_2022
-- Local accepted snapshot: 771247 rows; 2026-11-30T20:35:22.443666+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:aa_ua_lufttemp_alkisgeb_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:ab_ua_lufttemp_gebsonst_2022
-- Local accepted snapshot: 6580 rows; 2026-11-30T20:37:40.890773+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:ab_ua_lufttemp_gebsonst_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:ba_ua_windfeld_2m_22h_2022_20m
-- Local accepted snapshot: 2281749 rows; 2026-11-30T20:39:19.074783+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:ba_ua_windfeld_2m_22h_2022_20m');
COMMIT;

-- klima / ua_klimaanalyse_2022:bb_ua_windfeld_2m_22h_2022_100m
-- Local accepted snapshot: 91273 rows; 2026-11-30T20:44:46.50847+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:bb_ua_windfeld_2m_22h_2022_100m');
COMMIT;

-- klima / ua_klimaanalyse_2022:bc_ua_kaltluftvol_siedlg_22h_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:44:56.314174+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:bc_ua_kaltluftvol_siedlg_22h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:bd_ua_kaltluftvol_str_22h_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:45:00.997519+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:bd_ua_kaltluftvol_str_22h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:be_ua_kaltluftvol_grfrei_22h_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:45:07.893512+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:be_ua_kaltluftvol_grfrei_22h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:da_ua_windfeld_2m_04h_2022_20m
-- Local accepted snapshot: 2281749 rows; 2026-11-30T20:46:45.721726+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:da_ua_windfeld_2m_04h_2022_20m');
COMMIT;

-- klima / ua_klimaanalyse_2022:db_ua_windfeld_2m_04h_2022_100m
-- Local accepted snapshot: 91273 rows; 2026-11-30T20:52:31.387384+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:db_ua_windfeld_2m_04h_2022_100m');
COMMIT;

-- klima / ua_klimaanalyse_2022:dc_ua_kaltluftvol_siedlg_04h_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:52:41.187105+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:dc_ua_kaltluftvol_siedlg_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:dd_ua_kaltluftvol_str_04h_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:52:45.97662+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:dd_ua_kaltluftvol_str_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:de_ua_kaltluftvol_grfrei_04h_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:52:51.228719+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:de_ua_kaltluftvol_grfrei_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:fa_ua_lufttemp_siedlg_t2m_04h_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:52:54.162402+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:fa_ua_lufttemp_siedlg_t2m_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:fb_ua_lufttemp_str_t2m_04h_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:52:58.943584+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:fb_ua_lufttemp_str_t2m_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:fc_ua_lufttemp_grfrei_t2m_04h_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:53:05.638063+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:fc_ua_lufttemp_grfrei_t2m_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:ha_ua_lufttemp_siedlg_t2m_14h_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:53:09.265945+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:ha_ua_lufttemp_siedlg_t2m_14h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:hb_ua_lufttemp_str_t2m_14h_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:53:13.96204+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:hb_ua_lufttemp_str_t2m_14h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:hc_ua_lufttemp_grfrei_t2m_14h_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:53:19.64917+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:hc_ua_lufttemp_grfrei_t2m_14h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:ja_ua_oberfltemp_siedlg_t2m_04h_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:53:22.582487+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:ja_ua_oberfltemp_siedlg_t2m_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:jb_ua_oberfltemp_str_t2m_04h_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:53:27.405547+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:jb_ua_oberfltemp_str_t2m_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:jc_ua_oberfltemp_grfrei_t2m_04h_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:53:32.538724+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:jc_ua_oberfltemp_grfrei_t2m_04h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:la_ua_oberfltemp_siedlg_t2m_14h_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:53:35.492903+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:la_ua_oberfltemp_siedlg_t2m_14h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:lb_ua_oberfltemp_str_t2m_14h_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:53:40.399128+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:lb_ua_oberfltemp_str_t2m_14h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:lc_ua_oberfltemp_grfrei_t2m_14h_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:53:45.628907+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:lc_ua_oberfltemp_grfrei_t2m_14h_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:na_ua_abkuehl_siedlg_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:53:48.504207+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:na_ua_abkuehl_siedlg_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:nb_ua_abkuehl_str_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:53:53.566614+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:nb_ua_abkuehl_str_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:nc_ua_abkuehl_grfrei_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:53:59.451475+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:nc_ua_abkuehl_grfrei_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:pa_ua_pet_siedlg_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:54:02.484962+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:pa_ua_pet_siedlg_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:pb_ua_pet_str_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:54:07.476436+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:pb_ua_pet_str_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:pc_ua_pet_grfrei_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:54:13.296179+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:pc_ua_pet_grfrei_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:ra_ua_utci_siedlg_2022
-- Local accepted snapshot: 16217 rows; 2026-11-30T20:54:16.277348+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:ra_ua_utci_siedlg_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:rb_ua_utci_str_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:54:21.155435+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:rb_ua_utci_str_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:rc_ua_utci_grfrei_2022
-- Local accepted snapshot: 7697 rows; 2026-11-30T20:54:27.022054+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:rc_ua_utci_grfrei_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:ta_kak_luftaustausch_2022
-- Local accepted snapshot: 93 rows; 2026-11-30T20:54:29.04647+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:ta_kak_luftaustausch_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:tb_kak_laermschutz_2022
-- Local accepted snapshot: 765 rows; 2026-11-30T20:54:30.356425+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:tb_kak_laermschutz_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:td_kak_kaltlufteinwirkbereich_siedlungsfl_2022
-- Local accepted snapshot: 11157 rows; 2026-11-30T20:54:32.922876+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:td_kak_kaltlufteinwirkbereich_siedlungsfl_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:te_kak_klimarelevante_bebauung_2022
-- Local accepted snapshot: 7182 rows; 2026-11-30T20:54:36.472305+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:te_kak_klimarelevante_bebauung_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:tf_kak_windfeldveraenderung_2022
-- Local accepted snapshot: 1098 rows; 2026-11-30T20:54:38.478627+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:tf_kak_windfeldveraenderung_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:tg_kak_siedlungsraum_2022
-- Local accepted snapshot: 16795 rows; 2026-11-30T20:54:40.985043+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:tg_kak_siedlungsraum_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:th_kak_verkehrsfl_2022
-- Local accepted snapshot: 33887 rows; 2026-11-30T20:54:47.191933+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:th_kak_verkehrsfl_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:ti_kak_kaltluftabfluss_2022
-- Local accepted snapshot: 101 rows; 2026-11-30T20:54:52.245746+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:ti_kak_kaltluftabfluss_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:tj_kak_gruen_kvs_hoch_2022
-- Local accepted snapshot: 4771 rows; 2026-11-30T20:54:53.94105+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:tj_kak_gruen_kvs_hoch_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:tk_kak_leitbahnkorridor_2022
-- Local accepted snapshot: 489 rows; 2026-11-30T20:54:55.831479+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:tk_kak_leitbahnkorridor_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:tl_kak_gruenfl_2022
-- Local accepted snapshot: 7119 rows; 2026-11-30T20:54:57.700629+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:tl_kak_gruenfl_2022');
COMMIT;

-- klima / ua_klimaanalyse_2022:tm_kak_gew_2022
-- Local accepted snapshot: 729 rows; 2026-11-30T20:54:59.709796+00:00.
BEGIN;
  SELECT mirror.store_layer('klima', 'ua_klimaanalyse_2022:tm_kak_gew_2022');
COMMIT;

-- land / landesgrundvermoegen:d_fme_haupt
-- Local accepted snapshot: 6832 rows; 2026-11-30T20:55:01.405723+00:00.
BEGIN;
  SELECT mirror.store_layer('land', 'landesgrundvermoegen:d_fme_haupt');
COMMIT;

-- land / landesgrundvermoegen:e_fme_bezirk
-- Local accepted snapshot: 63221 rows; 2026-11-30T20:55:09.218984+00:00.
BEGIN;
  SELECT mirror.store_layer('land', 'landesgrundvermoegen:e_fme_bezirk');
COMMIT;

-- land / landesgrundvermoegen:f_andere_bereiche
-- Local accepted snapshot: 4710 rows; 2026-11-30T20:55:19.3589+00:00.
BEGIN;
  SELECT mirror.store_layer('land', 'landesgrundvermoegen:f_andere_bereiche');
COMMIT;

-- messstellen / gwm:grundwassermessstellen
-- Local accepted snapshot: 5528 rows; 2026-11-30T20:55:21.044693+00:00.
BEGIN;
  SELECT mirror.store_layer('messstellen', 'gwm:grundwassermessstellen');
COMMIT;

-- pv / ua_solaranlagen_pv:a_sp08_09_1pvstandgr30kw
-- Local accepted snapshot: 2069 rows; 2026-11-30T20:55:22.730405+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:a_sp08_09_1pvstandgr30kw');
COMMIT;

-- pv / ua_solaranlagen_pv:b_sp08_09_1pvstandkl30kw
-- Local accepted snapshot: 190 rows; 2026-11-30T20:55:23.968013+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:b_sp08_09_1pvstandkl30kw');
COMMIT;

-- pv / ua_solaranlagen_pv:c_sp08_09_1pvstand_oeh
-- Local accepted snapshot: 1225 rows; 2026-11-30T20:55:25.185854+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:c_sp08_09_1pvstand_oeh');
COMMIT;

-- pv / ua_solaranlagen_pv:d_sp08_09_1pvstandgr30kw_denk
-- Local accepted snapshot: 198 rows; 2026-11-30T20:55:26.432616+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:d_sp08_09_1pvstandgr30kw_denk');
COMMIT;

-- pv / ua_solaranlagen_pv:e_sp08_09_1pvstandkl30kw_denk
-- Local accepted snapshot: 168 rows; 2026-11-30T20:55:27.496228+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:e_sp08_09_1pvstandkl30kw_denk');
COMMIT;

-- pv / ua_solaranlagen_pv:f_sp08_09_1pvsummebez
-- Local accepted snapshot: 12 rows; 2026-11-30T20:55:28.688426+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:f_sp08_09_1pvsummebez');
COMMIT;

-- pv / ua_solaranlagen_pv:g_sp08_09_1pvsummeplz
-- Local accepted snapshot: 190 rows; 2026-11-30T20:55:29.921193+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:g_sp08_09_1pvsummeplz');
COMMIT;

-- pv / ua_solaranlagen_pv:h_sp08_09_1pvsummebez_oeh
-- Local accepted snapshot: 13 rows; 2026-11-30T20:55:31.134737+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:h_sp08_09_1pvsummebez_oeh');
COMMIT;

-- pv / ua_solaranlagen_pv:i_sp08_09_1pvsummebez_denk
-- Local accepted snapshot: 12 rows; 2026-11-30T20:55:32.262208+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:i_sp08_09_1pvsummebez_denk');
COMMIT;

-- pv / ua_solaranlagen_pv:j_sp_08_09_01_pvstromeinbez
-- Local accepted snapshot: 12 rows; 2026-11-30T20:55:33.403546+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:j_sp_08_09_01_pvstromeinbez');
COMMIT;

-- pv / ua_solaranlagen_pv:k_sp_08_09_01_pvstromeinplz
-- Local accepted snapshot: 190 rows; 2026-11-30T20:55:34.624992+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:k_sp_08_09_01_pvstromeinplz');
COMMIT;

-- pv / ua_solaranlagen_pv:l_sp_08_09_01_pvdeckungbez
-- Local accepted snapshot: 12 rows; 2026-11-30T20:55:35.840962+00:00.
BEGIN;
  SELECT mirror.store_layer('pv', 'ua_solaranlagen_pv:l_sp_08_09_01_pvdeckungbez');
COMMIT;

-- rupel / geologie_rupelton:a_geologie_rupelton_li
-- Local accepted snapshot: 561 rows; 2026-11-30T20:55:39.164564+00:00.
BEGIN;
  SELECT mirror.store_layer('rupel', 'geologie_rupelton:a_geologie_rupelton_li');
COMMIT;

-- rupel / geologie_rupelton:b_geologie_rupelton_fl
-- Local accepted snapshot: 1632 rows; 2026-11-30T20:55:42.746809+00:00.
BEGIN;
  SELECT mirror.store_layer('rupel', 'geologie_rupelton:b_geologie_rupelton_fl');
COMMIT;

-- schnitte / geol_schnitte:geol_schnitte
-- Local accepted snapshot: 67 rows; 2026-11-30T20:55:44.220251+00:00.
BEGIN;
  SELECT mirror.store_layer('schnitte', 'geol_schnitte:geol_schnitte');
COMMIT;

-- solar / ua_solarpotenzial_solarrechner:c_gebaeude
-- Local accepted snapshot: 529946 rows; 2026-11-30T20:56:37.119745+00:00.
BEGIN;
  SELECT mirror.store_layer('solar', 'ua_solarpotenzial_solarrechner:c_gebaeude');
COMMIT;

-- solar / ua_solarpotenzial_solarrechner:d_photovoltaik_potenzial
-- Local accepted snapshot: 1482626 rows; 2026-11-30T21:00:59.537948+00:00.
BEGIN;
  SELECT mirror.store_layer('solar', 'ua_solarpotenzial_solarrechner:d_photovoltaik_potenzial');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:a_stadtstruktur_2021
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:06:54.68028+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:a_stadtstruktur_2021');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:a_stadtstruktur_2022
-- Local accepted snapshot: 26422 rows; 2026-11-30T21:07:02.400978+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:a_stadtstruktur_2022');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:a_stadtstruktur_2023
-- Local accepted snapshot: 26431 rows; 2026-11-30T21:07:09.566073+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:a_stadtstruktur_2023');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:a_stadtstruktur_2024
-- Local accepted snapshot: 26613 rows; 2026-11-30T21:07:16.588989+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:a_stadtstruktur_2024');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:b_stadtstruktur_differenziert_2021
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:07:23.792901+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:b_stadtstruktur_differenziert_2021');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:b_stadtstruktur_differenziert_2022
-- Local accepted snapshot: 26422 rows; 2026-11-30T21:07:31.160611+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:b_stadtstruktur_differenziert_2022');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:b_stadtstruktur_differenziert_2023
-- Local accepted snapshot: 26431 rows; 2026-11-30T21:07:38.654979+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:b_stadtstruktur_differenziert_2023');
COMMIT;

-- stadtstruktur / ua_stadtstruktur:b_stadtstruktur_differenziert_2024
-- Local accepted snapshot: 26613 rows; 2026-11-30T21:07:46.395237+00:00.
BEGIN;
  SELECT mirror.store_layer('stadtstruktur', 'ua_stadtstruktur:b_stadtstruktur_differenziert_2024');
COMMIT;

-- strom / ua_stromverbrauch:a_verbrauchstromblock
-- Local accepted snapshot: 16390 rows; 2026-11-30T21:07:52.680644+00:00.
BEGIN;
  SELECT mirror.store_layer('strom', 'ua_stromverbrauch:a_verbrauchstromblock');
COMMIT;

-- strom / ua_stromverbrauch:b_verbrauchstrombez
-- Local accepted snapshot: 12 rows; 2026-11-30T21:07:55.543869+00:00.
BEGIN;
  SELECT mirror.store_layer('strom', 'ua_stromverbrauch:b_verbrauchstrombez');
COMMIT;

-- strom / ua_stromverbrauch:c_verbrauchstromplz
-- Local accepted snapshot: 190 rows; 2026-11-30T21:07:56.848391+00:00.
BEGIN;
  SELECT mirror.store_layer('strom', 'ua_stromverbrauch:c_verbrauchstromplz');
COMMIT;

-- strom / ua_stromverbrauch:verbrauchstrombez_detail
-- Local accepted snapshot: 12 rows; 2026-11-30T21:07:57.952205+00:00.
BEGIN;
  SELECT mirror.store_layer('strom', 'ua_stromverbrauch:verbrauchstrombez_detail');
COMMIT;

-- strom / ua_stromverbrauch:verbrauchstromplz_detail
-- Local accepted snapshot: 190 rows; 2026-11-30T21:07:59.071089+00:00.
BEGIN;
  SELECT mirror.store_layer('strom', 'ua_stromverbrauch:verbrauchstromplz_detail');
COMMIT;

-- vs / ua_versiegelung_2021:versieg2021
-- Local accepted snapshot: 26378 rows; 2026-11-30T21:08:03.037426+00:00.
BEGIN;
  SELECT mirror.store_layer('vs', 'ua_versiegelung_2021:versieg2021');
COMMIT;

-- vs / ua_versiegelung_2021:versieg2021_str
-- Local accepted snapshot: 32153 rows; 2026-11-30T21:08:10.415415+00:00.
BEGIN;
  SELECT mirror.store_layer('vs', 'ua_versiegelung_2021:versieg2021_str');
COMMIT;

-- vs / ua_versiegelung_2021:versieg2021_veraenderung
-- Local accepted snapshot: 26378 rows; 2026-11-30T21:08:18.866883+00:00.
BEGIN;
  SELECT mirror.store_layer('vs', 'ua_versiegelung_2021:versieg2021_veraenderung');
COMMIT;

-- wasserschutz / wsg:wsg
-- Local accepted snapshot: 46 rows; 2026-11-30T21:08:23.394602+00:00.
BEGIN;
  SELECT mirror.store_layer('wasserschutz', 'wsg:wsg');
COMMIT;

-- wp / waermeplanung:aa_waermeversorgungsgeb_2045
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:08:27.201747+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:aa_waermeversorgungsgeb_2045');
COMMIT;

-- wp / waermeplanung:ab_waermeversorgungsgeb_2040
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:08:34.469135+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ab_waermeversorgungsgeb_2040');
COMMIT;

-- wp / waermeplanung:ac_waermeversorgungsgeb_2035
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:08:41.079455+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ac_waermeversorgungsgeb_2035');
COMMIT;

-- wp / waermeplanung:ad_waermeversorgungsgeb_2030
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:08:47.717769+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ad_waermeversorgungsgeb_2030');
COMMIT;

-- wp / waermeplanung:ae_waermeversorgungsgeb_2025
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:08:54.612993+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ae_waermeversorgungsgeb_2025');
COMMIT;

-- wp / waermeplanung:ba_waermeverbrauchsdichte
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:00.320149+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ba_waermeverbrauchsdichte');
COMMIT;

-- wp / waermeplanung:bb_waermeliniendichte
-- Local accepted snapshot: 32474 rows; 2026-11-30T21:09:05.125012+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bb_waermeliniendichte');
COMMIT;

-- wp / waermeplanung:bc_endenergie_hauptquelle
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:11.153843+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bc_endenergie_hauptquelle');
COMMIT;

-- wp / waermeplanung:bd_endenergie_oel
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:15.791726+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bd_endenergie_oel');
COMMIT;

-- wp / waermeplanung:be_endenergie_gas
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:20.228087+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:be_endenergie_gas');
COMMIT;

-- wp / waermeplanung:bf_endenergie_kohle
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:24.779649+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bf_endenergie_kohle');
COMMIT;

-- wp / waermeplanung:bg_endenergie_biomasse
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:29.266553+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bg_endenergie_biomasse');
COMMIT;

-- wp / waermeplanung:bh_endenergie_elektrizitaet
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:33.887938+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bh_endenergie_elektrizitaet');
COMMIT;

-- wp / waermeplanung:bi_endenergie_solarthermie
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:38.331493+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bi_endenergie_solarthermie');
COMMIT;

-- wp / waermeplanung:bj_endenergie_fernwaerme
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:43.043273+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bj_endenergie_fernwaerme');
COMMIT;

-- wp / waermeplanung:bja_waermeerzeuger_gesamt
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:48.243171+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bja_waermeerzeuger_gesamt');
COMMIT;

-- wp / waermeplanung:bk_waermeerzeuger_oel
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:52.821304+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bk_waermeerzeuger_oel');
COMMIT;

-- wp / waermeplanung:bl_waermeerzeuger_gas
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:09:57.351693+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bl_waermeerzeuger_gas');
COMMIT;

-- wp / waermeplanung:bm_waermeerzeuger_kohle
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:10:01.854024+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bm_waermeerzeuger_kohle');
COMMIT;

-- wp / waermeplanung:bn_waermeerzeuger_biomasse
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:10:06.331257+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bn_waermeerzeuger_biomasse');
COMMIT;

-- wp / waermeplanung:bo_waermeerzeuger_waermepumpe
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:10:10.9742+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bo_waermeerzeuger_waermepumpe');
COMMIT;

-- wp / waermeplanung:bp_waermeerzeuger_solarthermie
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:10:15.439288+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bp_waermeerzeuger_solarthermie');
COMMIT;

-- wp / waermeplanung:br_gebaeudetyp
-- Local accepted snapshot: 14079 rows; 2026-11-30T21:10:19.709941+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:br_gebaeudetyp');
COMMIT;

-- wp / waermeplanung:bs_baualter
-- Local accepted snapshot: 16578 rows; 2026-11-30T21:10:23.781357+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bs_baualter');
COMMIT;

-- wp / waermeplanung:bu_nahwaermenetz
-- Local accepted snapshot: 634 rows; 2026-11-30T21:10:28.208256+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:bu_nahwaermenetz');
COMMIT;

-- wp / waermeplanung:ca_abwaerme_gew_ind
-- Local accepted snapshot: 252 rows; 2026-11-30T21:10:29.62886+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ca_abwaerme_gew_ind');
COMMIT;

-- wp / waermeplanung:cb_abwaerme_ubahn
-- Local accepted snapshot: 194 rows; 2026-11-30T21:10:31.064005+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:cb_abwaerme_ubahn');
COMMIT;

-- wp / waermeplanung:cc_abwaerme_isu5
-- Local accepted snapshot: 714 rows; 2026-11-30T21:10:33.655708+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:cc_abwaerme_isu5');
COMMIT;

-- wp / waermeplanung:cd_hinweise_geothermie
-- Local accepted snapshot: 26397 rows; 2026-11-30T21:10:37.604861+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:cd_hinweise_geothermie');
COMMIT;

-- wp / waermeplanung:ce_potenzial_geothermie
-- Local accepted snapshot: 4369 rows; 2026-11-30T21:10:43.683316+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ce_potenzial_geothermie');
COMMIT;

-- wp / waermeplanung:cf_solarthermie_standort
-- Local accepted snapshot: 121 rows; 2026-11-30T21:10:45.63645+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:cf_solarthermie_standort');
COMMIT;

-- wp / waermeplanung:cg_potenzial_solarthermie
-- Local accepted snapshot: 96 rows; 2026-11-30T21:10:46.962406+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:cg_potenzial_solarthermie');
COMMIT;

-- wp / waermeplanung:ch_abwaermepot_kanalnetz
-- Local accepted snapshot: 2825 rows; 2026-11-30T21:10:48.628644+00:00.
BEGIN;
  SELECT mirror.store_layer('wp', 'waermeplanung:ch_abwaermepot_kanalnetz');
COMMIT;
