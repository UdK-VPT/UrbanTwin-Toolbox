import os
import sys
import logging
from pathlib import Path

import geopandas as gpd

# Select 3DCityDB target: default is v5 (helper_v5, citydb-tool, incremental updates);
# CITYDB_VERSION=4 uses helper (impexp, full batch import)
CITYDB_VERSION = os.getenv("CITYDB_VERSION", "5")


def get_aoi_path():
    """
    AOI shapefile path: first command-line argument, otherwise AOI_SHP from the
    environment / env file (read after the helper module has loaded its env file).
    """
    aoi_shp = sys.argv[1] if len(sys.argv) > 1 else os.getenv("AOI_SHP")
    if not aoi_shp:
        raise ValueError(
            "No AOI shapefile given: pass it as an argument "
            "(python etl_citygml.py <path.shp>) or set AOI_SHP in the env file"
        )
    return Path(aoi_shp)


def read_aoi(aoi_shp):
    gdf = gpd.read_file(aoi_shp)
    if gdf.empty:
        raise ValueError("AOI contains no geometries")
    return gdf.to_crs(4326)


def polygon_aoi_name(aoi_shp, gdf, idx):
    """
    Name under which a polygon's data is tracked. A single-polygon shapefile keeps
    the file name (compatible with earlier runs); with several polygons each one
    gets its own name, so polygons don't see each other's buildings as removed.
    """
    stem = aoi_shp.stem
    return stem if len(gdf) == 1 else f"{stem}_{idx}"


def _delete_file(path):
    if path.exists():
        try:
            path.unlink()
            logging.info(f"Deleted: {path.name}")
        except OSError as cleanup_error:
            logging.warning(f"Could not delete {path.name}: {cleanup_error}")


# =====================================================
# 3DCityDB v5: incremental update
# =====================================================


def process_aoi_v5():
    import helper_v5 as h

    logging.info("===== ETL PROCESS STARTED (3DCityDB v5, incremental) =====")
    aoi_shp = get_aoi_path()
    gdf = read_aoi(aoi_shp)
    start_building_count = h.get_building_count()
    logging.info(f"Current buildings before update: {start_building_count:,}")

    h.run_db(h.ensure_incremental_schema, "create metadata tables")

    total_updated = 0

    # No connection is held across an AOI (download + citydb-tool take hours):
    # every database step uses its own short, retried connection (h.run_db)
    for idx, row in gdf.iterrows():
        geometry = row.geometry
        aoi_name = polygon_aoi_name(aoi_shp, gdf, idx)
        gml_file = h.TEMP_FOLDER / f"citygml_{idx}.gml"
        batch_id = None

        try:
            batch_id, _ = h.run_db(
                lambda c: h.create_import_batch(c, aoi_name, str(gml_file), geometry),
                "create import batch",
            )

            h.download_citygml(geometry, gml_file)

            # citydb-side changes are undone inside apply_incremental_update on failure;
            # the batch is marked completed in the same transaction as the fingerprints
            h.apply_incremental_update(
                aoi_name, batch_id, gml_file,
                finalize=lambda c, stats: h.finalize_batch(
                    c, batch_id,
                    rows_imported=stats["features_imported"],
                    extra={"mode": "incremental", "changes": stats},
                ),
            )

            _delete_file(gml_file)
            total_updated += 1

        except Exception as ex:
            if batch_id is not None:
                try:
                    h.run_db(
                        lambda c: h.mark_batch_failed(c, batch_id, str(ex), partial_rows=0),
                        "mark batch failed",
                    )
                except Exception:
                    logging.exception(f"Could not mark batch {batch_id} as failed")
            logging.exception(f"Failed AOI {idx}: {ex}")

    end_building_count = h.get_building_count()
    logging.info(f"Current buildings after update: {end_building_count:,}")
    logging.info(f"Net change in current buildings: {end_building_count - start_building_count:+,}")
    logging.info(f"Successful AOIs: {total_updated}")
    logging.info("===== ETL PROCESS FINISHED =====")


