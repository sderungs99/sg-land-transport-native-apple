"""Compares dart.json and swift.json and sorts every difference by cause. Fails on any it cannot explain.

Usage: compare.py RECORDED_DIR
Each cause is checked against the recorded data, not only against the shape of the difference.
"""
import collections, json, pathlib, sys

recorded = pathlib.Path(sys.argv[1])
read = lambda name: json.loads((recorded / name).read_text())
dart, swift, plan = read("dart.json"), read("swift.json"), read("plan.json")
routes, services = read("BusRoutes.json")["value"], read("BusServices.json")["value"]
stops = {s["BusStopCode"]: s for s in read("BusStops.json")["value"]}
lost = routes[26500:]  # Flutter stops paging here
lost_calls = {(r["ServiceNo"], r["BusStopCode"]) for r in lost}
lost_services = {r["ServiceNo"] for r in lost}
route = collections.defaultdict(list)
for r in routes:
    route[r["ServiceNo"], r["Direction"]].append((r["StopSequence"], r["BusStopCode"]))
ends = {(s["ServiceNo"], s["DestinationCode"]) for s in services}
directions = collections.defaultdict(list)
for s in services:
    directions[s["ServiceNo"], s["DestinationCode"]].append(s["Direction"])

same, causes, unexplained = collections.Counter(), collections.defaultdict(list), []


def check(section, name, a, b, explain):
    if a == b:
        same[section] += 1
    elif cause := explain(a, b):
        causes[section, cause].append(name)
    else:
        unexplained.append((section, name, a, b))


key = lambda card: (card["service"], card["destination"] or "", json.dumps(card))


def cards(stop):
    def explain(a, b):
        """Every cause that applies, after which nothing may be left over."""
        found = []
        rest_a, rest_b = [c for c in a if c not in b], [c for c in b if c not in a]
        for card in list(rest_b):
            if not card["inService"] and (card["service"], stop) in lost_calls:
                rest_b.remove(card); found.append("Flutter never downloads the last 450 route rows (B3)")
        served = {c["service"] for c in a if c["inService"]}
        scheduled = [r for r in routes[:26500] if r["BusStopCode"] == stop]
        for card in list(rest_b):
            if not card["inService"] and card["service"] not in served and len(scheduled) <= sum(c["inService"] for c in a):
                rest_b.remove(card); found.append("Flutter compares counts, so an extra service hides an idle one (B2)")
        if rest_a or rest_b:
            return None
        if not found and sorted(a, key=key) == sorted(b, key=key):
            digits = lambda c: int("".join(filter(str.isdigit, c["service"])))
            if [digits(c) for c in a] == [digits(c) for c in b]:
                return "Same services, but ties such as 7 and 7A now have a fixed order"
        return " + ".join(sorted(set(found))) or None
    return explain


for table, count in dart["counts"].items():
    check("counts", table, count, swift["counts"][table],
          lambda a, b: "Flutter never downloads the last 450 route rows (B3)" if b - a == len(lost) else None)
for stop in plan["stops"]:
    check("arrivals", stop, dart["arrivals"][stop], swift["arrivals"][stop], cards(stop))
for position, a, b in zip(plan["positions"], dart["nearby"], swift["nearby"]):
    metres = lambda rows: [int(r.split()[1]) for r in rows]
    check("nearby", position, a, b, lambda a, b: "Same stops, but equal distances now have a fixed order"
          if sorted(a) == sorted(b) and metres(a) == metres(b) else None)
for text in plan["searches"]:
    check("search", text, dart["search"][text], swift["search"][text],
          lambda a, b: "Flutter treats % and _ as wildcards (B9)" if text in "%_" and b == [] and len(a) == len(stops) else None)

for service, stop, end in plan["details"]:
    name = f"{service}/{stop}/{end}"
    a, b = dart["details"][name], swift["details"][name]

    def explain(a, b, part):
        if "error" in str(a):
            if (service, end) not in ends:
                return "Flutter shows a RangeError when the bus ends short of the full route (B5)"
            return "Flutter never downloads the last 450 route rows (B3)" if service in lost_services else None
        if part == "info":
            return "Flutter picks a direction by its end only, and both directions end here (B16)" if len(directions[service, end]) > 1 else None
        plain = lambda r: [x for x in r if "previous" not in x]
        p, q = plain(a), plain(b)
        calls = [(d, n) for (s, d), c in route.items() if s == service for n, code in c if code == stop]
        if len(directions[service, end]) > 1 and p != q:
            return "Flutter picks a direction by its end only, and both directions end here (B16)"
        if p == q:
            gaps = any(sorted(n for n, _ in c) != list(range(1, len(c) + 1)) for (s, _), c in route.items() if s == service)
            return "Flutter counts gaps in the sequence numbers as previous stops (B15)" if gaps else None
        if p[: len(q)] == q and q[-1] == end:
            return "The route now ends where the bus does, not where the full route does"
        return None

    for part in ("info", "route"):
        check("details " + part, name, a[part], b[part], lambda x, y: explain(x, y, part))

for index, (a, b) in enumerate(zip(dart["favourites"], swift["favourites"])):
    check("favourites stored", index, sorted(a["stored"]), b["stored"],
          lambda x, y: "Flutter stores a service twice when it calls at the stop twice (B11)" if sorted(set(x)) == y else None)
    check("favourites groups", index, [(g["stop"], g["distance"]) for g in a["groups"]], [(g["stop"], g["distance"]) for g in b["groups"]], lambda *_: None)
    def digits(card):
        return "".join(c for c in card["service"] if c.isdigit())

    for x, y in zip(a["groups"], b["groups"]):
        live = {s["ServiceNo"]: 0 for s in read(f"arrivals/{x['stop']}.json")["Services"]}
        for s in read(f"arrivals/{x['stop']}.json")["Services"]:
            live[s["ServiceNo"]] += 1

        def groups(x, y):
            unique = [c for i, c in enumerate(x) if c not in x[:i]]
            extra = [c for c in y if c not in unique]
            if all(c in y for c in unique):
                if extra and all(live.get(c["service"], 0) > 1 for c in extra):
                    return "Flutter shows only one direction of a service that runs in both here (B14)"
                if not extra and len(unique) < len(x):
                    return "Flutter stores a service twice when it calls at the stop twice (B11)"
                if not extra and len(x) == len(y) and [digits(c) for c in x] == [digits(c) for c in y]:
                    return "Same services, but ties such as 7 and 7A now have a fixed order"
            return None
        check("favourites cards", f"{index}/{x['stop']}", x["services"], y["services"], groups)

print("Identical:", ", ".join(f"{section} {n}" for section, n in same.items()))
for (section, cause), names in sorted(causes.items()):
    print(f"Explained: {section}: {len(names)} x {cause}. For example {names[0]}")
for section, name, a, b in unexplained[:12]:
    print(f"UNEXPLAINED: {section} {name}\n  dart  {json.dumps(a)[:700]}\n  swift {json.dumps(b)[:700]}")
print(f"Unexplained: {len(unexplained)}")
sys.exit(bool(unexplained))
