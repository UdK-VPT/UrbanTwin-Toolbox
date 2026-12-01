-- Upgrade the canonical UTT implementation from v0.1.0 to v0.1.1.
-- Preserves registrations, research data, accepted history, accounts and project objects.
-- migrate:up
SET LOCAL utt.migration_from_tag = 'v0.1.0';
SET LOCAL utt.migration_to_tag = 'v0.1.1';

ALTER TABLE mirror.source_columns ADD COLUMN source_column_name text;
COMMENT ON COLUMN mirror.source_columns.source_column_name IS 'Original adapter field name captured with this structure version, including native foreign-column mappings. NULL for historical unknowns, unmapped views and generated OGR integer FID. Exposed PostgreSQL name remains column_name; never infer/backfill old mappings from the current adapter.';

CREATE FUNCTION mirror.identifier_name(original_name text, byte_limit integer)
RETURNS text LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog AS $$
DECLARE normalized text; shortened text;
BEGIN
  IF byte_limit IS NULL OR byte_limit<1 OR byte_limit>63 OR original_name IS NULL THEN
    RAISE EXCEPTION 'Supply an identifier and a byte budget between 1 and 63.';
  END IF;
  normalized:=trim(both '_' FROM regexp_replace(lower(original_name),'[^a-z0-9_]+','_','g'));
  IF normalized='' THEN RAISE EXCEPTION 'Identifier has no readable ASCII words; supply an explicit physical alias.'; END IF;
  IF octet_length(normalized)<=byte_limit THEN RETURN normalized; END IF;
  shortened:=left(normalized,byte_limit);
  IF substr(normalized,byte_limit+1,1)<>'_' AND right(shortened,1)<>'_' THEN
    shortened:=regexp_replace(shortened,'_?[^_]*$','');
  END IF;
  shortened:=rtrim(shortened,'_');
  IF shortened='' THEN RAISE EXCEPTION 'Identifier contains an overlong word; supply a shorter physical alias.'; END IF;
  RETURN shortened;
END;
$$;
COMMENT ON FUNCTION mirror.identifier_name(text,integer) IS 'Internal immutable naming primitive used by object_base, registration and history DDL. Normalizes generated names to lowercase ASCII words and shortens at word boundaries within an explicit byte budget; never adds hashes or counters and does not allocate names. Returns text or rejects an empty/unsplittable name. Example: SELECT mirror.identifier_name(''roads geometry'',48);';

CREATE OR REPLACE FUNCTION mirror.object_base(source_name text, layer_name text DEFAULT NULL)
RETURNS text LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog AS $$
DECLARE candidate text; local_layer text;
BEGIN
  IF source_name IS NULL OR btrim(source_name)='' THEN RAISE EXCEPTION 'Supply a nonblank source name.'; END IF;
  candidate:=trim(both '_' FROM regexp_replace(lower(concat_ws('_',source_name,layer_name)),'[^a-z0-9_]+','_','g'));
  IF octet_length(candidate)<=48 AND candidate<>'' THEN RETURN candidate; END IF;
  local_layer:=regexp_replace(layer_name,'^[^:]+:','');
  candidate:=concat_ws('_',source_name,local_layer);
  RETURN mirror.identifier_name(candidate,48);
END;
$$;
COMMENT ON FUNCTION mirror.object_base(text,text) IS 'Internal immutable physical-base selector for registration and native-file staging. Preserves a fitting legacy candidate; otherwise removes a layer namespace from the physical candidate and shortens at word boundaries to 48 bytes. Original registry identities remain unchanged. Registration validates collisions and permits explicit aliases; no hashes or numbered allocation. Returns text. Example: SELECT mirror.object_base(''waerme'',''waermeplanung:cb_abwaerme_ubahn'');';

CREATE FUNCTION mirror.register_foreign_layer(
  source_name text, layer_name text, foreign_table regclass,
  source_type text, source_url text, table_base text DEFAULT NULL,
  import_scope text DEFAULT 'layer', title text DEFAULT NULL,
  description text DEFAULT NULL, fees text DEFAULT NULL,
  access_constraints text[] DEFAULT NULL, source_revision_at timestamptz DEFAULT NULL,
  extent public.geometry DEFAULT NULL)
RETURNS regclass LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog AS $$
DECLARE
  adapter record; attribute record; original_field text; alias_name text;
  selected_base text; planned_names text[]; other_names text[];
  registration record; collision text; column_mapping text;
BEGIN
  IF source_name IS NULL OR btrim(source_name)='' OR layer_name IS NULL OR btrim(layer_name)='' THEN
    RAISE EXCEPTION 'Supply nonblank source and original layer identities.';
  END IF;
  IF source_type IS NULL OR source_type NOT IN ('wfs','file') OR source_url IS NULL OR btrim(source_url)=''
    OR import_scope IS NULL OR import_scope NOT IN ('source','layer') THEN
    RAISE EXCEPTION 'Supply source_type wfs/file, a source URL/path and source/layer import_scope.';
  END IF;
  IF source_type='file' AND (source_url NOT LIKE '/source-files/%'
    OR source_url ~ '(^|/)(\.|\.\.)(/|$)' OR strpos(source_url,chr(92))>0
    OR source_url LIKE '%//%' OR right(source_url,1)='/') THEN
    RAISE EXCEPTION 'File adapters require a path below /source-files without dot segments.';
  END IF;
  SELECT c.oid,c.relname,n.nspname,s.srvname,s.srvoptions,f.ftoptions,w.fdwname
    INTO adapter FROM pg_foreign_table f JOIN pg_class c ON c.oid=f.ftrelid
    JOIN pg_namespace n ON n.oid=c.relnamespace JOIN pg_foreign_server s ON s.oid=f.ftserver
    JOIN pg_foreign_data_wrapper w ON w.oid=s.srvfdw WHERE f.ftrelid=foreign_table;
  IF NOT FOUND OR adapter.fdwname<>'ogr_fdw' OR adapter.srvname<>source_name
    OR NOT coalesce(adapter.srvoptions @> ARRAY['updateable=false'],false)
    OR EXISTS(SELECT FROM pg_options_to_table(adapter.ftoptions) WHERE option_name='updateable' AND option_value<>'false') THEN
    RAISE EXCEPTION 'Prepared adapter must be an ogr_fdw foreign table on the named read-only source server.';
  END IF;
  IF NOT EXISTS(SELECT FROM pg_options_to_table(adapter.ftoptions) WHERE option_name='layer' AND option_value=layer_name)
    OR NOT EXISTS(SELECT FROM pg_options_to_table(adapter.srvoptions)
      WHERE option_name='datasource' AND option_value=CASE WHEN source_type='wfs' THEN 'WFS:'||source_url ELSE source_url END) THEN
    RAISE EXCEPTION 'Adapter original layer or datasource does not match the supplied identity.';
  END IF;
  IF source_type='wfs' AND source_url !~ '^https?://[^[:space:]]+$' THEN
    RAISE EXCEPTION 'WFS adapters require an HTTP(S) source URL.';
  END IF;
  selected_base:=coalesce(table_base,mirror.object_base(source_name,layer_name));
  IF selected_base IS NULL OR selected_base !~ '^[a-z0-9][a-z0-9_]*$' OR octet_length(selected_base)>48 THEN
    RAISE EXCEPTION 'Physical table_base must be a readable lowercase ASCII name of 1 to 48 bytes.';
  END IF;
  PERFORM mirror.identifier_name(selected_base,37); -- Longest fixed history suffix needs this prefix budget.
  planned_names:=ARRAY[selected_base,selected_base||'_source',selected_base||'_staging',selected_base||'_stored'];
  -- Serialize the small finalization step, after remote discovery/metadata reads.
  LOCK TABLE mirror.registry IN SHARE ROW EXCLUSIVE MODE;
  IF EXISTS(SELECT FROM mirror.registry r WHERE r.source_name=register_foreign_layer.source_name AND r.layer_name=register_foreign_layer.layer_name) THEN
    RAISE EXCEPTION 'Source/layer identity is already registered; retire rather than repurpose it.';
  END IF;
  IF EXISTS(SELECT FROM mirror.registry r WHERE r.storage_mode='rows'
      AND to_regclass(format('mirror.%I',r.table_base||'_source'))=foreign_table) THEN
    RAISE EXCEPTION 'Adapter already belongs to an existing registration.';
  END IF;
  FOR registration IN SELECT r.table_base FROM mirror.registry r WHERE r.table_base IS NOT NULL LOOP
    other_names:=ARRAY[registration.table_base,registration.table_base||'_source',registration.table_base||'_staging',registration.table_base||'_stored'];
    IF planned_names && other_names THEN
      RAISE EXCEPTION 'Physical object family % overlaps registered family %. Supply a distinct table_base or prepared-adapter name.',selected_base,registration.table_base USING ERRCODE='42P07';
    END IF;
  END LOOP;
  SELECT c.relname INTO collision FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='mirror' AND c.relname=ANY(planned_names)
      AND NOT(c.oid=foreign_table AND c.relname=selected_base||'_source') LIMIT 1;
  IF collision IS NOT NULL THEN RAISE EXCEPTION 'Physical object % already exists; supply a distinct table_base.',collision USING ERRCODE='42P07'; END IF;
  IF (SELECT count(*) FROM pg_attribute WHERE attrelid=foreign_table AND attnum>0 AND NOT attisdropped
        AND lower(attname)='fid' AND atttypid IN ('int4'::regtype,'int8'::regtype))>1 THEN
    RAISE EXCEPTION 'OGR permits only one integer technical fid column; explicitly map source attributes to different local names.';
  END IF;
  FOR attribute IN SELECT * FROM pg_attribute WHERE attrelid=foreign_table AND attnum>0 AND NOT attisdropped ORDER BY attnum LOOP
    SELECT option_value INTO column_mapping FROM pg_options_to_table(attribute.attfdwoptions) WHERE option_name='column_name';
    -- UTF-8 truncation at 63 bytes can leave a 60-63-byte prefix. An explicit
    -- native mapping is required here rather than guessing the original field name.
    IF octet_length(attribute.attname)>=60 AND column_mapping IS NULL THEN
      RAISE EXCEPTION 'Column % is near the identifier byte limit. Prepare a short alias with an explicit full column_name mapping.',attribute.attname;
    END IF;
    IF lower(attribute.attname)='fid' AND attribute.atttypid IN ('int4'::regtype,'int8'::regtype) AND column_mapping IS NOT NULL THEN
      RAISE EXCEPTION 'Integer fid is reserved by ogr_fdw; map the source attribute to source_fid or another explicit name.';
    END IF;
    IF attribute.attname IN ('row_id','utt_key','utt_txn','import_id') THEN
      original_field:=coalesce(column_mapping,attribute.attname);
      alias_name:='source_'||attribute.attname;
      IF EXISTS(SELECT FROM pg_attribute WHERE attrelid=foreign_table AND attname=alias_name AND NOT attisdropped) THEN
        RAISE EXCEPTION 'Reserved column % needs alias %, which already exists. Prepare an explicit unique column mapping.',attribute.attname,alias_name;
      END IF;
      IF column_mapping IS NULL THEN
        EXECUTE format('ALTER FOREIGN TABLE %s ALTER COLUMN %I OPTIONS (ADD column_name %L)',foreign_table,attribute.attname,original_field);
      END IF;
      EXECUTE format('ALTER FOREIGN TABLE %s RENAME COLUMN %I TO %I',foreign_table,attribute.attname,alias_name);
    END IF;
  END LOOP;
  IF adapter.relname<>selected_base||'_source' THEN
    EXECUTE format('ALTER FOREIGN TABLE %s RENAME TO %I',foreign_table,selected_base||'_source');
  END IF;
  IF adapter.nspname<>'mirror' THEN EXECUTE format('ALTER FOREIGN TABLE %s SET SCHEMA mirror',foreign_table); END IF;
  INSERT INTO mirror.registry(source_name,layer_name,source_type,source_url,import_scope,table_base,title,description,fees,access_constraints,source_revision_at,extent)
    VALUES(source_name,layer_name,source_type,source_url,import_scope,selected_base,title,description,fees,access_constraints,source_revision_at,extent);
  RETURN foreign_table;
