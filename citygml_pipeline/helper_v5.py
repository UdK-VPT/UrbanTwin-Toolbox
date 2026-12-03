"""
Helpers for the CityGML ETL against 3DCityDB v5 (citydb-tool).

"""
import os
import re
import json
import hashlib
import logging
import subprocess
import time
from collections import namedtuple
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote

import geopandas as gpd
import psycopg2
from psycopg2.extras import execute_batch
import requests
from dotenv import load_dotenv
from lxml import etree

# =====================================================
# CONFIGURATION (3DCityDB v5)
# =====================================================

load_dotenv("db_v5.env", override=True)

DB_HOST = os.getenv("CITYDB_HOST")
DB_PORT = os.getenv("CITYDB_PORT")
DB_NAME = os.getenv("CITYDB_DATABASE")
DB_SCHEMA = os.getenv("CITYDB_SCHEMA", "citydb")
DB_USER = os.getenv("CITYDB_USER")
DB_PASSWORD = os.getenv("CITYDB_PASSWORD")
AOI_METADATA_SRID = int(os.getenv("AOI_METADATA_SRID", "25832"))
CITYDB_TOOL_CMD = os.getenv("CITYDB_TOOL_CMD")

# Schema for the pipeline's own tables (import_batch, fingerprints, change log, views).
# Created automatically if missing. Used unquoted in SQL, so it must be a plain identifier.
METADATA_SCHEMA = os.getenv("METADATA_SCHEMA", "metadata").strip()
if not re.fullmatch(r"[a-z_][a-z0-9_]*", METADATA_SCHEMA):
    raise ValueError(
        f"METADATA_SCHEMA={METADATA_SCHEMA!r} is not a valid schema name "
        "(use lowercase letters, digits and underscores, not starting with a digit)"
    )

# Coordinates are snapped to this grid (in CRS units, metres for EPSG:25832) before hashing
GEOMETRY_HASH_PRECISION = float(os.getenv("GEOMETRY_HASH_PRECISION", "0.001"))

TEMP_FOLDER = Path("temp")
TEMP_FOLDER.mkdir(exist_ok=True)

LOG_FOLDER = Path("logs")
LOG_FOLDER.mkdir(exist_ok=True)

DOWNLOAD_URL = "https://citygml.hft-stuttgart.de/citygml"

logging.basicConfig(
    filename=LOG_FOLDER / "citygml_etl.log",
    level=logging.INFO,
    format="%(asctime)s | %(levelname)s | %(message)s"
)

_root_logger = logging.getLogger()
if not any(type(h) is logging.StreamHandler for h in _root_logger.handlers):
    _console = logging.StreamHandler()
    _console.setLevel(logging.INFO)
    _root_logger.addHandler(_console)

# =====================================================
# DATABASE HELPERS
# =====================================================


def get_db_connection():
    return psycopg2.connect(
        host=DB_HOST,
        port=DB_PORT,
        dbname=DB_NAME,
        user=DB_USER,
        password=DB_PASSWORD,
        # server-side keepalives too, so a session whose client died is cleaned up
        # in minutes (server default 2 h) instead of holding its locks
        options=(f"-c search_path={DB_SCHEMA},public -c tcp_keepalives_idle=60 "
                 "-c tcp_keepalives_interval=15 -c tcp_keepalives_count=4"),
        # TCP keepalives: the connection sits idle while citydb-tool runs (can take
        # tens of minutes); without them firewalls/NAT drop it silently
        keepalives=1,
        keepalives_idle=60,
        keepalives_interval=15,
        keepalives_count=4,
    )


# A run takes hours (download, hashing, citydb-tool), so no connection is held
# across it: every database step opens its own short connection through run_db,
# which retries the whole step when the network drops (VPN reconnect, DNS outage).
DB_RETRIES = int(os.getenv("DB_RETRIES", "6"))
DB_RETRY_WAIT = int(os.getenv("DB_RETRY_WAIT", "30"))  # seconds, grows per attempt


def run_db(step, description="database step"):
    """
    Run step(conn) on a fresh connection and commit. If the connection fails
    (connect, query or commit), the step's transaction is discarded and the whole
    step is retried, so a step must be safe to run again from the start.
    """
    for attempt in range(1, DB_RETRIES + 1):
        try:
            conn = get_db_connection()
            try:
                result = step(conn)
                conn.commit()
                return result
            finally:
                conn.close()  # rolls back anything uncommitted
        except (psycopg2.OperationalError, psycopg2.InterfaceError) as ex:
            if attempt == DB_RETRIES:
                raise
            wait = DB_RETRY_WAIT * attempt
            logging.warning(
                f"{description}: database connection failed ({str(ex).strip()}); "
                f"retry {attempt}/{DB_RETRIES - 1} in {wait}s"
            )
            time.sleep(wait)


