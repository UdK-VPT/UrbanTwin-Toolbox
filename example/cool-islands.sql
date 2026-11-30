-- CO2OL ISLANDS source workflow. Run as an individual utt_admin member.
-- Each step commits separately; run without an outer transaction.
-- After a failed step, run ROLLBACK; and retry only that step.

-- Entry 1: ALKIS Berlin - Gesamtdatensatz (ci-source-list-v13.md).
-- Register the service and discover its layers. Registration does not store
-- accepted feature history; configure stable keys before importing each layer.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'berlin_alkis', 'https://gdi.berlin.de/services/wfs/alkis'
  );
COMMIT;

-- Configure nonspatial source identifiers before the first import.
-- Administrative codes are scoped explicitly; UUIDs identify other source objects.
-- UTT checks non-NULL values and uniqueness in each captured snapshot. These
-- definitions have not yet been checked against a full source snapshot.
BEGIN;
  UPDATE mirror.registry AS registry
  SET stable_key = keys.key_columns
  FROM (VALUES
    ('alkis:land', ARRAY['lan']::text[]),
    ('alkis:bezirk', ARRAY['name']::text[]),
    ('alkis:gemarkung', ARRAY['lan', 'gmk']::text[]),
    ('alkis:flur', ARRAY['lan', 'gmk', 'fln']::text[]),
    ('alkis:flurstuecke', ARRAY['fsko']::text[]),
    ('alkis:gebaeudeflaechen', ARRAY['uuid']::text[]),
    ('alkis:gebaeudelinien', ARRAY['uuid']::text[]),
    ('alkis:bauwerkeflaechen', ARRAY['uuid']::text[]),
    ('alkis:bauwerkelinien', ARRAY['objectid']::text[]),
    ('alkis:besondereflurstuecksgrenzen', ARRAY['objectid']::text[]),
    ('alkis:festlegungenflaechen', ARRAY['uuid']::text[]),
    ('alkis:gewaesservegetationflaechen', ARRAY['uuid']::text[]),
    ('alkis:gewaesservegetationlinien', ARRAY['uuid']::text[]),
    ('alkis:ortsteile', ARRAY['uuid']::text[]),
    ('alkis:relief', ARRAY['uuid']::text[]),
    ('alkis:tatsaechlichenutzungflaechen', ARRAY['uuid']::text[]),
    ('alkis:vegetationpunkte', ARRAY['uuid']::text[])
  ) AS keys(layer_name, key_columns)
  WHERE registry.source_name = 'berlin_alkis'
    AND registry.layer_name = keys.layer_name;
COMMIT;

-- Capture each complete layer separately, following the berlin.sql workflow.
-- Valid snapshots are accepted automatically when safety thresholds pass;
-- otherwise staging is retained for review. Inspect import status after each call.
-- Registration above has already been run on the deployed instance: execute only
-- the remaining steps there, rather than repeating registration.

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:land');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:bezirk');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gemarkung');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:flur');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:flurstuecke');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gebaeudeflaechen');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gebaeudelinien');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:bauwerkeflaechen');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:bauwerkelinien');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:besondereflurstuecksgrenzen');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:festlegungenflaechen');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gewaesservegetationflaechen');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:gewaesservegetationlinien');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:ortsteile');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:relief');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:tatsaechlichenutzungflaechen');
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis', 'alkis:vegetationpunkte');
COMMIT;


-- Entry 2: ALKIS Berlin Gebäude (ci-source-list-v13.md).
-- The dedicated service advertises one layer, alkis_gebaeude:gebaeude.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'berlin_alkis_gebaeude', 'https://gdi.berlin.de/services/wfs/alkis_gebaeude'
  );
COMMIT;

-- Use the source UUID, as in berlin.sql; UTT validates it during capture.
BEGIN;
  UPDATE mirror.registry
  SET stable_key = ARRAY['uuid']
  WHERE source_name = 'berlin_alkis_gebaeude'
    AND layer_name = 'alkis_gebaeude:gebaeude';
COMMIT;

BEGIN;
  SELECT mirror.store_layer('berlin_alkis_gebaeude', 'alkis_gebaeude:gebaeude');
COMMIT;

-- Remaining registrations through entry 15 (ci-source-list-v13.md).
-- Run the new blocks individually; entries 1 and 2 are already registered.
-- Registration discovers adapters and metadata; stable keys and storage follow.
-- Entry 3 is included in entry 1. Entry 9 uses the already ingested
-- alkis:tatsaechlichenutzungflaechen layer, so needs no new registration.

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