END;
$$;
COMMENT ON FUNCTION mirror.register_foreign_layer(text,text,regclass,text,text,text,text,text,text,text,text[],timestamptz,public.geometry) IS 'Administrator invoker-security registration finalizer shared by WFS/file discovery and prepared OGR adapters. Validates exact datasource/layer and read-only server, reserves a unique four-relation family, explicitly aliases reserved history columns through native column_name options, moves/renames the adapter into mirror and inserts one registry row. Returns adapter regclass; all changes follow the caller transaction. Does not fetch WFS metadata: use register_wfs_source with prepared_tables to retain advertised metadata automatically. Optional metadata parameters preserve supplied wording; unknowns stay NULL. Example: SELECT mirror.register_foreign_layer(''local_roads'',''roads'',''scratch.roads_source''::regclass,''file'',''/source-files/roads.gpkg'',''local_roads'');';

CREATE OR REPLACE FUNCTION mirror.register_wfs_source(
  p_server_name text,
  p_wfs_url text, prepared_tables regclass[]
)
RETURNS SETOF regclass
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
SET http.curlopt_timeout_msec = '30000'
SET http.curlopt_connecttimeout_msec = '10000'
AS $$
DECLARE
  v_server oid;
  v_response public.http_response;
  v_capabilities xml;
  v_fees text;
  v_access_constraints text[];
  discovery_schema text := 'discovery_' || mirror.object_base(p_server_name);
  discovered record; prepared record; prepared_layers text[]:='{}'; import_names text; expected_layers integer;
