import os
import json
import logging
import subprocess
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote
import geopandas as gpd
import requests
import psycopg2
from dotenv import load_dotenv

# =====================================================
# CONFIGURATION
# =====================================================

load_dotenv("db.env")

DB_HOST = os.getenv("CITYDB_HOST")
DB_PORT = os.getenv("CITYDB_PORT")
DB_NAME = os.getenv("CITYDB_DATABASE")
DB_SCHEMA = os.getenv("CITYDB_SCHEMA", "citydb")
DB_USER = os.getenv("CITYDB_USER")
DB_PASSWORD = os.getenv("CITYDB_PASSWORD")
AOI_METADATA_SRID = int(os.getenv("AOI_METADATA_SRID", "3857"))
IMPORTER_CMD = os.getenv("IMPORTER_CMD")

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

console = logging.StreamHandler()
console.setLevel(logging.INFO)
logging.getLogger().addHandler(console)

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
        options=f"-c search_path={DB_SCHEMA},public"
    )


def get_building_count():
    conn = get_db_connection()

    try:
        cur = conn.cursor()
        cur.execute("SELECT COUNT(*) FROM building")
        return cur.fetchone()[0]
    finally:
        conn.close()


# =====================================================
# CITYGML DOWNLOAD / IMPORT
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


def import_citygml(gml_file):
    logging.info(f"Importing: {gml_file.name}")

    command = [
        IMPORTER_CMD,
        "import",
        str(gml_file),
        f"--db-host={DB_HOST}",
        f"--db-port={DB_PORT}",
        f"--db-name={DB_NAME}",
        f"--db-schema={DB_SCHEMA}",
        f"--db-username={DB_USER}",
        f"--db-password={DB_PASSWORD}"
    ]

    result = subprocess.run(
        command,
        capture_output=True,
        text=True,
        shell=False
    )

    if result.returncode != 0:
        logging.error(result.stdout)
        logging.error(result.stderr)
        raise RuntimeError(f"Import failed for {gml_file.name}")

    logging.info(f"Successfully imported {gml_file.name}")


# =====================================================
# METADATA / VERSION HELPERS
# =====================================================


def create_import_batch(conn, aoi_name, source_file):
    with conn.cursor() as cur:
        started_at = datetime.now(timezone.utc)
        batch_name = f"{aoi_name}_{started_at.strftime('%Y%m%d_%H%M%S')}"
        cur.execute(
            """
            INSERT INTO metadata.import_batch (batch_name, aoi_name, source_file, status, started_at, imported_at)
            VALUES (%s, %s, %s, 'running', %s, %s)
            RETURNING id
            """,
            (batch_name, aoi_name, source_file, started_at, started_at)
        )
        return cur.fetchone()[0], started_at


def deactivate_previous_aoi(conn, aoi_name):
    with conn.cursor() as cur:
        cur.execute(
            """
            UPDATE metadata.aoi_version
            SET is_current = FALSE,
                valid_to = NOW()
            WHERE aoi_name = %s
              AND is_current = TRUE
            """,
            (aoi_name,)
        )


def create_aoi_version(conn, batch_id, aoi_name, geometry, srid=AOI_METADATA_SRID):
    aoi_geom = gpd.GeoSeries([geometry], crs=4326).to_crs(srid).iloc[0]
    with conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO metadata.aoi_version (batch_id, aoi_name, aoi_geom, is_current)
            VALUES (%s, %s, ST_GeomFromText(%s, %s), FALSE)
            RETURNING id
            """,
            (batch_id, aoi_name, aoi_geom.wkt, srid)
        )
        return cur.fetchone()[0]


def activate_aoi_version(conn, aoi_name, aoi_version_id):
    deactivate_previous_aoi(conn, aoi_name)
    with conn.cursor() as cur:
        cur.execute(
            """
            UPDATE metadata.aoi_version
            SET is_current = TRUE,
                valid_to = NULL
            WHERE id = %s
              AND aoi_name = %s
            """,
            (aoi_version_id, aoi_name)
        )
        if cur.rowcount != 1:
            raise ValueError(f"AOI version {aoi_version_id} could not be activated")


def discard_empty_batch(conn, batch_id, aoi_version_id):
    with conn.cursor() as cur:
        cur.execute(
            "DELETE FROM metadata.aoi_version WHERE id = %s AND batch_id = %s",
            (aoi_version_id, batch_id)
        )
        cur.execute(
            "DELETE FROM metadata.import_batch WHERE id = %s",
            (batch_id,)
        )


def get_recent_cityobject_ids(conn, since_time):
    if since_time is None:
        raise ValueError("since_time is required to map imported cityobjects to a batch/version")

    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT id
            FROM cityobject
            WHERE creation_date >= %s
            ORDER BY id
            """,
            (since_time,)
        )
        return [row[0] for row in cur.fetchall()]


def record_cityobject_batch_map(conn, cityobject_ids, batch_id, aoi_version_id):
    if not cityobject_ids:
        return 0

    with conn.cursor() as cur:
        values = [
            (cityobject_id, batch_id, aoi_version_id)
            for cityobject_id in cityobject_ids
        ]

        cur.executemany(
            """
            INSERT INTO metadata.cityobject_batch_map (
                cityobject_id, batch_id, aoi_version_id
            )
            VALUES (%s, %s, %s)
            ON CONFLICT (cityobject_id, batch_id)
            DO UPDATE SET
                aoi_version_id = EXCLUDED.aoi_version_id
            """,
            values
        )
        return len(values)


def finalize_batch(conn, batch_id, aoi_version_id, rows_imported):
    payload = {"aoi_version_id": aoi_version_id, "rows_imported": rows_imported}

    with conn.cursor() as cur:
        cur.execute(
            """
            UPDATE metadata.import_batch
            SET status = 'completed',
                finished_at = NOW(),
                metadata = metadata || %s::jsonb
            WHERE id = %s
            """,
            (json.dumps(payload), batch_id)
        )

        cur.execute(
            """
            UPDATE metadata.aoi_version
            SET rows_imported = %s
            WHERE id = %s
            """,
            (rows_imported, aoi_version_id)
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
            """
            UPDATE metadata.import_batch
            SET status = 'failed',
                finished_at = NOW(),
                metadata = metadata || %s::jsonb
            WHERE id = %s
            """,
            (json.dumps(payload), batch_id)
        )


def get_active_aoi_version(conn, aoi_name):
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT id, batch_id, aoi_name, valid_from, is_current
            FROM metadata.aoi_version
            WHERE aoi_name = %s
              AND is_current = TRUE
            ORDER BY valid_from DESC
            LIMIT 1
            """,
            (aoi_name,)
        )
        return cur.fetchone()