-- Entry 6: Gebäudehöhen (Umweltatlas).
-- Requires the identifier-registration migration. The XML feature identifier and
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

-- Entry 7: Stadtstruktur (Umweltatlas).
-- Requires the identifier-registration migration: overlong physical candidates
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

-- Entry 12 and 13: Wärmeplan and Nahwärmenetze (one shared service).
-- Requires the identifier-registration migration. Three layers publish an integer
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
  -- The complete 194-row U-Bahn snapshot passed non-NULL/unique key validation
  -- in the disposable development DB. Other layers still need explicit key review.
  UPDATE mirror.registry SET stable_key=ARRAY['source_fid']
  WHERE source_name='wp' AND layer_name='waermeplanung:cb_abwaerme_ubahn';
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

-- Entry 16: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'eigentum', 'https://gdi.berlin.de/services/wfs/eigentumstruktur'
  );
COMMIT;

-- Entry 17: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'solar', 'https://gdi.berlin.de/services/wfs/ua_solarpotenzial_solarrechner'
  );
COMMIT;

-- Entry 18: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'pv', 'https://gdi.berlin.de/services/wfs/ua_solaranlagen_pv'
  );
COMMIT;

-- Entry 19: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'boden', 'https://gdi.berlin.de/services/wfs/ua_bodengesellschaften_2020'
  );
COMMIT;

-- Entry 20: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'geothermie', 'https://gdi.berlin.de/services/wfs/ua_geothermisches_potenzial'
  );
COMMIT;

-- Entry 21: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'klima', 'https://gdi.berlin.de/services/wfs/ua_klimaanalyse_2022'
  );
COMMIT;

-- Entry 22: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'versiegelung', 'https://gdi.berlin.de/services/wfs/ua_versiegelung_2021'
  );
COMMIT;

-- Entry 23: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'denkmale', 'https://gdi.berlin.de/services/wfs/denkmale'
  );
COMMIT;

-- Entry 24: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'flurabstand', 'https://gdi.berlin.de/services/wfs/ua_flurabstand_2020'
  );
COMMIT;

-- Entry 25: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'grundwassergleichen', 'https://gdi.berlin.de/services/wfs/ua_grundwassergl_2020'
  );
COMMIT;

-- Entry 26: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'messstellen', 'https://gdi.berlin.de/services/wfs/gwm'
  );
COMMIT;

-- Entry 27: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'grundwasserguete', 'https://gdi.berlin.de/services/wfs/ua_grundwasserguete_2000'
  );
COMMIT;

-- Entry 28: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'grundwassertemperatur', 'https://gdi.berlin.de/services/wfs/ua_grundwassertemperatur_2024'
  );
COMMIT;

-- Entry 29: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'neubildung', 'https://gdi.berlin.de/services/wfs/ua_grundwasserneubildung_2022'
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

-- Entry 32: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'durchlaessigkeit', 'https://gdi.berlin.de/services/wfs/ua_wasserdurchlaessigkeit'
  );
COMMIT;

-- Entry 33: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'rupelton', 'https://gdi.berlin.de/services/wfs/geologie_rupelton'
  );
COMMIT;

-- Entry 34: WFS registration; executed as aki_admin on 2026-11-27.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'flaechennutzung', 'https://gdi.berlin.de/services/wfs/ua_flaechennutzung'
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

-- Entry 22: WFS registration; executed as aki_admin on 2026-11-27.
-- vs = Versiegelung; retry with a shorter source name.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'vs', 'https://gdi.berlin.de/services/wfs/ua_versiegelung_2021'
  );
COMMIT;

-- Entry 25: WFS registration; executed as aki_admin on 2026-11-27.
-- gwstand = Grundwasserstand; retry with a shorter source name.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'gwstand', 'https://gdi.berlin.de/services/wfs/ua_grundwassergl_2020'
  );
COMMIT;

-- Entry 29: WFS registration; executed as aki_admin on 2026-11-27.
-- gwneu = Grundwasserneubildung; retry with a shorter source name.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'gwneu', 'https://gdi.berlin.de/services/wfs/ua_grundwasserneubildung_2022'
  );
COMMIT;

-- Entry 33: WFS registration; executed as aki_admin on 2026-11-27.
-- rupel = Rupelton; retry with a shorter source name.
BEGIN;
  SELECT * FROM mirror.register_wfs_source(
    'rupel', 'https://gdi.berlin.de/services/wfs/geologie_rupelton'
  );
COMMIT;