# =====================================================
# 3DCityDB v4: full batch import (unchanged)
# =====================================================


def process_aoi_v4():
    from helper import (
        TEMP_FOLDER,
        get_building_count,
        get_db_connection,
        download_citygml,
        import_citygml,
        create_import_batch,
        activate_aoi_version,
        create_aoi_version,
        discard_empty_batch,
        get_recent_cityobject_ids,
        record_cityobject_batch_map,
        finalize_batch,
        mark_batch_failed,
    )

    logging.info("===== ETL PROCESS STARTED (3DCityDB v4) =====")

    aoi_shp = get_aoi_path()
    gdf = read_aoi(aoi_shp)
    start_building_count = get_building_count()

    logging.info(f"Buildings before import: {start_building_count:,}")

    total_imported = 0

    for idx, row in gdf.iterrows():
        geometry = row.geometry
        aoi_name = polygon_aoi_name(aoi_shp, gdf, idx)
        gml_file = TEMP_FOLDER / f"citygml_{idx}.gml"

        conn = get_db_connection()
        batch_id = None
        aoi_version_id = None
        batch_started_at = None
        batch_persisted = False
        import_attempted = False

        try:
            batch_id, batch_started_at = create_import_batch(conn, aoi_name, str(gml_file))
            aoi_version_id = create_aoi_version(conn, batch_id, aoi_name, geometry)
            conn.commit()
            batch_persisted = True

            download_citygml(geometry, gml_file)
            import_attempted = True
            import_citygml(gml_file)

            recent_ids = get_recent_cityobject_ids(conn, batch_started_at)
            if not recent_ids:
                raise RuntimeError(
                    "CityGML import completed without creating new CityObjects; "
                    "the AOI version will not be activated"
                )

            record_cityobject_batch_map(conn, recent_ids, batch_id, aoi_version_id)
            activate_aoi_version(conn, aoi_name, aoi_version_id)
            finalize_batch(conn, batch_id, aoi_version_id, rows_imported=len(recent_ids))
            conn.commit()

            _delete_file(gml_file)
            total_imported += 1

        except Exception as ex:
            conn.rollback()
            if batch_persisted:
                try:
                    partial_ids = (
                        get_recent_cityobject_ids(conn, batch_started_at)
                        if import_attempted
                        else []
                    )
                    if partial_ids:
                        record_cityobject_batch_map(
                            conn, partial_ids, batch_id, aoi_version_id
                        )
                        with conn.cursor() as cur:
                            cur.execute(
                                """
                                UPDATE metadata.aoi_version
                                SET rows_imported = %s
                                WHERE id = %s
                                """,
                                (len(partial_ids), aoi_version_id)
                            )
                        mark_batch_failed(
                            conn,
                            batch_id,
                            str(ex),
                            partial_rows=len(partial_ids),
                        )
                    else:
                        discard_empty_batch(conn, batch_id, aoi_version_id)
                    conn.commit()
                except Exception as reconciliation_error:
                    conn.rollback()
                    mark_batch_failed(
                        conn,
                        batch_id,
                        str(ex),
                        reconciliation_error=str(reconciliation_error),
                    )
                    conn.commit()
                    logging.exception(
                        f"Could not reconcile failed AOI {idx}: {reconciliation_error}"
                    )
            logging.exception(f"Failed AOI {idx}: {ex}")
        finally:
            conn.close()

    end_building_count = get_building_count()
    logging.info(f"Buildings after import: {end_building_count:,}")
    logging.info(f"New buildings imported: {end_building_count-start_building_count:,}")
    logging.info(f"Successful AOIs: {total_imported}")
    logging.info("===== ETL PROCESS FINISHED =====")


def process_aoi():
    if CITYDB_VERSION == "4":
        process_aoi_v4()
    else:
        process_aoi_v5()


if __name__ == "__main__":
    process_aoi()
