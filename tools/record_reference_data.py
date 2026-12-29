"""Pages BusStops, BusServices and BusRoutes until an empty page and writes one JSON file each.

Usage: record_reference_data.py OUTPUT_DIR
"""
import json, pathlib, sys, time
from concurrent.futures import ThreadPoolExecutor

import lta

out = pathlib.Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
secret = lta.key()


def page(dataset, skip):
    return lta.get(dataset, secret, **{"$skip": skip})


for dataset in ("BusStops", "BusServices", "BusRoutes"):
    started, rows, sizes, skip, done = time.time(), [], [], 0, False
    metadata = None
    with ThreadPoolExecutor(4) as pool:
        while not done:
            skips = [skip + i * lta.PAGE for i in range(4)]
            for body in pool.map(lambda s: page(dataset, s), skips):
                metadata = metadata or body["odata.metadata"]
                if not body["value"]:
                    done = True
                elif done:
                    raise SystemExit(f"{dataset}: rows after an empty page")
                else:
                    sizes.append(len(body["value"]))
                    rows += body["value"]
            skip += 4 * lta.PAGE
    (out / f"{dataset}.json").write_text(json.dumps({"odata.metadata": metadata, "value": rows}, ensure_ascii=False))
    print(f"{dataset}: {len(rows)} rows, {len(sizes)} non-empty pages, last page {sizes[-1]}, {time.time()-started:.1f}s")
