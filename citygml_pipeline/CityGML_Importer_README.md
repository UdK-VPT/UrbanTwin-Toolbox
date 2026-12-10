# CityGML Import

An ETL pipeline that downloads CityGML building data from <https://citygml.hft-stuttgart.de> for an area of interest (AOI) and imports it into a PostGIS database that has the 3DCityDB schema.

Two targets are supported:

| Target | Module | Tool | Update strategy |
|---|---|---|---|
| **3DCityDB v5** (default) | `helper_v5.py` | citydb-tool | **Incremental**: only buildings whose geometry or tracked attributes changed are replaced |
| 3DCityDB v4 (legacy) | `helper.py` | Importer/Exporter (`impexp`) | Full batch import of the whole AOI |

---

## How it works (v5 incremental update)

For every polygon in the AOI shapefile, the pipeline does the following:

1. **Record the run.** It adds a row to `metadata.import_batch` with status `running` and the AOI polygon.
2. **Download.** It fetches the CityGML for the polygon's bounding box into `temp/`.
3. **Fingerprint each building.** It computes a SHA-256 **geometry hash** for every `bldg:Building`. The hash covers all polygons of all LODs and BuildingParts:
   - coordinates are snapped to 1 mm;
   - each ring is normalised so that its start vertex and winding order don't matter;
   - polygons are sorted, so their order in the file doesn't matter;
   - the CRS is included.

   It also computes an **attribute hash** over a fixed list of attributes (by default `measuredHeight`, `function`, `usage`, `roofType`, `storeysAboveGround`, `storeysBelowGround`, `yearOfConstruction`), read from the Building and its BuildingParts:
   - heights are converted to metres and snapped to 1 cm;
   - other values are trimmed, and repeated values are sorted;
   - part order and part IDs don't matter;
   - all other content (`creationDate`, IDs, generic attributes unless selected) is ignored.
4. **Compare** the hashes with the current fingerprints stored for the AOI and classify each building:
   - **unchanged:** skipped, nothing is written;
   - **changed** (same ID, different geometry): the old version is terminated and the new one imported;
   - **attributes_changed** (same ID and geometry, different tracked attributes): handled like *changed*;
   - **new:** imported;
   - **renamed** (same geometry and attributes, new ID): only the fingerprint is updated;
   - **removed:** the old version is terminated.
5. **Apply the changes** with citydb-tool. "Terminate" means the row gets a `termination_date`; nothing is deleted. This uses the native 3DCityDB v5 history, so current data is `termination_date IS NULL`. If any step fails, the citydb changes are undone.
6. **Finish the run.** It updates the fingerprints, logs every change to `metadata.feature_change`, and marks the batch `completed` (or `failed`).

On the first run against a database that already holds buildings, the existing buildings are exported and fingerprinted once. This **baseline** step means unchanged buildings are not imported again.

Fingerprints created before attribute tracking existed (or with a different `ATTRIBUTE_HASH_FIELDS` setting) have no matching attribute hash. On the next run, those buildings are exported from the database and their attribute hash is filled in once, without counting as a change (`attributes_refreshed` in the run statistics). Attribute changes in the source since the last import are then detected normally in that same run.

Safety stops (the run aborts before changing anything in the database):

- **CRS mismatch**: the download's `srsName` must match the schema's CRS (`database_srs`). Otherwise citydb-tool silently reprojects on import, and comparing downloaded against exported geometry later reports every building as changed. A new 3DCityDB v5 schema inherits the CRS of the database's default `citydb` schema; change it on an empty schema with `citydb_pkg.change_schema_srid(<srid>, '<srs name>', '<schema>', 0)`.
- **Mass removal**: more than `MAX_REMOVED_FRACTION` (default 25 %) of an AOI's current buildings would be removed (truncated or empty download).
- **Mass change**: more than `MAX_CHANGED_FRACTION` (default 25 %) of an AOI's current buildings would be replaced as `changed` / `attributes_changed`. This usually points to a comparison problem (CRS, coordinate precision, citydb-tool version), not to real source changes. For a genuine large update, raise the limit for that run.

### Tables and views created by the v5 pipeline (schema `metadata` by default, set with `METADATA_SCHEMA`)