def _building_count(conn):
    # v5 has no building table: all features live in `feature`,
    # typed via objectclass_id -> objectclass.classname
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT COUNT(*)
            FROM feature f
            JOIN objectclass oc ON oc.id = f.objectclass_id
            WHERE oc.classname = 'Building'
              AND f.termination_date IS NULL
            """
        )
        return cur.fetchone()[0]


def get_building_count():
    return run_db(_building_count, "count buildings")


# =====================================================
# CITYGML DOWNLOAD
# =====================================================


def download_citygml(geometry, output_file):
    wkt_polygon = geometry.wkt
    url = f"{DOWNLOAD_URL}?wktPolygon={quote(wkt_polygon)}"

    logging.info("Downloading CityGML...")

    r = requests.get(url, timeout=1800)
    r.raise_for_status()

    with open(output_file, "wb") as f:
        f.write(r.content)

    filesize = output_file.stat().st_size / 1024 / 1024
    logging.info(f"Downloaded: {output_file.name} ({filesize:.2f} MB)")


# =====================================================
# IMPORT BATCH (one row per run in metadata.import_batch)
# =====================================================


def create_import_batch(conn, aoi_name, source_file, geometry, srid=AOI_METADATA_SRID):
    """Insert a 'running' batch with the AOI polygon (given in EPSG:4326). Returns (id, started_at)."""
    aoi_geom = gpd.GeoSeries([geometry], crs=4326).to_crs(srid).iloc[0]
    with conn.cursor() as cur:
        started_at = datetime.now(timezone.utc)
        batch_name = f"{aoi_name}_{started_at.strftime('%Y%m%d_%H%M%S')}"
        cur.execute(
            f"""
            INSERT INTO {METADATA_SCHEMA}.import_batch
                (batch_name, aoi_name, source_file, status, started_at, imported_at, aoi_geom)
            VALUES (%s, %s, %s, 'running', %s, %s, ST_GeomFromText(%s, %s))
            RETURNING id
            """,
            (batch_name, aoi_name, source_file, started_at, started_at, aoi_geom.wkt, srid)
        )
        return cur.fetchone()[0], started_at


def finalize_batch(conn, batch_id, rows_imported, extra=None):
    payload = {"rows_imported": rows_imported}
    if extra:
        payload.update(extra)

    with conn.cursor() as cur:
        cur.execute(
            f"""
            UPDATE {METADATA_SCHEMA}.import_batch
            SET status = 'completed',
                finished_at = NOW(),
                metadata = metadata || %s::jsonb
            WHERE id = %s
            """,
            (json.dumps(payload), batch_id)
        )


def mark_batch_failed(
    conn, batch_id, error_message=None, partial_rows=None, reconciliation_error=None
):
    with conn.cursor() as cur:
        payload = {"error": error_message} if error_message else {}
        if partial_rows is not None:
            payload["partial_import"] = partial_rows > 0
            payload["rows_imported"] = partial_rows
        if reconciliation_error:
            payload["partial_check_error"] = reconciliation_error
        cur.execute(
            f"""
            UPDATE {METADATA_SCHEMA}.import_batch
            SET status = 'failed',
                finished_at = NOW(),
                metadata = metadata || %s::jsonb
            WHERE id = %s
            """,
            (json.dumps(payload), batch_id)
        )


# =====================================================
# GEOMETRY FINGERPRINT (change detection for incremental updates)
# =====================================================
#
# A building's hash depends only on its polygon geometry, so it stays the same
# across downloads even if the file order, gml:ids, attributes, creationDate or
# number formatting change, and it changes whenever the shape changes.
#
# Normalisation:
#   - every gml:Polygon under the building, including BuildingParts and all LODs
#   - coordinates snapped to GEOMETRY_HASH_PRECISION (default 1 mm)
#   - closing vertex dropped; each ring starts at its smallest vertex
#   - ring direction ignored by default (reversed winding = same polygon)
#   - interior rings sorted; polygons sorted
#   - each polygon tagged with its LOD property (e.g. lod2MultiSurface),
#     so moving geometry between LODs counts as a change
#   - the CRS (srsName) is part of the hash
# Not included: lod*TerrainIntersection curves, appearances, attributes.


def _localname(elem):
    return etree.QName(elem).localname


def _ring_points(ring):
    """Return a ring's vertices as integer tuples on the snapping grid."""
    values = []
    pos_list = ring.find(".//{*}posList")
    if pos_list is not None and pos_list.text:
        dim = int(pos_list.get("srsDimension") or 3)
        values = pos_list.text.split()
    else:
        dim = 3
        coords = ring.find(".//{*}coordinates")
        if coords is not None and coords.text:
            # legacy "x,y,z x,y,z" notation
            tuples = [t.split(",") for t in coords.text.split()]
            dim = len(tuples[0])
            values = [v for t in tuples for v in t]
        else:
            for pos in ring.iter("{*}pos"):
                parts = pos.text.split()
                dim = len(parts)
                values.extend(parts)

    nums = [int(round(float(v) / GEOMETRY_HASH_PRECISION)) for v in values]
    points = [tuple(nums[i:i + dim]) for i in range(0, len(nums), dim)]
    if len(points) > 1 and points[0] == points[-1]:
        points = points[:-1]
    return points


def _canonical_ring(points, ignore_winding=True):
    if not points:
        return []
    start = points.index(min(points))
    forward = points[start:] + points[:start]
    if not ignore_winding:
        return forward
    backward = [forward[0]] + forward[:0:-1]  # same start vertex, opposite direction
    return min(forward, backward)


def _lod_property(polygon, building):
    """Name of the nearest lodX... property above the polygon, e.g. 'lod2MultiSurface'."""
    for ancestor in polygon.iterancestors():
        name = _localname(ancestor)
        if name.startswith("lod"):
            return name
        if ancestor is building:
            break
    return ""


_EPSG_CODE = re.compile(r"EPSG:+(\d+)", re.IGNORECASE)


def _horizontal_epsg(srs_name):
    """
    Reduce an srsName to its first (horizontal) EPSG code, so that 'EPSG:25832'
    from the download and 'urn:ogc:def:crs,crs:EPSG::25832,crs:EPSG::7837' from a
    3DCityDB export compare equal.
    """
    if not srs_name:
        return ""
    match = _EPSG_CODE.search(srs_name)
    return match.group(1) if match else srs_name


