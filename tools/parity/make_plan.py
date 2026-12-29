"""Chooses the inputs for the comparison. Usage: make_plan.py RECORDED_DIR"""
import collections, json, pathlib, sys

recorded = pathlib.Path(sys.argv[1])
index = json.loads((recorded / "arrivals/index.json").read_text())
arrivals = {p.stem: json.loads(p.read_text())["Services"] for p in sorted((recorded / "arrivals").glob("[0-9]*.json"))}
stops = json.loads((recorded / "BusStops.json").read_text())["value"]
known = {s["BusStopCode"]: s for s in stops}

# Exactly on a stop, between stops, in the sea, in Johor, and spread over the island.
positions = [[1.29685, 103.853], [1.3521, 103.8198], [1.1, 103.9], [1.4655, 103.7578]]
positions += [[s["Latitude"] + 0.0004, s["Longitude"] - 0.0003] for s in stops[::131]]

searches = ["o", "or", "orchard", "ORCHARD", "83139", "0101", "blk 1", "Bras Basah Rd", "zzz", "%", "_", "'", "opp ", "é"]
details = sorted({(s["ServiceNo"], stop, s["NextBus"]["DestinationCode"]) for stop, services in arrivals.items() for s in services})

with_services = [stop for stop, services in arrivals.items() if services and stop in known]
pairs = [f"{stop}~{s['ServiceNo']}" for stop in with_services[::9] for s in arrivals[stop][:3]]
idle = collections.defaultdict(set)
for route in json.loads((recorded / "BusRoutes.json").read_text())["value"][:26500]:
    idle[route["BusStopCode"]].add(route["ServiceNo"])
missing = [f"{s}~{n}" for s in with_services for n in sorted(idle[s] - {a["ServiceNo"] for a in arrivals[s]})][:4]
here = [1.29685, 103.853]
twice = [f"{stop}~{service}" for stop in with_services
         for service, n in collections.Counter(s["ServiceNo"] for s in arrivals[stop]).items() if n > 1][:3]
favourites = [
    {"services": pairs, "position": here}, {"services": pairs, "position": None},
    {"services": list(reversed(pairs)) + missing, "position": here}, {"services": twice, "position": here},
    {"legacy": with_services[:2], "position": here}, {"legacy": with_services[:1], "services": pairs[:2], "position": here},
]
plan = dict(now=index["now"], stops=list(arrivals), positions=positions, searches=searches, details=details, favourites=favourites)
(recorded / "plan.json").write_text(json.dumps(plan, indent=1))
print({key: len(value) for key, value in plan.items() if key != "now"})