| Object | Purpose |
|---|---|
| `import_batch` | One row per AOI run: status, timestamps, AOI geometry, change statistics in `metadata` (jsonb) |
| `feature_fingerprint` | Geometry and attribute hash per building per AOI. `is_current = true` marks the version currently in use |
| `feature_change` | Audit log: which buildings were `baseline` / `new` / `changed` / `attributes_changed` / `renamed` / `removed` in each batch, with old and new hashes |
| view `current_building` | Current (non-terminated) buildings per AOI |
| view `current_feature` | Current buildings plus all their sub-features (BuildingParts, surfaces, ...) |

The pipeline creates the schema and all of these objects itself on every run if they are missing (`ensure_incremental_schema`). An existing `import_batch` table from an earlier setup is kept and gains the `aoi_geom` column.

---

## Requirements

### Software

| Component | Version tested | Notes |
|---|---|---|
| Python | 3.10 | |
| PostgreSQL | 18 | |
| PostGIS | 3.6 | |
| 3DCityDB | **5.1** (v5 path) | Database schema, created with the 3DCityDB v5 database scripts |
| [citydb-tool](https://github.com/3dcitydb/citydb-tool/releases) | 1.3.2 | Command-line import/export tool for 3DCityDB v5 |
| Java (JDK/JRE) | 21 | Required by citydb-tool (version 17 or newer) |
| 3DCityDB Importer/Exporter | 5.5 | **v4 path only** |

### Python packages

| Package | Version tested |
|---|---|
| geopandas (with shapely, pyproj) | 1.1 |
| psycopg2 | 2.9 |
| requests | 2.34 |
| python-dotenv | 1.2 |
| lxml | 6.1 |

### Access

- Internet access to `https://citygml.hft-stuttgart.de`.
- A PostgreSQL user with rights to read and write the 3DCityDB schema and to create the metadata schema (`CREATE` on the database), or, if the schema already exists, to create tables and views in it.

---

## Installation

### 1. Get the code and create a virtual environment

```powershell
git clone <repository-url> UrbanTwin-Toolbox
cd UrbanTwin-Toolbox\citygml_pipeline
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install geopandas psycopg2-binary requests python-dotenv lxml
```

### 2. Install Java and citydb-tool

1. Install Java 21, for example the Oracle JDK or Eclipse Temurin.
2. Set `JAVA_HOME` to the install folder, for example `C:\Program Files\Java\jdk-21`.
3. Add `%JAVA_HOME%\bin` to `PATH`. Add it to the existing `PATH`; don't replace `PATH`.
4. Download citydb-tool from the [releases page](https://github.com/3dcitydb/citydb-tool/releases) and unzip it, for example to `C:\Users\<you>\Documents\citydb-tool-1.3.2`.
5. Check that it runs:

   ```powershell
   java -version
   & "C:\Users\<you>\Documents\citydb-tool-1.3.2\citydb.bat" --version
   ```

### 3. Database setup

1. Create a PostgreSQL database with the PostGIS extension.
2. Set up the 3DCityDB v5 schema in it using the `create-db` script shipped in the citydb-tool package, under `3dcitydb/postgresql/`. Use the CRS of the source data, **EPSG:25832** for the HFT Stuttgart data, and enable the changelog if needed.
The metadata schema (`METADATA_SCHEMA`, default `metadata`) and its tables and views are created automatically on the first run; no manual SQL is needed.

### 4. Configuration

Create `db_v5.env` in the `citygml_pipeline` folder (copy `db_v5.env.example`). Run all commands from this folder, because the env file, `temp/` and `logs/` are resolved relative to the working directory. For the v4 path, create `db.env` with `IMPORTER_CMD` instead of `CITYDB_TOOL_CMD`.

```ini
CITYDB_HOST=localhost
CITYDB_PORT=5432
CITYDB_DATABASE=citydb_v5
CITYDB_SCHEMA=citydb
METADATA_SCHEMA=metadata
CITYDB_USER=postgres
CITYDB_PASSWORD=<password>
AOI_METADATA_SRID=25832
CITYDB_TOOL_CMD=C:\Users\<you>\Documents\citydb-tool-1.3.2\citydb.bat
AOI_SHP=C:\path\to\aoi.shp
```

| Variable | Required | Default | Meaning |
|---|---|---|---|
| `CITYDB_HOST`, `CITYDB_PORT`, `CITYDB_DATABASE`, `CITYDB_USER`, `CITYDB_PASSWORD` | yes | | Database connection |
| `CITYDB_SCHEMA` | no | `citydb` | 3DCityDB schema name |
| `METADATA_SCHEMA` | no | `metadata` | Schema for the pipeline's tables and views (v5 only). Created if missing. Lowercase letters, digits and `_` only. Changing it starts a fresh history: the next run baselines the existing buildings again |
| `CITYDB_TOOL_CMD` | yes | | Full path to `citydb.bat` |
| `AOI_SHP` | yes, unless given on the command line | | Path to the AOI shapefile |
| `AOI_METADATA_SRID` | no | `25832` | CRS used to store AOI geometries; must match the 3DCityDB CRS |
| `GEOMETRY_HASH_PRECISION` | no | `0.001` | Coordinate snapping for the geometry hash, in CRS units (metres) |
| `MAX_REMOVED_FRACTION` | no | `0.25` | Abort if a run would remove more than this share of an AOI's buildings |
| `MAX_CHANGED_FRACTION` | no | `0.25` | Abort if a run would replace more than this share of an AOI's buildings as changed |
| `ATTRIBUTE_HASH_FIELDS` | no | `measuredHeight,function,usage,roofType,storeysAboveGround,storeysBelowGround,yearOfConstruction` | Comma-separated attributes whose change triggers a re-import. Generic attributes are written `gen:<name>`, e.g. `gen:Grundrissaktualitaet`. Changing the list triggers a one-off re-fingerprint |
| `ATTRIBUTE_HEIGHT_PRECISION` | no | `0.01` | Snapping for `measuredHeight` in the attribute hash, in metres |

`*.env` files contain passwords and are listed in `.gitignore`. Don't commit them.

### 5. Set the AOI

Set `AOI_SHP` in the env file to the shapefile of the area to import, or pass the path as the first argument (`python etl_citygml.py C:\path\to\aoi.shp`); the argument takes precedence. The shapefile can be in any CRS and is reprojected to EPSG:4326 for the download.

Each polygon in the shapefile is processed as a separate batch and tracked as its own AOI:

- a shapefile with **one** polygon is stored under the file name without its extension (e.g. `berlin`);
- a shapefile with **several** polygons stores each one as `<file name>_<row index>` (e.g. `berlin_0`, `berlin_1`).

A later run with the same shapefile updates the same AOIs. Keep the polygon order in the file stable, because the row index is part of the name.

---

## Running

From the repository folder, with the virtual environment active:

```powershell
python etl_citygml.py
```

To use the legacy 3DCityDB v4 full-batch import instead:

```powershell
$env:CITYDB_VERSION = "4"
python etl_citygml.py
```

Run the same command again whenever you want to refresh the data. Unchanged buildings are skipped, so later runs write only the differences.

### Output and monitoring

- **Logs:** console and `logs/citygml_etl.log`.
- **Temporary files:** downloads go to `temp/` and are deleted after a successful run. Failed runs keep the file for inspection.
- The queries below use the default schema `metadata`; replace it if you set `METADATA_SCHEMA`.
- **Run history:**

  ```sql
  SELECT id, aoi_name, status, started_at, finished_at, metadata->'changes' AS changes
  FROM metadata.import_batch ORDER BY id DESC;
  ```

- **What changed in a run:**

  ```sql
  SELECT change_type, count(*) FROM metadata.feature_change
  WHERE batch_id = <id> GROUP BY change_type;
  ```

- **Current buildings of an AOI:**

  ```sql
  SELECT * FROM metadata.current_building WHERE aoi_name = '<aoi>';
  ```

### Notes and limitations

- Don't run two imports against the same database at the same time. The pipeline detects newly imported features by ID order.
- Back up the database (`pg_dump`) before the first incremental run on a production database.
- Changes to attributes that are not in `ATTRIBUTE_HASH_FIELDS` (and geometry changes under 1 mm) are not detected.
- The first run after upgrading to attribute tracking exports every current building of the AOI once to fill in the attribute hashes, so it takes longer than usual.
- Terminated buildings stay in the database as history. Use `termination_date IS NULL` (or the `current_*` views) to query current data only.

---

## Repository contents

| File | Description |
|---|---|
| `etl_citygml.py` | Entry point: reads the AOI and runs the v5 (default) or v4 pipeline |
| `helper_v5.py` | 3DCityDB v5 logic: download, geometry and attribute hashes, change detection, citydb-tool calls, metadata tables |
| `helper.py` | Legacy 3DCityDB v4 logic (full batch import with `impexp`) |
