"""Records v3/BusArrival responses for a sample of stops and reports which cases they cover.

Usage: record_arrivals.py REFERENCE_DIR OUTPUT_DIR [SAMPLE_SIZE]
Writes OUTPUT_DIR/<stop>.json and OUTPUT_DIR/index.json with the recording time and the cases.
"""
import collections, datetime, json, pathlib, sys
from concurrent.futures import ThreadPoolExecutor

import lta

reference, out = map(pathlib.Path, sys.argv[1:3])
sample = int(sys.argv[3]) if len(sys.argv) > 3 else 150
out.mkdir(parents=True, exist_ok=True)
secret = lta.key()


def rows(name):
    return json.loads((reference / f"{name}.json").read_text())["value"]


stops, services, routes = rows("BusStops"), rows("BusServices"), rows("BusRoutes")
loops = {s["ServiceNo"] for s in services if s["LoopDesc"]}
at_stop = collections.defaultdict(list)
for r in routes:
    at_stop[r["BusStopCode"]].append(r["ServiceNo"])
codes = [s["BusStopCode"] for s in stops]
# Always include stops that a service visits twice, a stop without services, and an unknown code.
twice = sorted(c for c, s in at_stop.items() if len(s) > len(set(s)))
unserved = [c for c in codes if c not in at_stop]
chosen = list(dict.fromkeys(twice[:25] + unserved[:3] + codes[:: max(1, len(codes) // sample)] + ["00000"]))


def record(code):
    return code, lta.get("v3/BusArrival", secret, BusStopCode=code)


started = datetime.datetime.now(datetime.timezone.utc)
with ThreadPoolExecutor(6) as pool:
    bodies = dict(pool.map(record, chosen))

cases = collections.defaultdict(list)
for code, body in bodies.items():
    (out / f"{code}.json").write_text(json.dumps(body, ensure_ascii=False, indent=1))
    present = {s["ServiceNo"] for s in body["Services"]}
    known = set(at_stop[code])
    if not body["Services"]: cases["empty result"].append(code)
    if present & loops: cases["loop service"].append(code)
    if known - present: cases["service not in operation"].append(code)
    if present - known: cases["service missing from routes"].append(code)
    if known - present and len(at_stop[code]) <= len(body["Services"]): cases["not in operation, hidden by the count check"].append(code)
    for s in body["Services"]:
        buses = [s[k] for k in ("NextBus", "NextBus2", "NextBus3")]
        if not buses[0]["EstimatedArrival"]: cases["first bus blank"].append(code)
        if buses[0]["EstimatedArrival"] and not buses[1]["EstimatedArrival"]: cases["second bus missing"].append(code)
        if buses[1]["EstimatedArrival"] and not buses[2]["EstimatedArrival"]: cases["third bus missing"].append(code)
        for b in buses: cases[f"load {b['Load'] or 'blank'}"].append(code)
    
cases = {k: list(dict.fromkeys(v)) for k, v in sorted(cases.items())}
(out / "index.json").write_text(json.dumps({"now": started.replace(microsecond=0).isoformat(), "cases": cases}, indent=1))
for name, found in cases.items():
    print(f"{name}: {len(found)} stops, e.g. {found[:4]}")