def _file_srs_name(gml_file):
    """First srsName in the file (normally the CityModel envelope)."""
    with open(gml_file, "rb") as f:
        head = f.read(256 * 1024).decode("utf-8", errors="ignore")
    match = re.search(r'srsName="([^"]+)"', head)
    return match.group(1) if match else ""


def building_geometry_hash(building, ignore_winding=True, default_srs=""):
    """SHA-256 of a building element's normalised polygon geometry."""
    srs = next((e.get("srsName") for e in building.iter() if e.get("srsName")), default_srs)
    srs = _horizontal_epsg(srs)
    polygons = []
    for polygon in building.iter("{*}Polygon"):
        lod = _lod_property(polygon, building)
        if "TerrainIntersection" in lod:
            continue
        exterior = polygon.find("{*}exterior")
        if exterior is None:
            continue
        interiors = sorted(
            _canonical_ring(_ring_points(r), ignore_winding)
            for r in polygon.findall("{*}interior")
        )
        polygons.append([lod, _canonical_ring(_ring_points(exterior), ignore_winding), interiors])

    polygons.sort()
    blob = json.dumps([srs, polygons], separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(blob).hexdigest(), len(polygons)


# =====================================================
# ATTRIBUTE FINGERPRINT (attribute-only change detection)
# =====================================================
#
# A second hash over a fixed list of building attributes, so that a building
# whose geometry is unchanged but whose height, function, ... changed is
# re-imported as 'attributes_changed'.
#
# Normalisation:
#   - only the attributes in ATTRIBUTE_HASH_FIELDS; everything else
#     (creationDate, gml:ids, codeSpace, other generic attributes) is ignored
#   - read from the Building and from every BuildingPart; each owner's
#     attributes form one group, part groups are sorted (part order and
#     part gml:ids don't matter)
#   - measuredHeight converted to metres and snapped to ATTRIBUTE_HEIGHT_PRECISION
#   - other values whitespace-trimmed; repeated values (e.g. several functions) sorted
#   - generic attributes are selected as 'gen:<name>' (e.g. gen:Grundrissaktualitaet)
# The field list and precision are stored with each fingerprint (attribute_fields),
# so changing them triggers a one-off re-fingerprint instead of mass changes.

ATTRIBUTE_HASH_FIELDS = tuple(
    f.strip() for f in os.getenv(
        "ATTRIBUTE_HASH_FIELDS",
        "measuredHeight,function,usage,roofType,storeysAboveGround,storeysBelowGround,yearOfConstruction",
    ).split(",") if f.strip()
)
ATTRIBUTE_HEIGHT_PRECISION = float(os.getenv("ATTRIBUTE_HEIGHT_PRECISION", "0.01"))
# identifies the attribute hash definition; stored in feature_fingerprint.attribute_fields
ATTRIBUTE_FIELDS_SIGNATURE = f"v1;h={ATTRIBUTE_HEIGHT_PRECISION};" + ",".join(sorted(ATTRIBUTE_HASH_FIELDS))

_NATIVE_FIELDS = {f for f in ATTRIBUTE_HASH_FIELDS if not f.startswith("gen:")}
_GENERIC_FIELDS = {f[4:] for f in ATTRIBUTE_HASH_FIELDS if f.startswith("gen:")}

# units of measure accepted as metres, e.g. 'm', 'urn:adv:uom:m', '#m', UCUM URIs
_METRE_UOM = re.compile(r"(^|[#:/])m$", re.IGNORECASE)


def _normalise_height(elem):
    text = (elem.text or "").strip()
    uom = elem.get("uom") or "m"
    try:
        value = float(text)
    except ValueError:
        return text
    if _METRE_UOM.search(uom):
        return f"{round(value / ATTRIBUTE_HEIGHT_PRECISION) * ATTRIBUTE_HEIGHT_PRECISION:.6f}"
    return f"{value!r} {uom}"  # unknown unit: keep it, so a unit change counts as a change


def _owner_attributes(owner):
    """Sorted [name, value] pairs of the tracked attributes directly on a Building/BuildingPart."""
    pairs = []
    for child in owner:
        if not isinstance(child.tag, str):
            continue
        name = _localname(child)
        if name in _NATIVE_FIELDS:
            value = _normalise_height(child) if name == "measuredHeight" else (child.text or "").strip()
            pairs.append([name, value])
        elif _GENERIC_FIELDS and name.endswith("Attribute") and child.get("name") in _GENERIC_FIELDS:
            value_elem = child.find("{*}value")
            value = (value_elem.text or "").strip() if value_elem is not None else ""
            pairs.append(["gen:" + child.get("name"), value])
    return sorted(pairs)


def building_attribute_hash(building):
    """SHA-256 of the tracked attributes of a building and its BuildingParts."""
    own = _owner_attributes(building)
    parts = sorted(
        _owner_attributes(part) for part in building.iter("{*}BuildingPart")
    )
    parts = [p for p in parts if p]  # parts without tracked attributes don't count
    blob = json.dumps([ATTRIBUTE_FIELDS_SIGNATURE, own, parts], separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(blob).hexdigest()


def compute_building_hashes(gml_file, ignore_winding=True):
    """
    Stream a CityGML file and return {building gml:id: (geometry hash, attribute hash)}.

    Only top-level bldg:Building features are hashed; their BuildingParts are
    part of the parent's hashes.
    """
    hashes = {}
    gml_id_attr = None
    no_id = 0
    default_srs = _file_srs_name(gml_file)

    for _, building in etree.iterparse(str(gml_file), events=("end",), tag="{*}Building", huge_tree=True):
        if gml_id_attr is None:
            gml_ns = building.nsmap.get("gml", "http://www.opengis.net/gml")
            gml_id_attr = f"{{{gml_ns}}}id"

        building_id = building.get(gml_id_attr)
        if building_id is None:
            no_id += 1
            building_id = f"_noid_{no_id}"
            logging.warning(f"Building without gml:id in {gml_file}; keyed as {building_id}")

        digest, polygon_count = building_geometry_hash(building, ignore_winding, default_srs)
        if polygon_count == 0:
            logging.warning(f"Building {building_id} has no polygon geometry")
        if building_id in hashes:
            logging.warning(f"Duplicate building gml:id {building_id} in {gml_file}; keeping the last one")
        hashes[building_id] = (digest, building_attribute_hash(building))

        # free memory for large files: drop this building and every member already processed
        building.clear()
        node = building
        parent = node.getparent()
        if parent is not None and _localname(parent) in ("cityObjectMember", "featureMember"):
            node, parent = parent, parent.getparent()
        if parent is not None:
            while node.getprevious() is not None:
                del parent[0]

    logging.info(f"Computed geometry and attribute hashes for {len(hashes):,} buildings in {gml_file}")
    return hashes


# =====================================================
# FEATURE LOOKUP
# =====================================================
#
# Imported features are found by feature id (a sequence), not by creation_date:
# citydb-tool copies creation_date from the CityGML creationDate attribute, so
# top-level Buildings carry the source date (e.g. 2026-03-02), not the import time.
# Assumes no other import runs against the same schema at the same time.


def get_max_feature_id(conn):
    with conn.cursor() as cur:
        cur.execute("SELECT COALESCE(MAX(id), 0) FROM feature")
        return cur.fetchone()[0]


def count_features_after(conn, max_feature_id):
    """Number of features (buildings, parts, surfaces) created after max_feature_id."""
    with conn.cursor() as cur:
        cur.execute("SELECT COUNT(*) FROM feature WHERE id > %s", (max_feature_id,))
        return cur.fetchone()[0]


# =====================================================
# INCREMENTAL UPDATE
# =====================================================
#
# Each run:
#   1. hash every building in the download (compute_building_hashes)
#   2. compare with metadata.feature_fingerprint (current rows for the AOI)
#      -> unchanged / changed / attributes_changed / new / removed /
#         renamed (same geometry and attributes, new gml:id)
#   3. terminate the old version of changed, attributes_changed and removed
#      buildings (citydb delete -m terminate)
#   4. import only changed, attributes_changed and new buildings (citydb import --id ...)
#   5. update fingerprints and log the changes in metadata.feature_change
#
# Current data = citydb features with termination_date IS NULL, scoped to an AOI
# through metadata.feature_fingerprint (views metadata.current_building and
# metadata.current_feature). Unchanged buildings get no new rows.

# Abort if more than this share of the AOI's current buildings would be removed
# (protects against truncated or empty downloads).
MAX_REMOVED_FRACTION = float(os.getenv("MAX_REMOVED_FRACTION", "0.25"))

# Abort if more than this share of the AOI's current buildings would be replaced
# (changed + attributes_changed). Real source updates touch a few percent; a mass
# change means the comparison itself is off (CRS, precision, tool or hash change).
MAX_CHANGED_FRACTION = float(os.getenv("MAX_CHANGED_FRACTION", "0.25"))


def check_crs_matches(gml_file):
    """
    Abort if the download's CRS differs from the 3DCityDB schema's CRS: citydb-tool
    would silently reproject on import, and every later comparison of downloaded
    against exported geometry would then report all buildings as changed.
    """
    file_srs = _file_srs_name(gml_file)
    if not file_srs:
        logging.warning(f"No srsName found in {gml_file}; cannot check it against the database CRS")
        return

    def read_srs(conn):
        with conn.cursor() as cur:
            cur.execute("SELECT srid, srs_name FROM database_srs")
            return cur.fetchone()

    db_srid, db_srs_name = run_db(read_srs, "read database CRS")
    file_epsg = _horizontal_epsg(file_srs)
    if file_epsg != str(db_srid):
        raise RuntimeError(
            f"CRS mismatch: {gml_file} is in {file_srs!r} but schema {DB_SCHEMA} uses "
            f"EPSG:{db_srid} ({db_srs_name}). Importing would reproject the data and break change "
            f"detection; use a schema with the download's CRS (citydb_pkg.change_schema_srid on an empty schema)"
        )

INCREMENTAL_SCHEMA_SQL = """
CREATE SCHEMA IF NOT EXISTS {meta};

CREATE TABLE IF NOT EXISTS {meta}.import_batch (
    id           serial PRIMARY KEY,
    batch_name   text        NOT NULL,
    aoi_name     text        NOT NULL,
    source_file  text,
    status       text        NOT NULL DEFAULT 'running',
    imported_at  timestamptz NOT NULL DEFAULT now(),
    started_at   timestamptz NOT NULL DEFAULT now(),
    finished_at  timestamptz,
    checksum     text,
    metadata     jsonb       DEFAULT '{{}}'::jsonb
);

ALTER TABLE {meta}.import_batch
    ADD COLUMN IF NOT EXISTS aoi_geom geometry(Geometry, {srid});

CREATE TABLE IF NOT EXISTS {meta}.feature_fingerprint (
    id               bigserial PRIMARY KEY,
    aoi_name         text        NOT NULL,
    objectid         text        NOT NULL,  -- building gml:id in the source download
    feature_objectid text        NOT NULL,  -- objectid of the citydb feature holding this geometry
    feature_id       bigint      NOT NULL,  -- {schema}.feature.id of the top-level building
    geometry_hash    text        NOT NULL,
    batch_id         integer     NOT NULL REFERENCES {meta}.import_batch(id),
    valid_from       timestamptz NOT NULL DEFAULT now(),
    valid_to         timestamptz,
    is_current       boolean     NOT NULL DEFAULT TRUE
);
CREATE UNIQUE INDEX IF NOT EXISTS feature_fingerprint_current_uq
    ON {meta}.feature_fingerprint (aoi_name, objectid) WHERE is_current;
CREATE INDEX IF NOT EXISTS feature_fingerprint_feature_idx
    ON {meta}.feature_fingerprint (feature_id);

CREATE TABLE IF NOT EXISTS {meta}.feature_change (
    batch_id       integer NOT NULL REFERENCES {meta}.import_batch(id),
    objectid       text    NOT NULL,  -- building gml:id in this download (or the removed id)
    change_type    text    NOT NULL,
    old_objectid   text,              -- objectid of the feature that was replaced / terminated / renamed
    old_feature_id bigint,
    new_feature_id bigint,
    old_hash       text,              -- geometry hashes
    new_hash       text,
    PRIMARY KEY (batch_id, objectid)
);

-- attribute fingerprint (added later; NULL / outdated attribute_fields are
-- re-fingerprinted from the database on the next run)
ALTER TABLE {meta}.feature_fingerprint
    ADD COLUMN IF NOT EXISTS attribute_hash   text,
    ADD COLUMN IF NOT EXISTS attribute_fields text;
ALTER TABLE {meta}.feature_change
    ADD COLUMN IF NOT EXISTS old_attribute_hash text,
    ADD COLUMN IF NOT EXISTS new_attribute_hash text;
ALTER TABLE {meta}.feature_change DROP CONSTRAINT IF EXISTS feature_change_change_type_check;
ALTER TABLE {meta}.feature_change ADD CONSTRAINT feature_change_change_type_check
    CHECK (change_type IN ('baseline', 'new', 'changed', 'attributes_changed', 'removed', 'renamed'));

CREATE OR REPLACE VIEW {meta}.current_building AS
SELECT fp.aoi_name, fp.objectid AS source_objectid, fp.geometry_hash,
       fp.batch_id AS fingerprint_batch_id, f.*
FROM {meta}.feature_fingerprint fp
JOIN {schema}.feature f ON f.id = fp.feature_id
WHERE fp.is_current
  AND f.termination_date IS NULL;

CREATE OR REPLACE VIEW {meta}.current_feature AS
WITH RECURSIVE tree AS (
    SELECT fp.aoi_name, fp.feature_id AS building_id, fp.feature_id AS id
    FROM {meta}.feature_fingerprint fp
    WHERE fp.is_current
    UNION ALL
    SELECT t.aoi_name, t.building_id, p.val_feature_id
    FROM tree t
    JOIN {schema}.property p ON p.feature_id = t.id AND p.val_relation_type = 1
)
SELECT t.aoi_name, t.building_id, oc.classname, f.*
FROM tree t
JOIN {schema}.feature f ON f.id = t.id
JOIN {schema}.objectclass oc ON oc.id = f.objectclass_id
WHERE f.termination_date IS NULL;
"""


def ensure_incremental_schema(conn):
    """Create the incremental tables, column and views if missing. Commits."""
    with conn.cursor() as cur:
        cur.execute(INCREMENTAL_SCHEMA_SQL.format(
            schema=DB_SCHEMA, meta=METADATA_SCHEMA, srid=AOI_METADATA_SRID
        ))
    conn.commit()


Fingerprint = namedtuple(
    "Fingerprint", "geometry_hash feature_id feature_objectid attribute_hash attribute_fields"
)


def load_current_fingerprints(conn, aoi_name):
    """{objectid: Fingerprint} for the AOI's current buildings."""
    with conn.cursor() as cur:
        cur.execute(
            f"""
            SELECT objectid, geometry_hash, feature_id, feature_objectid, attribute_hash, attribute_fields
            FROM {METADATA_SCHEMA}.feature_fingerprint
            WHERE aoi_name = %s AND is_current
            """,
            (aoi_name,)
        )
        return {row[0]: Fingerprint(*row[1:]) for row in cur.fetchall()}


def _db_args():
    return [
        f"--db-host={DB_HOST}",
        f"--db-port={DB_PORT}",
        f"--db-name={DB_NAME}",
        f"--db-schema={DB_SCHEMA}",
        f"--db-username={DB_USER}",
        f"--db-password={DB_PASSWORD}",
    ]


def _run_citydb(args, description):
    """Run citydb-tool; raise RuntimeError with the log tail on failure."""
    command = [CITYDB_TOOL_CMD] + args + _db_args()
    logging.info(f"citydb-tool: {description}")
    result = subprocess.run(command, capture_output=True, text=True, shell=False)
    output = (result.stdout or "") + (result.stderr or "")
    if result.returncode != 0:
        logging.error(output[-4000:])
        raise RuntimeError(f"citydb-tool failed: {description}")
    return output


def _objectid_filter_argfile(path, objectids):
    """Argument file with a CQL filter 'objectid IN (...)' (avoids command-line length limits)."""
    quoted = ",".join("'" + oid.replace("'", "''") + "'" for oid in objectids)
    path.write_text(f'"--filter=objectid IN ({quoted})"\n', encoding="utf-8")
    return path


def _export_and_hash(objectids, description, work_dir, file_stem):
    """
    Export the valid buildings with these objectids from 3DCityDB and hash them.
    Returns {objectid: (geometry hash, attribute hash)}.
    """
    export_file = work_dir / f"{file_stem}.gml"
    argfile = _objectid_filter_argfile(work_dir / f"{file_stem}.args", list(objectids))
    try:
        _run_citydb(
            ["export", "citygml", "-v", "2.0", "-t", "bldg:Building", f"--output={export_file}", f"@{argfile}"],
            description,
        )
        return compute_building_hashes(export_file)
    finally:
        for f in (export_file, argfile):
            f.unlink(missing_ok=True)


def build_baseline_fingerprints(aoi_name, batch_id, objectids, work_dir=TEMP_FOLDER):
    """
    First incremental run for an AOI: fingerprint the buildings that are already
    in the database (valid, same objectid as in today's download) by exporting
    and hashing them. Buildings in the database that are not in the download are
    left untouched. Nothing is written here: apply_incremental_update stores the
    fingerprints and 'baseline' change rows in its final metadata transaction
    (it needs to know which of them are also 'changed' in the same batch, as the
    change log has one row per batch and objectid).

    Returns {objectid: (feature_id, geometry_hash, attribute_hash)} of the baselined buildings.
    """
    def query(conn):
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT f.objectid, f.id
                FROM feature f
                JOIN objectclass oc ON oc.id = f.objectclass_id
                WHERE oc.classname = 'Building'
                  AND f.termination_date IS NULL
                  AND f.objectid = ANY(%s)
                """,
                (list(objectids),)
            )
            return dict(cur.fetchall())

    existing = run_db(query, "find existing buildings for baseline")
    if not existing:
        logging.info(f"No existing buildings for {aoi_name}; no baseline needed")
        return {}

    hashes = _export_and_hash(
        existing,
        f"export {len(existing):,} existing buildings of {aoi_name} for baseline fingerprints",
        work_dir, f"baseline_{batch_id}",
    )

    missing = set(existing) - set(hashes)
    if missing:
        raise RuntimeError(f"Baseline export is missing {len(missing)} buildings, e.g. {sorted(missing)[:5]}")

    logging.info(f"Computed {len(hashes):,} baseline fingerprints for {aoi_name}")
    return {oid: (existing[oid], geom, attr) for oid, (geom, attr) in hashes.items()}


def refresh_attribute_fingerprints(aoi_name, current, batch_id, work_dir=TEMP_FOLDER):
    """
    Work out the attribute hash of current fingerprints that have none yet (rows
    from before attribute tracking) or were made with a different attribute
    field list, by exporting those buildings from the database and hashing them.
    This is a one-off per AOI and is not counted as a change. Nothing is written
    here; apply_incremental_update stores the result in its final metadata transaction.
    Returns {objectid: attribute hash (None if the building was not in the export)}.
    """
    stale = {oid: fp for oid, fp in current.items() if fp.attribute_fields != ATTRIBUTE_FIELDS_SIGNATURE}
    if not stale:
        return {}

    feature_oids = {fp.feature_objectid for fp in stale.values()}
    hashes = _export_and_hash(
        feature_oids,
        f"export {len(feature_oids):,} buildings of {aoi_name} to fingerprint their attributes",
        work_dir, f"attributes_{batch_id}",
    )

    missing = [oid for oid, fp in stale.items() if fp.feature_objectid not in hashes]
    if missing:
        # left without an attribute hash: they compare as 'attributes_changed' and get re-imported
        logging.warning(
            f"{len(missing)} buildings of {aoi_name} were not in the attribute export, "
            f"e.g. {sorted(missing)[:5]}; they will be re-imported"
        )

    logging.info(f"Refreshed attribute fingerprints of {len(stale):,} buildings of {aoi_name}")
    return {oid: (hashes[fp.feature_objectid][1] if fp.feature_objectid in hashes else None)
            for oid, fp in stale.items()}


def classify_changes(incoming, current):
    """
    Compare downloaded building hashes with the current fingerprints.

    incoming: {objectid: (geometry_hash, attribute_hash)}
    current:  {objectid: Fingerprint}

    Returns a dict of lists:
      unchanged:          [objectid]
      changed:            [objectid]  same gml:id, different geometry
      attributes_changed: [objectid]  same gml:id and geometry, different attributes
      new:                [objectid]  unknown gml:id, not a rename
      renamed:            [(new_objectid, old_objectid)]
                                      unknown gml:id with the same geometry and attributes
                                      as a building that is no longer in the download
      removed:            [objectid]  current building not in the download
    """
    result = {"unchanged": [], "changed": [], "attributes_changed": [], "new": [], "renamed": [], "removed": []}

    # current buildings whose gml:id is gone -> candidates for a rename
    vanished = {}
    for oid, fp in current.items():
        if oid not in incoming:
            vanished.setdefault((fp.geometry_hash, fp.attribute_hash), []).append(oid)

    for oid in sorted(incoming):
        geom, attr = incoming[oid]
        fp = current.get(oid)
        if fp is not None:
            if fp.geometry_hash != geom:
                result["changed"].append(oid)
            elif fp.attribute_hash != attr:
                result["attributes_changed"].append(oid)
            else:
                result["unchanged"].append(oid)
        elif vanished.get((geom, attr)):
            result["renamed"].append((oid, vanished[(geom, attr)].pop(0)))
        else:
            result["new"].append(oid)

    result["removed"] = sorted(oid for oids in vanished.values() for oid in oids)
    return result


def _count_orphaned_subfeatures(conn, termination_date):
    """Valid parts/surfaces whose parent was terminated at termination_date (should be 0)."""
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT COUNT(*)
            FROM property p
            JOIN feature parent ON parent.id = p.feature_id
            JOIN feature child ON child.id = p.val_feature_id
            WHERE p.val_relation_type = 1
              AND parent.termination_date = %s
              AND child.termination_date IS NULL
            """,
            (termination_date,)
        )
        return cur.fetchone()[0]


def apply_incremental_update(aoi_name, batch_id, gml_file, finalize=None, work_dir=TEMP_FOLDER):
    """
    Bring the AOI's current buildings in line with gml_file, storing only what changed.

    No connection is held across the run: reads use short run_db steps, and all
    metadata (fingerprints, change log, and finalize(conn, stats) if given) is
    written in one transaction at the end. citydb-tool commits on its own
    connection, so if a later step fails, this function undoes the citydb-side
    changes (re-validates terminated features, deletes newly imported ones)
    before re-raising.

    Returns a stats dict.
    """
    check_crs_matches(gml_file)  # before hashing: fails fast

    incoming = compute_building_hashes(gml_file)
    if not incoming:
        raise RuntimeError(f"No buildings found in {gml_file}; refusing to update {aoi_name}")

    current = run_db(lambda c: load_current_fingerprints(c, aoi_name), "load fingerprints")
    baseline = {}
    refreshed = {}
    if not current:
        baseline = build_baseline_fingerprints(aoi_name, batch_id, incoming, work_dir)
        current = {
            oid: Fingerprint(geom, fid, oid, attr, ATTRIBUTE_FIELDS_SIGNATURE)
            for oid, (fid, geom, attr) in baseline.items()
        }
    else:
        refreshed = refresh_attribute_fingerprints(aoi_name, current, batch_id, work_dir)
        for oid, attr in refreshed.items():
            current[oid] = current[oid]._replace(attribute_hash=attr, attribute_fields=ATTRIBUTE_FIELDS_SIGNATURE)

    changes = classify_changes(incoming, current)
    stats = {k: len(v) for k, v in changes.items()}
    stats["baseline"] = len(baseline)
    stats["attributes_refreshed"] = len(refreshed)
    logging.info(f"Change summary for {aoi_name}: {stats}")

    if current and len(changes["removed"]) > MAX_REMOVED_FRACTION * len(current):
        raise RuntimeError(
            f"{len(changes['removed'])} of {len(current)} current buildings would be removed "
            f"(limit {MAX_REMOVED_FRACTION:.0%}); check the download or raise MAX_REMOVED_FRACTION"
        )

    replaced_count = len(changes["changed"]) + len(changes["attributes_changed"])
    if current and replaced_count > MAX_CHANGED_FRACTION * len(current):
        raise RuntimeError(
            f"{replaced_count} of {len(current)} current buildings would be replaced as changed "
            f"(limit {MAX_CHANGED_FRACTION:.0%}); this usually means the comparison is off "
            f"(CRS, coordinate precision, citydb-tool version), not the source data. Check, or "
            f"raise MAX_CHANGED_FRACTION for a genuine large update"
        )

    replaced = changes["changed"] + changes["attributes_changed"]  # old version terminated, new one imported
    to_import = replaced + changes["new"]
    to_terminate = [current[oid].feature_objectid for oid in replaced + changes["removed"]]

    # citydb-tool expects whole seconds with an offset; the exact value is used to undo on failure
    termination_date = datetime.now(timezone.utc).replace(microsecond=0)
    max_before = run_db(get_max_feature_id, "read max feature id")
    terminated = imported = False
    import_args = work_dir / f"batch_{batch_id}_import.args"
    delete_args = work_dir / f"batch_{batch_id}_terminate.args"
    features_imported = 0

    try:
        # 1. terminate old versions first: a changed building keeps its gml:id, so the
        #    old one must be closed before the new one exists (filters match on objectid)
        if to_terminate:
            _objectid_filter_argfile(delete_args, to_terminate)
            terminated = True
            _run_citydb(
                ["delete", "--delete-mode=terminate", "-t", "bldg:Building",
                 f"--termination-date={termination_date.isoformat()}",
                 f"--reason-for-update=batch {batch_id}", f"@{delete_args}"],
                f"terminate {len(to_terminate):,} changed/removed buildings",
            )
            orphans = run_db(lambda c: _count_orphaned_subfeatures(c, termination_date), "check terminated buildings")
            if orphans:
                raise RuntimeError(f"{orphans} sub-features are still valid under terminated buildings")

        # 2. import only changed, attributes_changed and new buildings
        new_top = {}
        if to_import:
            import_args.write_text(f"--id={','.join(to_import)}\n", encoding="utf-8")
            imported = True
            _run_citydb(
                ["import", "citygml", str(gml_file), "--import-mode=import_all",
                 f"--reason-for-update=batch {batch_id}", f"@{import_args}"],
                f"import {len(to_import):,} changed/new buildings",
            )
            def read_imported(conn):
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        SELECT f.objectid, f.id
                        FROM feature f
                        JOIN objectclass oc ON oc.id = f.objectclass_id
                        WHERE f.id > %s AND oc.classname = 'Building' AND f.objectid = ANY(%s)
                        """,
                        (max_before, to_import)
                    )
                    return count_features_after(conn, max_before), dict(cur.fetchall())

            features_imported, new_top = run_db(read_imported, "read imported buildings")
            missing = set(to_import) - set(new_top)
            if missing:
                raise RuntimeError(f"{len(missing)} buildings were not imported, e.g. {sorted(missing)[:5]}")
        stats["features_imported"] = features_imported

        # 3. metadata, in one transaction (retried as a whole if the connection drops)
        run_db(lambda c: _write_metadata(c, aoi_name, batch_id, incoming, current, changes,
                                         baseline, refreshed, new_top, replaced, to_import,
                                         finalize, stats),
               "write fingerprints and change log")

    except Exception:
        try:
            _undo_citydb_changes(terminated, imported, to_import, termination_date, max_before, work_dir, batch_id)
        except Exception:
            logging.exception(f"Undo of batch {batch_id} failed; see the log for what is left in the database")
        raise
    finally:
        for f in (import_args, delete_args):
            f.unlink(missing_ok=True)

    return stats


def _write_metadata(conn, aoi_name, batch_id, incoming, current, changes, baseline, refreshed,
                    new_top, replaced, to_import, finalize, stats):
    """Fingerprints, change log and (via finalize) the batch row of one incremental update."""
    with conn.cursor() as cur:
        if baseline:
            execute_batch(cur,
                f"""
                INSERT INTO {METADATA_SCHEMA}.feature_fingerprint
                    (aoi_name, objectid, feature_objectid, feature_id, geometry_hash,
                     attribute_hash, attribute_fields, batch_id)
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
                """,
                [(aoi_name, oid, oid, fid, geom, attr, ATTRIBUTE_FIELDS_SIGNATURE, batch_id)
                 for oid, (fid, geom, attr) in baseline.items()]
            )
        if refreshed:
            execute_batch(cur,
                f"""
                UPDATE {METADATA_SCHEMA}.feature_fingerprint
                SET attribute_hash = %s, attribute_fields = %s
                WHERE aoi_name = %s AND objectid = %s AND is_current
                """,
                [(attr, ATTRIBUTE_FIELDS_SIGNATURE, aoi_name, oid) for oid, attr in refreshed.items()]
            )

        closed = replaced + changes["removed"] + [old for _, old in changes["renamed"]]
        if closed:
            cur.execute(
                f"""
                UPDATE {METADATA_SCHEMA}.feature_fingerprint
                SET is_current = FALSE, valid_to = NOW()
                WHERE aoi_name = %s AND is_current AND objectid = ANY(%s)
                """,
                (aoi_name, closed)
            )

        fingerprints = [
            (aoi_name, oid, oid, new_top[oid], *incoming[oid], ATTRIBUTE_FIELDS_SIGNATURE, batch_id)
            for oid in to_import
        ] + [
            (aoi_name, new, current[old].feature_objectid, current[old].feature_id,
             *incoming[new], ATTRIBUTE_FIELDS_SIGNATURE, batch_id)
            for new, old in changes["renamed"]
        ]
        execute_batch(cur,
            f"""
            INSERT INTO {METADATA_SCHEMA}.feature_fingerprint
                (aoi_name, objectid, feature_objectid, feature_id, geometry_hash,
                 attribute_hash, attribute_fields, batch_id)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
            """,
            fingerprints
        )

        def replaced_row(oid, change_type):
            old = current[oid]
            return (batch_id, oid, change_type, old.feature_objectid, old.feature_id, new_top[oid],
                    old.geometry_hash, incoming[oid][0], old.attribute_hash, incoming[oid][1])

        # a baselined building that is also changed gets only the 'changed' /
        # 'attributes_changed' row (it carries the baseline feature id and hashes as old_*)
        replaced_set = set(replaced)
        change_rows = (
            [(batch_id, oid, "baseline", None, None, fid, None, geom, None, attr)
             for oid, (fid, geom, attr) in baseline.items() if oid not in replaced_set]
            + [(batch_id, oid, "new", None, None, new_top[oid], None, incoming[oid][0], None, incoming[oid][1])
               for oid in changes["new"]]
            + [replaced_row(oid, "changed") for oid in changes["changed"]]
            + [replaced_row(oid, "attributes_changed") for oid in changes["attributes_changed"]]
            + [(batch_id, oid, "removed", current[oid].feature_objectid, current[oid].feature_id, None,
                current[oid].geometry_hash, None, current[oid].attribute_hash, None)
               for oid in changes["removed"]]
            + [(batch_id, new, "renamed", current[old].feature_objectid, current[old].feature_id,
                current[old].feature_id, current[old].geometry_hash, incoming[new][0],
                current[old].attribute_hash, incoming[new][1])
               for new, old in changes["renamed"]]
        )
        execute_batch(cur,
            f"""
            INSERT INTO {METADATA_SCHEMA}.feature_change
                (batch_id, objectid, change_type, old_objectid, old_feature_id,
                 new_feature_id, old_hash, new_hash, old_attribute_hash, new_attribute_hash)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
            """,
            change_rows
        )

    if finalize:
        finalize(conn, stats)

def _undo_citydb_changes(terminated, imported, to_import, termination_date, max_before, work_dir, batch_id):
    """Best-effort rollback of the citydb-tool steps of a failed incremental update."""
    if imported and run_db(lambda c: count_features_after(c, max_before), "undo: count imported features"):
        # old versions are still terminated at this point, so 'valid' only matches the new ones
        argfile = _objectid_filter_argfile(work_dir / f"batch_{batch_id}_undo.args", to_import)
        try:
            _run_citydb(
                ["delete", "--delete-mode=delete", "-t", "bldg:Building", f"@{argfile}"],
                f"undo: delete buildings imported by failed batch {batch_id}",
            )
        finally:
            argfile.unlink(missing_ok=True)
    if terminated:
        def revalidate(conn):
            with conn.cursor() as cur:
                cur.execute(
                    "UPDATE feature SET termination_date = NULL WHERE termination_date = %s",
                    (termination_date,)
                )
                return cur.rowcount

        count = run_db(revalidate, "undo: re-validate terminated buildings")
        logging.info(f"Undo: re-validated {count:,} features terminated by failed batch {batch_id}")