BEGIN
  IF p_server_name IS NULL OR btrim(p_server_name) = ''
     OR octet_length(p_server_name) > 63 THEN
    RAISE EXCEPTION 'Server name must contain 1 to 63 bytes.';
  END IF;
  IF p_wfs_url IS NULL OR p_wfs_url !~ '^https?://[^[:space:]]+$' THEN
    RAISE EXCEPTION 'Supply an HTTP(S) WFS service URL.';
  END IF;

  SELECT oid INTO v_server FROM pg_foreign_server WHERE srvname = p_server_name;
  IF v_server IS NULL THEN
    EXECUTE format(
      'CREATE SERVER %I FOREIGN DATA WRAPPER ogr_fdw
       OPTIONS (datasource %L, format %L, updateable %L,
                config_options %L)',
      p_server_name, 'WFS:' || p_wfs_url, 'WFS', 'false',
      'GDAL_HTTP_TIMEOUT=300 GDAL_HTTP_CONNECTTIMEOUT=10'
    );

  ELSIF NOT EXISTS (
    SELECT 1 FROM pg_foreign_server s
    JOIN pg_foreign_data_wrapper w ON w.oid = s.srvfdw
    WHERE s.oid = v_server AND w.fdwname = 'ogr_fdw'
      AND s.srvoptions @> ARRAY['datasource=WFS:' || p_wfs_url,
                               'format=WFS', 'updateable=false']
  ) THEN
    RAISE EXCEPTION 'Server % already exists with different connection options.', p_server_name;
  END IF;

  IF EXISTS (SELECT 1 FROM mirror.registry WHERE source_name = p_server_name) THEN
    RAISE EXCEPTION 'Source % is already registered; registration is not a refresh.', p_server_name;
  END IF;

  -- Fetch capabilities once for metadata. A failed/invalid response must not
  -- silently register layers without their published descriptions.
  SELECT * INTO v_response FROM public.http_get(
    p_wfs_url,
    jsonb_build_object('service', 'WFS', 'request', 'GetCapabilities')
  );
  IF v_response.status <> 200 THEN
    RAISE EXCEPTION 'WFS capabilities request failed with HTTP %.', v_response.status;
  END IF;
  v_capabilities := XMLPARSE(DOCUMENT v_response.content);
  IF NOT xmlexists(
    '/*[local-name()="WFS_Capabilities" and
       (namespace-uri()="http://www.opengis.net/wfs" or
        namespace-uri()="http://www.opengis.net/wfs/2.0")]'
    PASSING v_capabilities
  ) THEN
    RAISE EXCEPTION 'Response is not a WFS capabilities document.';
  END IF;

  -- WFS 1.0 uses Service; later versions use OWS ServiceIdentification.
  SELECT terms.fees INTO v_fees
  FROM XMLTABLE(
    '/*/*[local-name()="ServiceIdentification" or local-name()="Service"]'
    PASSING v_capabilities
    COLUMNS fees text PATH '*[local-name()="Fees"]'
  ) AS terms;
  SELECT array_agg(terms.statement ORDER BY terms.position) INTO v_access_constraints
  FROM XMLTABLE(
    '/*/*[local-name()="ServiceIdentification" or local-name()="Service"]/*[local-name()="AccessConstraints"]'
    PASSING v_capabilities
    COLUMNS position FOR ORDINALITY, statement text PATH '.'
  ) AS terms;

  SELECT oid INTO v_server FROM pg_foreign_server WHERE srvname=p_server_name;
  IF prepared_tables IS NULL OR array_ndims(prepared_tables)>1
    OR EXISTS(SELECT FROM unnest(prepared_tables) t GROUP BY t HAVING t IS NULL OR count(*)>1) THEN
    RAISE EXCEPTION 'prepared_tables must be a one-dimensional array of distinct non-NULL foreign tables.';
  END IF;
  FOR prepared IN
    SELECT t.adapter,f.ftserver,o.option_value AS original_name
    FROM unnest(prepared_tables) t(adapter)
    LEFT JOIN pg_foreign_table f ON f.ftrelid=t.adapter
    LEFT JOIN LATERAL (SELECT option_value FROM pg_options_to_table(f.ftoptions) WHERE option_name='layer') o ON true
  LOOP
    IF prepared.ftserver IS DISTINCT FROM v_server OR prepared.original_name IS NULL
      OR prepared.original_name=ANY(prepared_layers)
      OR NOT EXISTS(SELECT FROM XMLTABLE('/*/*[local-name()="FeatureTypeList"]/*[local-name()="FeatureType"]'
          PASSING v_capabilities COLUMNS layer_name text PATH '*[local-name()="Name"]') m
        WHERE m.layer_name=prepared.original_name) THEN
      RAISE EXCEPTION 'Prepared adapter must bind a distinct advertised layer on server %.',p_server_name;
    END IF;
    prepared_layers:=array_append(prepared_layers,prepared.original_name);
  END LOOP;
  IF EXISTS(SELECT FROM XMLTABLE('/*/*[local-name()="FeatureTypeList"]/*[local-name()="FeatureType"]'
      PASSING v_capabilities COLUMNS layer_name text PATH '*[local-name()="Name"]') m
      WHERE NOT(m.layer_name=ANY(prepared_layers)) AND octet_length(m.layer_name)>63) THEN
    RAISE EXCEPTION 'A raw OGR layer name exceeds PostgreSQL identifier length. Supply a prepared adapter with a short name and the full layer option.';
  END IF;
  SELECT count(*),string_agg(format('%I',m.layer_name),',' ORDER BY m.layer_name)
      FILTER (WHERE NOT(m.layer_name=ANY(prepared_layers))) INTO expected_layers,import_names
    FROM XMLTABLE('/*/*[local-name()="FeatureTypeList"]/*[local-name()="FeatureType"]'
      PASSING v_capabilities COLUMNS layer_name text PATH '*[local-name()="Name"]') m;
  IF expected_layers=0 THEN RAISE EXCEPTION 'WFS advertises no layers.'; END IF;
  EXECUTE format('CREATE SCHEMA %I',discovery_schema);
  -- GDAL still discovers ordinary layers. Prepared exceptions never reach its DDL generator.
  IF cardinality(prepared_tables)=0 THEN
    EXECUTE format('IMPORT FOREIGN SCHEMA ogr_all FROM SERVER %I INTO %I OPTIONS (launder_table_names %L,launder_column_names %L)',
      p_server_name,discovery_schema,'false','false');
  ELSIF import_names IS NOT NULL THEN
    EXECUTE format('IMPORT FOREIGN SCHEMA ogr_all LIMIT TO (%s) FROM SERVER %I INTO %I OPTIONS (launder_table_names %L,launder_column_names %L)',
      import_names,p_server_name,discovery_schema,'false','false');
  END IF;

  -- The foreign-table catalog retains the original OGR layer name. Register all
  -- layers atomically with discovery and the original published metadata.
  FOR discovered IN
  WITH revisions AS MATERIALIZED (
    SELECT * FROM mirror.wfs_revision_dates(p_wfs_url,v_capabilities)
  )
  SELECT c.oid AS adapter,c.relname,c.oid=ANY(prepared_tables) AS is_prepared,
      layer.option_value AS original_name,metadata.title,metadata.description,
      revisions.source_revision_at,
      CASE WHEN bbox.xmin<=bbox.xmax AND bbox.ymin<=bbox.ymax
        AND bbox.xmin>=-180 AND bbox.xmax<=180 AND bbox.ymin>=-90 AND bbox.ymax<=90
        THEN public.ST_MakeEnvelope(bbox.xmin,bbox.ymin,bbox.xmax,bbox.ymax,4326) END AS extent
  FROM pg_foreign_table f
  JOIN pg_class c ON c.oid = f.ftrelid
  JOIN pg_namespace n ON n.oid = c.relnamespace
  JOIN pg_foreign_server s ON s.oid = f.ftserver
  CROSS JOIN LATERAL pg_options_to_table(f.ftoptions) AS layer
  JOIN XMLTABLE(
    '/*/*[local-name()="FeatureTypeList"]/*[local-name()="FeatureType"]'
    PASSING v_capabilities
    COLUMNS
      layer_name text PATH '*[local-name()="Name"]',
      title text PATH '*[local-name()="Title"]',
      description text PATH '*[local-name()="Abstract"]',
      lower_corner text PATH '*[local-name()="WGS84BoundingBox"][1]/*[local-name()="LowerCorner"]',
      upper_corner text PATH '*[local-name()="WGS84BoundingBox"][1]/*[local-name()="UpperCorner"]',
      minx double precision PATH '*[local-name()="LatLongBoundingBox"][1]/@minx',
      miny double precision PATH '*[local-name()="LatLongBoundingBox"][1]/@miny',
      maxx double precision PATH '*[local-name()="LatLongBoundingBox"][1]/@maxx',
      maxy double precision PATH '*[local-name()="LatLongBoundingBox"][1]/@maxy'
  ) AS metadata ON metadata.layer_name = layer.option_value
  LEFT JOIN revisions ON revisions.layer_name = layer.option_value
  CROSS JOIN LATERAL (
    SELECT regexp_split_to_array(btrim(metadata.lower_corner), '\s+') AS lo,
           regexp_split_to_array(btrim(metadata.upper_corner), '\s+') AS hi
  ) corners
  CROSS JOIN LATERAL (
    SELECT COALESCE(corners.lo[1]::double precision, metadata.minx) AS xmin,
           COALESCE(corners.lo[2]::double precision, metadata.miny) AS ymin,
           COALESCE(corners.hi[1]::double precision, metadata.maxx) AS xmax,
           COALESCE(corners.hi[2]::double precision, metadata.maxy) AS ymax
  ) bbox
  WHERE s.srvname=p_server_name AND (n.nspname=discovery_schema OR c.oid=ANY(prepared_tables))
    AND layer.option_name='layer'
  ORDER BY layer.option_value
  LOOP
    RETURN NEXT mirror.register_foreign_layer(p_server_name,discovered.original_name,discovered.adapter::regclass,
      'wfs',p_wfs_url,
      CASE WHEN discovered.is_prepared THEN regexp_replace(discovered.relname,'_source$','') END,
      'source',discovered.title,discovered.description,v_fees,v_access_constraints,discovered.source_revision_at,discovered.extent);
  END LOOP;
  IF (SELECT count(*) FROM mirror.registry WHERE source_name=p_server_name)<>expected_layers THEN
    RAISE EXCEPTION 'Discovered/prepared adapters do not cover every advertised WFS layer exactly once.';
  END IF;
  -- RESTRICT catches discovered layers without matching capabilities metadata.
  EXECUTE format('DROP SCHEMA %I RESTRICT', discovery_schema);
END;
$$;
COMMENT ON FUNCTION mirror.register_wfs_source(text,text,regclass[]) IS 'Administrator invoker-security whole-service registration with optional prepared ogr_fdw adapters. Fetches and preserves WFS metadata and advertised revisions; imports ordinary layers through GDAL, excludes prepared layers from generated DDL, and finalizes every layer atomically through register_foreign_layer. Prepared tables must bind distinct advertised layers on the same read-only server; their readable names (without optional _source suffix) select explicit table_base aliases. Empty array uses normal discovery. Missing layers, collisions, invalid adapters or metadata errors roll back the caller transaction. Returns adapter regclasses. Example: SELECT * FROM mirror.register_wfs_source(''waerme'',''https://gdi.berlin.de/services/wfs/waermeplanung'',ARRAY[''scratch.waerme_ubahn_source''::regclass]);';

CREATE OR REPLACE FUNCTION mirror.register_wfs_source(p_server_name text,p_wfs_url text)
RETURNS SETOF regclass LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$
  SELECT * FROM mirror.register_wfs_source(p_server_name,p_wfs_url,ARRAY[]::regclass[]);
$$;
COMMENT ON FUNCTION mirror.register_wfs_source(text,text) IS 'Administrator whole-service WFS registration using normal GDAL discovery and shared identifier validation. Preserves original metadata and registers every layer atomically; returns source adapter regclasses. No feature ingestion occurs. Invoker permissions and caller transaction apply. Use the three-argument overload for prepared collision-prone layers; existing read-only server options such as EXPOSE_GML_ID=NO are retained. Example: SELECT * FROM mirror.register_wfs_source(''berlin_alkis'',''https://gdi.berlin.de/services/wfs/alkis'');';

CREATE OR REPLACE FUNCTION mirror.register_file_source(
  source_name text, file_path text,
  driver text, open_options text, prepared_tables regclass[]
)
RETURNS SETOF regclass
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
DECLARE
  server_oid oid;
  server_options text;
  layer record;
  raster_layer text;
  layer_extent public.geometry;
  discovery_schema text := 'discovery_' || mirror.object_base(source_name);
  base_name text; prepared record; prepared_layers text[]:='{}'; import_names text;
