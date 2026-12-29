"""Builds the reference data that ships inside the app, so that the first launch works offline.

Usage: build_snapshot.py [RECORDED_DIR]
Without RECORDED_DIR, it downloads the current data from DataMall first. Run it before each release.
"""
import json, os, pathlib, sqlite3, subprocess, sys, tempfile, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / "src/SGLandTransport/Resources/Network.sqlite"
# The app only opens a downloaded copy with the same version. Raise it when the tables change.
SCHEMA_VERSION = 1
SCHEMA = f"""
PRAGMA user_version = {SCHEMA_VERSION};
CREATE TABLE stop (code TEXT PRIMARY KEY, road TEXT, name TEXT, latitude REAL, longitude REAL) WITHOUT ROWID;
CREATE INDEX stop_latitude ON stop (latitude, longitude);
CREATE TABLE service (
  number TEXT, direction INTEGER, operator TEXT, category TEXT, origin TEXT, destination TEXT,
  morningPeak TEXT, daytime TEXT, eveningPeak TEXT, night TEXT, PRIMARY KEY (number, direction)
) WITHOUT ROWID;
CREATE TABLE call (service TEXT, direction INTEGER, sequence INTEGER, stop TEXT, PRIMARY KEY (service, direction, sequence)) WITHOUT ROWID;
CREATE INDEX call_stop ON call (stop);
CREATE TABLE source (downloadedAt REAL);
"""


def rows(directory, dataset, *columns):
    for row in json.loads((directory / f"{dataset}.json").read_text())["value"]:
        yield [row[column] for column in columns]


if len(sys.argv) > 1:
    recorded = pathlib.Path(sys.argv[1])
else:
    recorded = pathlib.Path(tempfile.mkdtemp())
    subprocess.run([sys.executable, ROOT / "tools/record_reference_data.py", recorded], check=True)

downloaded_at = min((recorded / f"{name}.json").stat().st_mtime for name in ("BusStops", "BusServices", "BusRoutes"))
partial = TARGET.with_suffix(".partial")
partial.unlink(missing_ok=True)
with sqlite3.connect(partial) as db:
    db.executescript(SCHEMA)
    db.executemany("INSERT INTO stop VALUES (?,?,?,?,?)",
                   rows(recorded, "BusStops", "BusStopCode", "RoadName", "Description", "Latitude", "Longitude"))
    db.executemany("INSERT INTO service VALUES (?,?,?,?,?,?,?,?,?,?)",
                   rows(recorded, "BusServices", "ServiceNo", "Direction", "Operator", "Category", "OriginCode", "DestinationCode",
                        "AM_Peak_Freq", "AM_Offpeak_Freq", "PM_Peak_Freq", "PM_Offpeak_Freq"))
    db.executemany("INSERT INTO call VALUES (?,?,?,?)",
                   rows(recorded, "BusRoutes", "ServiceNo", "Direction", "StopSequence", "BusStopCode"))
    db.execute("INSERT INTO source VALUES (?)", [downloaded_at])
    counts = [db.execute(f"SELECT count(*) FROM {table}").fetchone()[0] for table in ("stop", "service", "call")]
db.execute("VACUUM")
db.close()
os.replace(partial, TARGET)
print(f"{TARGET.name}: {counts[0]} stops, {counts[1]} services, {counts[2]} route calls, {TARGET.stat().st_size / 1e6:.1f} MB")