BEGIN
  IF source_name IS NULL OR btrim(source_name) = '' OR octet_length(source_name) > 63 THEN
    RAISE EXCEPTION 'Source name must contain 1 to 63 bytes.';
  END IF;
  IF prepared_tables IS NULL OR array_ndims(prepared_tables)>1
    OR EXISTS(SELECT FROM unnest(prepared_tables) t GROUP BY t HAVING t IS NULL OR count(*)>1) THEN
    RAISE EXCEPTION 'prepared_tables must contain distinct non-NULL adapters.';
  END IF;
  -- Use container paths, never host drive letters, URLs, or GDAL connection strings.
  -- Source files and any sidecars/symlinks remain under trusted DBA administration.
  IF file_path IS NULL OR file_path NOT LIKE '/source-files/%'
    OR file_path ~ '(^|/)(\.|\.\.)(/|$)' OR strpos(file_path, chr(92)) > 0
    OR file_path LIKE '%//%' OR right(file_path, 1) = '/' THEN
    RAISE EXCEPTION 'Supply a file or dataset-directory path below /source-files, without dot segments.';
  END IF;
  IF driver IS NOT NULL AND btrim(driver) = '' THEN
    RAISE EXCEPTION 'driver must be a GDAL driver name or NULL for detection.';
  END IF;
  IF EXISTS (SELECT FROM mirror.registry r WHERE r.source_name = register_file_source.source_name)
    OR (cardinality(prepared_tables)=0 AND EXISTS (SELECT FROM pg_foreign_server s WHERE s.srvname = register_file_source.source_name)) THEN
    RAISE EXCEPTION 'Source/server % already exists; registration is not a refresh.', source_name;
  END IF;

  -- Minimal raster adapter: a single self-contained GeoTIFF, one registry layer.
  -- Other file formats retain the OGR vector path (including vector GeoPackages).
  IF driver = 'GTiff' OR (driver IS NULL AND file_path ~* '\.(tif|tiff)$') THEN
    IF cardinality(prepared_tables)>0 THEN RAISE EXCEPTION 'Prepared foreign tables apply to vector datasets, not the GeoTIFF adapter.'; END IF;
    IF open_options IS NOT NULL THEN
      RAISE EXCEPTION 'GeoTIFF open_options are not supported.';
    END IF;
    base_name := mirror.object_base(source_name);
    PERFORM mirror.identifier_name(base_name,37);
    LOCK TABLE mirror.registry IN SHARE ROW EXCLUSIVE MODE;
    IF EXISTS(SELECT FROM mirror.registry r WHERE r.table_base IS NOT NULL
        AND ARRAY[base_name,base_name||'_source',base_name||'_staging',base_name||'_stored']
          && ARRAY[r.table_base,r.table_base||'_source',r.table_base||'_staging',r.table_base||'_stored'])
      OR EXISTS(SELECT FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
        WHERE n.nspname='mirror' AND c.relname=ANY(ARRAY[base_name,base_name||'_source',base_name||'_staging',base_name||'_stored'])) THEN
      RAISE EXCEPTION 'Raster physical object family overlaps an existing relation or registration. Supply a distinct readable source alias.' USING ERRCODE='42P07';
    END IF;
    raster_layer := regexp_replace(file_path, '^.*/', '');
    EXECUTE format(
      'CREATE VIEW mirror.%I WITH (security_invoker = true) AS
       SELECT rid, rast FROM mirror.read_geotiff(%L)', base_name || '_source', file_path);
    EXECUTE format('COMMENT ON VIEW mirror.%I IS %L', base_name || '_source',
      format('Raster source %I.%I; read with mirror.read_geotiff.', source_name, raster_layer));

    -- Decode and measure now; registration persists only the extent, not pixels.
    layer_extent := mirror.layer_extent(to_regclass(format('mirror.%I', base_name || '_source')));
    INSERT INTO mirror.registry (source_name, layer_name, source_type, source_url, import_scope, table_base, extent, stable_key)
    VALUES (source_name, raster_layer, 'file', file_path, 'source', base_name, layer_extent, ARRAY['rid']);
    RETURN NEXT to_regclass(format('mirror.%I', base_name || '_source'));
    RETURN;
  END IF;

  server_options := format('datasource %L, updateable %L', file_path, 'false');
  IF driver IS NOT NULL THEN
    server_options := server_options || format(', format %L', driver);
  END IF;
  IF open_options IS NOT NULL THEN
    server_options := server_options || format(', open_options %L', open_options);
  END IF;
  IF NOT EXISTS(SELECT FROM pg_foreign_server s WHERE s.srvname=register_file_source.source_name) THEN
    EXECUTE format('CREATE SERVER %I FOREIGN DATA WRAPPER ogr_fdw OPTIONS (%s)', source_name, server_options);
  ELSIF NOT EXISTS(SELECT FROM pg_foreign_server s JOIN pg_foreign_data_wrapper w ON w.oid=s.srvfdw
      WHERE s.srvname=register_file_source.source_name AND w.fdwname='ogr_fdw'
        AND s.srvoptions @> ARRAY['datasource='||file_path,'updateable=false']
        AND (driver IS NULL OR s.srvoptions @> ARRAY['format='||driver])
        AND (open_options IS NULL OR s.srvoptions @> ARRAY['open_options='||open_options])) THEN
    RAISE EXCEPTION 'Prepared file server options do not match the requested read-only dataset.';
  END IF;
  SELECT s.oid INTO server_oid FROM pg_foreign_server s WHERE s.srvname=register_file_source.source_name;
  FOR prepared IN SELECT t.adapter,f.ftserver,o.option_value AS original_name
      FROM unnest(prepared_tables) t(adapter) LEFT JOIN pg_foreign_table f ON f.ftrelid=t.adapter
      LEFT JOIN LATERAL (SELECT option_value FROM pg_options_to_table(f.ftoptions) WHERE option_name='layer') o ON true
  LOOP
    IF prepared.ftserver IS DISTINCT FROM server_oid OR prepared.original_name IS NULL OR prepared.original_name=ANY(prepared_layers) THEN
      RAISE EXCEPTION 'Prepared adapters must bind distinct layers on the requested file server.';
    END IF;
    -- ogr_fdw matches EXCEPT against raw table names, before PostgreSQL truncation.
    IF octet_length(prepared.original_name)>63 THEN
      RAISE EXCEPTION 'Long raw file-layer names require direct register_foreign_layer with an explicit adapter.';
    END IF;
    prepared_layers:=array_append(prepared_layers,prepared.original_name);
  END LOOP;
  SELECT string_agg(format('%I',name),',' ORDER BY name) INTO import_names FROM unnest(prepared_layers) u(name);

  EXECUTE format('CREATE SCHEMA %I', discovery_schema);
  IF cardinality(prepared_tables)=0 THEN
    EXECUTE format('IMPORT FOREIGN SCHEMA ogr_all FROM SERVER %I INTO %I OPTIONS (launder_table_names %L,launder_column_names %L)',source_name,discovery_schema,'false','false');
  ELSE
    EXECUTE format('IMPORT FOREIGN SCHEMA ogr_all EXCEPT (%s) FROM SERVER %I INTO %I OPTIONS (launder_table_names %L,launder_column_names %L)',import_names,source_name,discovery_schema,'false','false');
  END IF;

  SELECT s.oid INTO server_oid FROM pg_foreign_server s
  WHERE s.srvname = register_file_source.source_name;
  FOR layer IN
    SELECT c.oid,c.relname,c.oid=ANY(prepared_tables) AS is_prepared,options.option_value AS original_name
    FROM pg_foreign_table f JOIN pg_class c ON c.oid = f.ftrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    CROSS JOIN LATERAL pg_options_to_table(f.ftoptions) options
    WHERE f.ftserver=server_oid AND (n.nspname=discovery_schema OR c.oid=ANY(prepared_tables)) AND options.option_name='layer'
    ORDER BY c.relname
  LOOP
    layer_extent:=mirror.layer_extent(layer.oid::regclass);
    RETURN NEXT mirror.register_foreign_layer(source_name,layer.original_name,layer.oid::regclass,'file',file_path,
      CASE WHEN layer.is_prepared THEN regexp_replace(layer.relname,'_source$','') END,
      'source',extent=>layer_extent);
  END LOOP;
  EXECUTE format('DROP SCHEMA %I RESTRICT', discovery_schema);
  IF NOT EXISTS (SELECT FROM mirror.registry r WHERE r.source_name = register_file_source.source_name) THEN
    RAISE EXCEPTION 'Dataset has no importable vector layers; registration rolled back.';
  END IF;
END;
$$;
COMMENT ON FUNCTION mirror.register_file_source(text,text,text,text,regclass[]) IS 'Administrator invoker-security registration of all vector layers below /source-files, optionally using prepared read-only ogr_fdw adapters for collisions. Ordinary layers still use GDAL discovery; adapter finalization shares naming, native column mappings and object-family checks with WFS. Returns adapter regclasses and computes extents without storing source rows. Prepared table names select readable physical aliases; raw file layers over 63 bytes use direct register_foreign_layer. GeoTIFF retains its self-contained 256 MiB decoder, rejects prepared tables/open_options and registers stable tile key rid. Errors roll back caller transaction. Example: SELECT * FROM mirror.register_file_source(''roads'',''/source-files/roads.gpkg'',NULL,NULL,ARRAY[''scratch.roads_source''::regclass]);';

CREATE OR REPLACE FUNCTION mirror.register_file_source(source_name text,file_path text,driver text DEFAULT NULL,open_options text DEFAULT NULL)
RETURNS SETOF regclass LANGUAGE sql SECURITY INVOKER SET search_path=pg_catalog AS $$
  SELECT * FROM mirror.register_file_source(source_name,file_path,driver,open_options,ARRAY[]::regclass[]);
$$;
COMMENT ON FUNCTION mirror.register_file_source(text,text,text,text) IS 'Administrator file registration retaining the original public defaults and invoker permissions. Delegates vector GDAL discovery to shared naming/finalization and GeoTIFF to the unchanged bounded decoder. Returns source adapter regclasses, metadata only; call store_layer to ingest. Unsupported files, collisions or invalid paths roll back the caller transaction. Example: SELECT * FROM mirror.register_file_source(''roads'',''/source-files/roads.gpkg'');';

CREATE OR REPLACE FUNCTION mirror.protect_metadata() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog SET extra_float_digits=3 AS $$
DECLARE compared_new mirror.registry%ROWTYPE;
BEGIN
  IF TG_OP='TRUNCATE' THEN RAISE EXCEPTION 'Metadata cannot be truncated.'; END IF;
  IF TG_TABLE_NAME = 'registry' AND TG_OP <> 'DELETE' THEN
   IF NEW.storage_mode='external_file' AND NEW.file_txn IS NOT NULL THEN
    IF NOT EXISTS(SELECT FROM mirror.import i JOIN mirror.registry r ON r.row_id=i.registry_row_id
      WHERE i.import_id=NEW.import_id AND i.status='accepted'
        AND r.source_name=NEW.source_name AND r.layer_name=NEW.layer_name AND r.storage_mode='external_file') THEN
      RAISE EXCEPTION 'File versions require an accepted import for their logical dataset.';
    END IF;
   END IF;
  END IF;
  IF TG_OP='INSERT' THEN RETURN NEW; END IF;
  IF TG_TABLE_NAME = 'import' THEN
    IF OLD.status = 'accepted' THEN RAISE EXCEPTION 'Accepted imports are immutable.'; END IF;
  ELSIF TG_TABLE_NAME = 'source_columns' THEN
    RAISE EXCEPTION 'Schema definitions are immutable.';
  ELSIF OLD.storage_mode = 'external_file' AND OLD.file_txn IS NOT NULL THEN
    IF TG_OP='DELETE' THEN
      RAISE EXCEPTION 'Accepted file references are immutable except for system-time closure and retirement.';
    END IF;
    -- Mask only allowed operational changes in a local copy. Native row output
    -- preserves extent geometry without invoking its implicit GeoJSON cast.
    compared_new := NEW;
    compared_new.file_txn := OLD.file_txn;
    compared_new.last_imported_at := OLD.last_imported_at;
    compared_new.retired := OLD.retired;
    IF (compared_new::text COLLATE "C") IS DISTINCT FROM (OLD::text COLLATE "C")
      OR (NEW.file_txn IS DISTINCT FROM OLD.file_txn AND
        (NOT upper_inf(OLD.file_txn) OR NEW.file_txn IS NULL OR upper_inf(NEW.file_txn)
          OR lower(NEW.file_txn) IS DISTINCT FROM lower(OLD.file_txn))) THEN
      RAISE EXCEPTION 'Accepted file references are immutable except for system-time closure and retirement.';
    END IF;
  ELSIF TG_OP = 'UPDATE' AND (NEW.source_name,NEW.layer_name,NEW.storage_mode,NEW.table_base) IS DISTINCT FROM
    (OLD.source_name,OLD.layer_name,OLD.storage_mode,OLD.table_base) THEN
    RAISE EXCEPTION 'Registry identities and physical table bases cannot be repurposed.';
  END IF;
  IF TG_TABLE_NAME='registry' AND TG_OP='UPDATE' THEN
    IF OLD.storage_mode='rows' AND (OLD.stable_key IS DISTINCT FROM NEW.stable_key OR OLD.coverage IS DISTINCT FROM NEW.coverage)
      AND EXISTS(SELECT FROM mirror.import WHERE registry_row_id=OLD.row_id AND status='accepted') THEN
      RAISE EXCEPTION 'Stable keys and registered dataset scope cannot change after acceptance; register a distinct dataset.';
    END IF;
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;
COMMENT ON FUNCTION mirror.protect_metadata() IS 'Integrity trigger for metadata writes by DBAs: rejects edits/deletion of accepted imports and schema definitions, registered physical-base changes and rewrites of accepted file state, comparing native row output without GeoJSON conversion of extent. Returns allowed NEW/OLD row. Example firing the trigger: UPDATE mirror.import SET data_revision_at = now() WHERE status = ''accepted''; -- rejected.';
CREATE OR REPLACE FUNCTION mirror.store_layer(source_name text, layer_name text,
  review boolean DEFAULT false, file_path text DEFAULT NULL, file_format text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog SET TimeZone='UTC' AS $$
DECLARE
  entry mirror.registry%ROWTYPE; attempt bigint; staging text; source_oid oid; stored_oid oid;
  attr record; captured_revision bigint; errors text[] := '{}'; failures text[] := '{}';
  null_test text; key_expression text; old_counts bigint[]; new_counts bigint[];
  count_expressions text; names text[]; i integer; invalid boolean; raster_changed boolean;
BEGIN
  IF review IS NULL THEN RAISE EXCEPTION 'review must be true or false.'; END IF;
  SELECT r.* INTO STRICT entry FROM mirror.registry r
  WHERE r.source_name = store_layer.source_name AND r.layer_name = store_layer.layer_name
    AND NOT r.retired AND (r.file_txn IS NULL OR upper_inf(r.file_txn)) FOR UPDATE;
  IF EXISTS (SELECT FROM mirror.import WHERE registry_row_id = entry.row_id AND status = 'staged') THEN
    RAISE EXCEPTION 'Accept or reject the pending import before fetching again.';
  END IF;
  INSERT INTO mirror.import(registry_row_id,staging_table,key_columns,manual_review,source_location,coverage)
  VALUES(entry.row_id,'pending',entry.stable_key,review,
    CASE WHEN entry.storage_mode='external_file' THEN coalesce(file_path,entry.source_url) ELSE entry.source_url END,
    entry.coverage) RETURNING import_id INTO attempt;
  staging := CASE WHEN entry.storage_mode = 'rows' THEN entry.table_base || '_staging' ELSE mirror.object_base(entry.source_name,entry.layer_name) || '_staging' END;
  UPDATE mirror.import SET staging_table = staging WHERE import_id = attempt;

  -- Subtransaction makes a failed read inspectable without leaving half a cache.
  BEGIN
    IF entry.storage_mode = 'external_file' THEN
      EXECUTE format('CREATE TABLE mirror.%I AS SELECT $1::text AS file_path, $2::text AS file_format,
        $3::text AS path_namespace, e.* FROM mirror.file_evidence($1) e', staging)
        USING coalesce(file_path,entry.source_url),coalesce(file_format,entry.file_format),entry.path_namespace;
    ELSE
      IF file_path IS NOT NULL OR file_format IS NOT NULL THEN RAISE EXCEPTION 'File overrides require external_file storage.'; END IF;
      source_oid := to_regclass(format('mirror.%I',entry.table_base || '_source'));
      IF source_oid IS NULL THEN RAISE EXCEPTION 'Source adapter is missing.'; END IF;
      EXECUTE format('CREATE TABLE mirror.%I AS SELECT * FROM %s',staging,source_oid::regclass);
      -- The registration row lock serializes capture/reuse for this dataset.
      WITH incoming AS MATERIALIZED (
        SELECT a.attname::text AS column_name,a.attnum::integer AS ordinal,
          a.atttypid AS type_oid,a.atttypmod AS type_modifier,a.attcollation AS collation_oid,
          format_type(a.atttypid,a.atttypmod) AS type_name,
          col_description(source_oid,sa.attnum) AS description,
          CASE WHEN w.fdwname='ogr_fdw' AND lower(sa.attname)='fid'
              AND sa.atttypid IN ('int4'::regtype,'int8'::regtype) THEN NULL
            WHEN sc.relkind='v' THEN NULL
            ELSE coalesce(mapping.option_value,sa.attname::text) END AS source_column_name
        FROM pg_attribute a
        LEFT JOIN pg_attribute sa ON sa.attrelid=source_oid AND sa.attname=a.attname AND NOT sa.attisdropped
        LEFT JOIN pg_class sc ON sc.oid=source_oid
        LEFT JOIN pg_foreign_table sf ON sf.ftrelid=source_oid
        LEFT JOIN pg_foreign_server ss ON ss.oid=sf.ftserver
        LEFT JOIN pg_foreign_data_wrapper w ON w.oid=ss.srvfdw
        LEFT JOIN LATERAL (SELECT option_value FROM pg_options_to_table(sa.attfdwoptions) WHERE option_name='column_name') mapping ON true
        WHERE a.attrelid=to_regclass(format('mirror.%I',staging)) AND a.attnum>0 AND NOT a.attisdropped
      ), matching AS (
        SELECT DISTINCT c.structure_version FROM mirror.source_columns c
        WHERE c.registry_row_id=entry.row_id AND NOT EXISTS (
          (SELECT column_name,ordinal,type_oid,type_modifier,collation_oid,type_name,description,source_column_name FROM incoming
           EXCEPT SELECT column_name,ordinal,type_oid,type_modifier,collation_oid,type_name,description,source_column_name
           FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=c.structure_version)
          UNION ALL
          (SELECT column_name,ordinal,type_oid,type_modifier,collation_oid,type_name,description,source_column_name
           FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=c.structure_version
           EXCEPT SELECT column_name,ordinal,type_oid,type_modifier,collation_oid,type_name,description,source_column_name FROM incoming)
        )
      ), chosen AS (
        SELECT coalesce((SELECT min(structure_version) FROM matching),
          (SELECT coalesce(max(structure_version),0)+1 FROM mirror.source_columns WHERE registry_row_id=entry.row_id)) AS version,
          NOT EXISTS(SELECT FROM matching) AS is_new
      ), inserted AS (
        INSERT INTO mirror.source_columns(registry_row_id,structure_version,column_name,ordinal,type_oid,type_modifier,collation_oid,type_name,description,source_column_name)
        SELECT entry.row_id,chosen.version,incoming.* FROM incoming CROSS JOIN chosen WHERE chosen.is_new
      )
      SELECT version INTO captured_revision FROM chosen;
      UPDATE mirror.import SET structure_version = captured_revision WHERE import_id = attempt;
    END IF;

  EXCEPTION WHEN OTHERS THEN
    UPDATE mirror.import SET status='failed',staging_table=NULL,validation_errors=ARRAY[SQLERRM] WHERE import_id=attempt;
    RAISE WARNING 'Import % failed: %',attempt,SQLERRM;
    RETURN;
  END;
  -- Advertised WFS metadata is not reliably associated with downloaded feature bytes.
  -- Keep data_revision_at NULL until an adapter can provide that association.
  IF entry.storage_mode = 'rows' THEN
    IF entry.stable_key IS NULL OR cardinality(entry.stable_key) = 0
      OR EXISTS (SELECT FROM unnest(entry.stable_key) k GROUP BY k HAVING count(*) > 1)
      OR EXISTS (SELECT FROM unnest(entry.stable_key) k WHERE k IS NULL OR NOT EXISTS
        (SELECT FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=captured_revision AND column_name=k)) THEN
      errors := array_append(errors,'Configure nonempty, distinct stable_key source columns before ingestion.');
    ELSIF EXISTS (SELECT FROM mirror.source_columns c JOIN pg_type t ON t.oid=c.type_oid
      WHERE c.registry_row_id=entry.row_id AND c.structure_version=captured_revision
        AND c.column_name=ANY(entry.stable_key)
        AND (t.oid IN ('public.geometry'::regtype,'public.geography'::regtype,'public.raster'::regtype)
          OR t.typelem IN ('public.geometry'::regtype,'public.geography'::regtype,'public.raster'::regtype)
          OR t.typbasetype IN ('public.geometry'::regtype,'public.geography'::regtype,'public.raster'::regtype))) THEN
      errors := array_append(errors,'Stable keys must use nonspatial identifier columns, not geometry, geography or raster.');
    ELSE
      SELECT string_agg(format('%I IS NULL',k),' OR ' ORDER BY n),
        'jsonb_build_array(' || string_agg(format('%I',k),',' ORDER BY n) || ')::text'
      INTO null_test,key_expression FROM unnest(entry.stable_key) WITH ORDINALITY u(k,n);
      EXECUTE format('SELECT EXISTS(SELECT FROM mirror.%I WHERE %s) OR EXISTS(SELECT FROM mirror.%I GROUP BY %s HAVING count(*)>1)',staging,null_test,staging,key_expression) INTO invalid;
      IF invalid THEN errors := array_append(errors,'Stable keys must be non-NULL and unique.'); END IF;
    END IF;
    IF EXISTS (SELECT FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=captured_revision
      AND column_name IN ('row_id','utt_txn','import_id','utt_key')) THEN
      errors := array_append(errors,'Source columns collide with row_id/utt_txn/import_id/utt_key; explicitly rename in the source adapter.');
    END IF;
    stored_oid := to_regclass(format('mirror.%I',entry.stored_table));
    IF stored_oid IS NOT NULL THEN
      FOR attr IN SELECT * FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=captured_revision LOOP
        IF EXISTS (SELECT FROM pg_attribute WHERE attrelid=stored_oid AND attname=attr.column_name AND NOT attisdropped
          AND (atttypid,atttypmod,attcollation) IS DISTINCT FROM (attr.type_oid,attr.type_modifier,attr.collation_oid)) THEN
          errors := array_append(errors,format('Incompatible type change for %I: use a new source column or distinct dataset.',attr.column_name));
        END IF;
      END LOOP;
      SELECT string_agg(format('count(*)-count(%I)',column_name),',' ORDER BY ordinal),array_agg(column_name ORDER BY ordinal)
      INTO count_expressions,names FROM mirror.source_columns sr WHERE registry_row_id=entry.row_id AND sr.structure_version=captured_revision
        AND EXISTS(SELECT FROM pg_attribute WHERE attrelid=stored_oid AND attname=column_name AND NOT attisdropped);
      IF count_expressions IS NOT NULL THEN
        EXECUTE format('SELECT ARRAY[count(*),%s] FROM mirror.%I WHERE upper_inf(utt_txn)',count_expressions,entry.stored_table) INTO old_counts;
        EXECUTE format('SELECT ARRAY[count(*),%s] FROM mirror.%I',count_expressions,staging) INTO new_counts;
        FOR i IN 1..cardinality(old_counts) LOOP
          IF abs(new_counts[i]::numeric-old_counts[i])*100 > old_counts[i]::numeric*entry.change_threshold_percent THEN
            failures := array_append(failures,format('%s: %s -> %s',CASE WHEN i=1 THEN 'rows' ELSE 'NULLs in '||names[i-1] END,old_counts[i],new_counts[i]));
          END IF;
        END LOOP;
      END IF;
    END IF;

    IF EXISTS(SELECT FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=captured_revision AND type_oid='public.raster'::regtype) THEN
      EXECUTE format('SELECT NOT EXISTS(SELECT FROM mirror.%I) OR EXISTS(SELECT FROM mirror.%I WHERE rid IS NULL OR rast IS NULL
        OR public.ST_Width(rast)<1 OR public.ST_Height(rast)<1 OR public.ST_NumBands(rast)<1)
        OR EXISTS(SELECT FROM mirror.%I t CROSS JOIN LATERAL public.ST_BandMetadata(t.rast,ARRAY[]::integer[]) b WHERE b.isoutdb)',staging,staging,staging) INTO invalid;
      IF invalid THEN errors := array_append(errors,'Raster requires nonempty in-database tiles.'); END IF;
      IF stored_oid IS NOT NULL AND cardinality(errors)=0 THEN
        EXECUTE format('SELECT EXISTS(SELECT FROM (SELECT * FROM mirror.%I WHERE upper_inf(utt_txn)) o
          FULL JOIN mirror.%I n USING(rid) WHERE o.rid IS NULL OR n.rid IS NULL
          OR public.ST_Metadata(o.rast) IS DISTINCT FROM public.ST_Metadata(n.rast)
          OR ARRAY(SELECT (b.pixeltype,b.nodatavalue)::text FROM public.ST_BandMetadata(o.rast,ARRAY[]::integer[]) b ORDER BY b.bandnum)
             IS DISTINCT FROM ARRAY(SELECT (b.pixeltype,b.nodatavalue)::text FROM public.ST_BandMetadata(n.rast,ARRAY[]::integer[]) b ORDER BY b.bandnum))',entry.stored_table,staging) INTO raster_changed;
        IF raster_changed THEN failures := array_append(failures,'Raster grid/band metadata changed.');
        ELSE
          EXECUTE format('WITH o AS (SELECT band,sum(public.ST_Count(rast,band,true)) pixels FROM mirror.%I
            CROSS JOIN LATERAL generate_series(1,public.ST_NumBands(rast)) band WHERE upper_inf(utt_txn) GROUP BY band),
            n AS (SELECT band,sum(public.ST_Count(rast,band,true)) pixels FROM mirror.%I
            CROSS JOIN LATERAL generate_series(1,public.ST_NumBands(rast)) band GROUP BY band)
            SELECT EXISTS(SELECT FROM o JOIN n USING(band) WHERE abs(n.pixels-o.pixels)*100 > o.pixels*$1)',entry.stored_table,staging)
            INTO raster_changed USING entry.change_threshold_percent;
          IF raster_changed THEN failures := array_append(failures,'Raster valid-pixel counts exceed threshold.'); END IF;
        END IF;
      END IF;
    END IF;
  END IF;
  UPDATE mirror.import SET validation_errors=errors,threshold_failures=failures WHERE import_id=attempt;
  IF review OR cardinality(errors)>0 OR cardinality(failures)>0 THEN
    RAISE NOTICE 'Import % retained in mirror.%: validation %, thresholds %. Accept or reject explicitly.',attempt,staging,errors,failures;
  ELSE
    BEGIN
      PERFORM mirror.accept_layer(source_name,layer_name,true);
    EXCEPTION WHEN OTHERS THEN
      UPDATE mirror.import SET validation_errors=array_append(validation_errors,SQLERRM) WHERE import_id=attempt;
      RAISE WARNING 'Import % remains staged after publication failed: %',attempt,SQLERRM;
    END;
  END IF;
END;
$$;
COMMENT ON FUNCTION mirror.store_layer(text,text,boolean,text,text) IS 'DBA staging entry point for row adapters and native-file registry datasets. Returns void; caches one snapshot/manifest and import evidence. Invalid data/threshold failures remain staged, read failures are recorded failed, and accepted state stays unchanged. Automatically accepts valid threshold-passing data unless review=true. file_path/file_format override only the next native-file manifest. Every row import is a full snapshot of the registered source scope; accepting it closes missing source versions. Partial/delta imports are unsupported. Threshold failures retain staging for explicit review. Revision remains NULL without reliable snapshot association. Example: SELECT mirror.store_layer(''berlin_alkis'',''alkis:bezirk'',review=>true); Native replacement: SELECT mirror.store_layer(''climate'',''temperature'',file_path=>''/source-files/climate/v2.nc'');';
CREATE OR REPLACE FUNCTION mirror.accept_layer(source_name text,layer_name text,
  automatic boolean DEFAULT false)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog SET TimeZone='UTC' SET extra_float_digits=3 AS $$
DECLARE
  entry mirror.registry%ROWTYPE; pending mirror.import%ROWTYPE; stage_oid oid; history_oid oid;
  evidence record; manifest record; attr record; columns_sql text; source_columns text; old_columns text;
  key_sql text; null_sql text; invalid boolean; at_time timestamptz; new_registry bigint;
  changed_sql text; schema_changed_imports bigint[];
BEGIN
  SELECT r.* INTO STRICT entry FROM mirror.registry r WHERE r.source_name=accept_layer.source_name
    AND r.layer_name=accept_layer.layer_name AND NOT r.retired
    AND (r.file_txn IS NULL OR upper_inf(r.file_txn)) FOR UPDATE;
  SELECT * INTO STRICT pending FROM mirror.import WHERE registry_row_id=entry.row_id AND status='staged' FOR UPDATE;
  IF automatic AND (pending.manual_review OR cardinality(pending.validation_errors)>0 OR cardinality(pending.threshold_failures)>0) THEN
    RAISE EXCEPTION 'Import requires manual review or validation repair.';
  END IF;
  stage_oid := to_regclass(format('mirror.%I',pending.staging_table));
  IF stage_oid IS NULL THEN RAISE EXCEPTION 'Staging cache is missing.'; END IF;
  EXECUTE format('LOCK TABLE %s IN ACCESS EXCLUSIVE MODE',stage_oid::regclass);
  at_time := clock_timestamp();
  IF entry.storage_mode='external_file' THEN
    EXECUTE format('SELECT count(*)<>1 FROM %s',stage_oid::regclass) INTO invalid;
    IF invalid THEN RAISE EXCEPTION 'File manifest requires exactly one file.'; END IF;
    EXECUTE format('SELECT * FROM %s',stage_oid::regclass) INTO manifest;
    SELECT * INTO evidence FROM mirror.file_evidence(manifest.file_path);
    IF (evidence.file_size,evidence.file_checksum) IS DISTINCT FROM (manifest.file_size,manifest.file_checksum)
      OR manifest.file_format IS NULL OR btrim(manifest.file_format)='' OR manifest.path_namespace IS DISTINCT FROM entry.path_namespace THEN
      RAISE EXCEPTION 'Staged file changed or manifest is invalid; reject and stage again.';
    END IF;
    UPDATE mirror.import SET status='accepted',staging_table=NULL,accepted_at=at_time,
      acceptance_method=CASE WHEN automatic THEN 'automatic' ELSE 'manual' END,validation_errors='{}'
    WHERE import_id=pending.import_id;
    IF entry.file_txn IS NULL THEN
      UPDATE mirror.registry SET source_url=manifest.file_path,file_format=manifest.file_format,
        file_size=manifest.file_size,file_checksum=manifest.file_checksum,checksum_algorithm='sha256-chain-1m-v1',
        file_txn=tstzrange(at_time,NULL,'[)'),import_id=pending.import_id,last_imported_at=at_time WHERE row_id=entry.row_id;
    ELSIF (entry.source_url,entry.file_format,entry.file_size,entry.file_checksum) IS DISTINCT FROM
      (manifest.file_path,manifest.file_format,manifest.file_size,manifest.file_checksum) THEN
      UPDATE mirror.registry SET file_txn=tstzrange(lower(file_txn),at_time,'[)') WHERE row_id=entry.row_id;
      INSERT INTO mirror.registry(source_name,layer_name,source_type,storage_mode,source_url,import_scope,
        registered_at,last_imported_at,title,description,fees,access_constraints,source_owner,coverage,extent,file_format,path_namespace,
        file_size,file_checksum,checksum_algorithm,file_txn,import_id,change_threshold_percent)
      VALUES(entry.source_name,entry.layer_name,'file','external_file',manifest.file_path,entry.import_scope,
        entry.registered_at,at_time,entry.title,entry.description,entry.fees,entry.access_constraints,entry.source_owner,entry.coverage,entry.extent,
        manifest.file_format,entry.path_namespace,manifest.file_size,manifest.file_checksum,'sha256-chain-1m-v1',
        tstzrange(at_time,NULL,'[)'),pending.import_id,entry.change_threshold_percent);
    ELSE
      UPDATE mirror.registry SET last_imported_at=at_time WHERE row_id=entry.row_id;
    END IF;
  ELSE
    IF pending.key_columns IS DISTINCT FROM entry.stable_key OR EXISTS(
      SELECT FROM mirror.import WHERE registry_row_id=entry.row_id AND status='accepted'
        AND key_columns IS DISTINCT FROM pending.key_columns) THEN
      RAISE EXCEPTION 'Stable-key definitions cannot change across accepted history or pending staging. Reject and re-stage if not yet accepted.';
    END IF;
    -- Validate the captured layout, never today's remote adapter definition.
    IF EXISTS(
      (SELECT attname::text,attnum::integer,atttypid,atttypmod,attcollation FROM pg_attribute WHERE attrelid=stage_oid AND attnum>0 AND NOT attisdropped
       EXCEPT SELECT column_name,ordinal,type_oid,type_modifier,collation_oid FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=pending.structure_version)
      UNION ALL
      (SELECT column_name,ordinal,type_oid,type_modifier,collation_oid FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=pending.structure_version
       EXCEPT SELECT attname::text,attnum::integer,atttypid,atttypmod,attcollation FROM pg_attribute WHERE attrelid=stage_oid AND attnum>0 AND NOT attisdropped)) THEN
      RAISE EXCEPTION 'Staged layout differs from captured schema.';
    END IF;
    IF entry.stable_key IS NULL OR cardinality(entry.stable_key)=0
      OR EXISTS(SELECT FROM unnest(entry.stable_key) k GROUP BY k HAVING count(*)>1)
      OR EXISTS(SELECT FROM unnest(entry.stable_key) k WHERE k IS NULL OR NOT EXISTS(SELECT FROM pg_attribute WHERE attrelid=stage_oid AND attname=k AND NOT attisdropped)) THEN
      RAISE EXCEPTION 'Configure valid distinct stable-key columns.';
    END IF;
    IF EXISTS (SELECT FROM pg_attribute a JOIN pg_type t ON t.oid=a.atttypid
      WHERE a.attrelid=stage_oid AND a.attnum>0 AND NOT a.attisdropped
        AND a.attname=ANY(entry.stable_key)
        AND (t.oid IN ('public.geometry'::regtype,'public.geography'::regtype,'public.raster'::regtype)
          OR t.typelem IN ('public.geometry'::regtype,'public.geography'::regtype,'public.raster'::regtype)
          OR t.typbasetype IN ('public.geometry'::regtype,'public.geography'::regtype,'public.raster'::regtype))) THEN
      RAISE EXCEPTION 'Stable keys must use nonspatial identifier columns, not geometry, geography or raster.';
    END IF;
    IF EXISTS(SELECT FROM pg_attribute WHERE attrelid=stage_oid AND attnum>0 AND attname IN ('row_id','utt_txn','import_id','utt_key')) THEN
      RAISE EXCEPTION 'Reserved metadata column collision; explicitly rename in adapter.';
    END IF;
    SELECT string_agg(format('s.%I IS NULL',k),' OR ' ORDER BY n),
      'jsonb_build_array(' || string_agg(format('s.%I',k),',' ORDER BY n) || ')::text'
      INTO null_sql,key_sql FROM unnest(entry.stable_key) WITH ORDINALITY u(k,n);
    EXECUTE format('SELECT EXISTS(SELECT FROM %s s WHERE %s) OR EXISTS(SELECT FROM %s s GROUP BY %s HAVING count(*)>1)',stage_oid::regclass,null_sql,stage_oid::regclass,key_sql) INTO invalid;
    IF invalid THEN RAISE EXCEPTION 'Stable keys must be non-NULL and unique.'; END IF;
    -- Raster structure is an integrity boundary, even on manual acceptance.
    IF EXISTS(SELECT FROM pg_attribute WHERE attrelid=stage_oid AND atttypid='public.raster'::regtype AND NOT attisdropped) THEN
      EXECUTE format('SELECT NOT EXISTS(SELECT FROM %s) OR EXISTS(SELECT FROM %s WHERE rid IS NULL OR rast IS NULL
        OR public.ST_Width(rast)<1 OR public.ST_Height(rast)<1 OR public.ST_NumBands(rast)<1)
        OR EXISTS(SELECT FROM %s t CROSS JOIN LATERAL public.ST_BandMetadata(t.rast,ARRAY[]::integer[]) b WHERE b.isoutdb)',stage_oid::regclass,stage_oid::regclass,stage_oid::regclass) INTO invalid;
      IF invalid THEN RAISE EXCEPTION 'Raster requires nonempty in-database tiles.'; END IF;
    END IF;
    SELECT string_agg(format('%I',column_name),',' ORDER BY ordinal),
      string_agg(format('s.%I',column_name),',' ORDER BY ordinal),string_agg(format('h.%I',column_name),',' ORDER BY ordinal)
      INTO columns_sql,source_columns,old_columns FROM mirror.source_columns
      WHERE registry_row_id=entry.row_id AND structure_version=pending.structure_version;
    history_oid := to_regclass(format('mirror.%I',entry.stored_table));
    IF history_oid IS NULL THEN
      EXECUTE format('CREATE TABLE mirror.%I AS SELECT * FROM %s WITH NO DATA',entry.stored_table,stage_oid::regclass);
      EXECUTE format('ALTER TABLE mirror.%I ADD COLUMN row_id bigint GENERATED ALWAYS AS IDENTITY (SEQUENCE NAME mirror.%I),
        ADD COLUMN utt_txn tstzrange NOT NULL, ADD COLUMN import_id bigint NOT NULL,
        ADD COLUMN utt_key text NOT NULL,
        ADD CONSTRAINT %I PRIMARY KEY(row_id),
        ADD CONSTRAINT %I FOREIGN KEY(import_id) REFERENCES mirror.import(import_id),
        ADD CONSTRAINT %I CHECK(NOT isempty(utt_txn) AND NOT lower_inf(utt_txn) AND isfinite(lower(utt_txn))
          AND lower_inc(utt_txn) AND NOT upper_inc(utt_txn) AND (upper_inf(utt_txn) OR isfinite(upper(utt_txn)))),
        ADD CONSTRAINT %I EXCLUDE USING gist(utt_key WITH =,utt_txn WITH &&)',entry.stored_table,
        entry.table_base||'_row_id_seq',
        entry.table_base||'_identity',
        entry.table_base||'_import_link',
        entry.table_base||'_system_time',
        entry.table_base||'_key_time');
      EXECUTE format('CREATE TRIGGER protect_history BEFORE INSERT OR UPDATE OR DELETE ON mirror.%I FOR EACH ROW EXECUTE FUNCTION mirror.protect_history(%L)',entry.stored_table,entry.row_id::text);
      EXECUTE format('CREATE TRIGGER protect_history_truncate BEFORE TRUNCATE ON mirror.%I EXECUTE FUNCTION mirror.protect_history()',entry.stored_table);
      EXECUTE format('CREATE INDEX %I ON mirror.%I(utt_key) WHERE upper_inf(utt_txn)',
        entry.table_base||'_current_key',entry.stored_table);
      history_oid := to_regclass(format('mirror.%I',entry.stored_table));
    ELSE
      EXECUTE format('LOCK TABLE %s IN SHARE ROW EXCLUSIVE MODE',history_oid::regclass);
      -- Keys cannot silently change once history exists.
      EXECUTE format('SELECT EXISTS(SELECT FROM %s s WHERE jsonb_build_array(%s)::text IS DISTINCT FROM s.utt_key)',history_oid::regclass,
        (SELECT string_agg(format('s.%I',k),',' ORDER BY n) FROM unnest(entry.stable_key) WITH ORDINALITY u(k,n))) INTO invalid;
      IF invalid THEN RAISE EXCEPTION 'Stable-key definition differs from existing history.'; END IF;
      FOR attr IN SELECT * FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=pending.structure_version LOOP
        IF EXISTS(SELECT FROM pg_attribute WHERE attrelid=history_oid AND attname=attr.column_name AND NOT attisdropped) THEN
          IF EXISTS(SELECT FROM pg_attribute WHERE attrelid=history_oid AND attname=attr.column_name AND (atttypid,atttypmod,attcollation) IS DISTINCT FROM (attr.type_oid,attr.type_modifier,attr.collation_oid)) THEN
            RAISE EXCEPTION 'Incompatible type/collation change for %. Use a new column or dataset.',attr.column_name;
          END IF;
        ELSE
          EXECUTE format('ALTER TABLE %s ADD COLUMN %I %s%s',history_oid::regclass,attr.column_name,attr.type_name,
            CASE WHEN attr.collation_oid=0 THEN '' ELSE ' COLLATE '||attr.collation_oid::regcollation::text END);
        END IF;
      END LOOP;
    END IF;
    -- Import state and all new versions commit together; guards require accepted status.
    UPDATE mirror.import SET status='accepted',staging_table=NULL,accepted_at=at_time,
      acceptance_method=CASE WHEN automatic THEN 'automatic' ELSE 'manual' END,validation_errors='{}'
      WHERE import_id=pending.import_id;
    -- Equal definitions share a structure version, so compare references directly.
    SELECT array_agg(i.import_id) INTO schema_changed_imports FROM mirror.import i
    WHERE i.registry_row_id=entry.row_id AND i.status='accepted'
      AND i.structure_version<>pending.structure_version;
    -- Native row output retains exact geometry/raster state, NULLs and typed
    -- source values. Whole-row JSON would invoke the GeoJSON cast, which rejects
    -- MultiSurface and can round coordinates on otherwise supported geometries.
    changed_sql := format('((ROW(%s)::text COLLATE "C") IS DISTINCT FROM (ROW(%s)::text COLLATE "C") OR h.import_id=ANY($2))',old_columns,source_columns);
    EXECUTE format('UPDATE %s h SET utt_txn=tstzrange(lower(h.utt_txn),$1,''[)'')
      FROM %s s WHERE upper_inf(h.utt_txn) AND h.utt_key=%s AND %s',
      history_oid::regclass,stage_oid::regclass,key_sql,changed_sql) USING at_time,schema_changed_imports;
    -- Acceptance publishes a full snapshot: absence closes current source history.
    EXECUTE format('UPDATE %s h SET utt_txn=tstzrange(lower(h.utt_txn),$1,''[)'')
      WHERE upper_inf(h.utt_txn) AND NOT EXISTS(SELECT FROM %s s WHERE h.utt_key=%s)',
      history_oid::regclass,stage_oid::regclass,key_sql) USING at_time;
    EXECUTE format('INSERT INTO %s(%s,utt_key,utt_txn,import_id)
      SELECT %s,%s,tstzrange($1,NULL,''[)''),$2 FROM %s s
      WHERE NOT EXISTS(SELECT FROM %s h WHERE h.utt_key=%s AND upper_inf(h.utt_txn))',history_oid::regclass,columns_sql,source_columns,key_sql,stage_oid::regclass,history_oid::regclass,key_sql)
      USING at_time,pending.import_id;
    -- Recreate only the derived current view when columns are removed/reordered.
    IF to_regclass(format('mirror.%I',entry.table_base)) IS NOT NULL AND EXISTS(
      (SELECT attname::text,atttypid,atttypmod,attnum::integer FROM pg_attribute
        WHERE attrelid=to_regclass(format('mirror.%I',entry.table_base)) AND attnum>0 AND NOT attisdropped
       EXCEPT SELECT column_name,type_oid,type_modifier,ordinal FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=pending.structure_version)
    ) THEN
      EXECUTE format('DROP VIEW mirror.%I RESTRICT',entry.table_base);
    END IF;
    EXECUTE format('CREATE OR REPLACE VIEW mirror.%I WITH (security_invoker=true) AS SELECT %s FROM %s WHERE upper_inf(utt_txn)',entry.table_base,columns_sql,history_oid::regclass);
    FOR attr IN SELECT * FROM mirror.source_columns WHERE registry_row_id=entry.row_id AND structure_version=pending.structure_version LOOP
      IF attr.type_oid='public.geometry'::regtype AND NOT EXISTS(SELECT FROM pg_index WHERE indrelid=history_oid AND indkey[0]=(SELECT attnum FROM pg_attribute WHERE attrelid=history_oid AND attname=attr.column_name) AND indisvalid) THEN
        EXECUTE format('CREATE INDEX %I ON %s USING gist(%I)',
          mirror.identifier_name(entry.table_base||'_'||attr.column_name,48)||'_geometry_index',history_oid::regclass,attr.column_name);
      ELSIF attr.type_oid='public.raster'::regtype AND NOT EXISTS(SELECT FROM pg_index WHERE indrelid=history_oid AND indexprs IS NOT NULL) THEN
        EXECUTE format('CREATE INDEX %I ON %s USING gist(public.ST_ConvexHull(%I))',
          mirror.identifier_name(entry.table_base||'_'||attr.column_name,50)||'_raster_index',history_oid::regclass,attr.column_name);
      END IF;
    END LOOP;

    EXECUTE format('ANALYZE %s',history_oid::regclass);
    UPDATE mirror.registry SET last_imported_at=at_time,
      extent=mirror.layer_extent(to_regclass(format('mirror.%I',entry.table_base))) WHERE row_id=entry.row_id;
  END IF;
  EXECUTE format('DROP TABLE %s',stage_oid::regclass);
END;
$$;
COMMENT ON FUNCTION mirror.accept_layer(text,text,boolean) IS 'DBA acceptance of cached staging without re-fetch. Revalidates captured layout, keys and raster integrity or exact native-file checksum. Closes changed and missing source versions from the full snapshot and inserts replacements at one timestamp; no-ops still record immutable imports. Manual acceptance overrides thresholds only. External-file reference versions remain in registry. Returns void; exceptions roll back publication and retain staging. Example: SELECT mirror.accept_layer(''berlin_alkis'',''alkis:bezirk''); automatic=true is reserved for validated automatic staging.';

ALTER TABLE utt_pkg.schema_migrations
  ADD COLUMN execution_mode text NOT NULL DEFAULT 'migration'
    CHECK (execution_mode IN ('init', 'migration'));
COMMENT ON TABLE utt_pkg.schema_migrations IS 'UTT implementation history. Fresh initialization records incorporated changes as init; dbmate records incremental execution as migration. Not automatic schema verification. Developers read only.';
COMMENT ON COLUMN utt_pkg.schema_migrations.applied_at IS 'Time this history entry was recorded during initialization or migration, not when each incorporated change was originally developed. Rolls back with a failed transaction.';
COMMENT ON COLUMN utt_pkg.schema_migrations.execution_mode IS 'init: changes incorporated through canonical initialization SQL; migration: executed through dbmate. Default migration lets dbmate insert only version. Existing recorded migrations retain migration mode.';

-- migrate:down
DO $$ BEGIN
  RAISE EXCEPTION 'UTT v0.1.1 cannot be reversed automatically after recording source metadata and creating history objects. Restore a backup or apply a reviewed forward migration.';
END $$;
