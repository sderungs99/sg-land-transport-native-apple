# SG Land Transport verification map

The maintained source for checking what users can see and do. Read this first, then follow the file of the feature. Commands, tools and proof standards are in [../SKILL.md](../SKILL.md).

## Baseline

- `verify up` has run and `verify doctor` passes.
- The position is Bras Basah (1.29685, 103.853), and the app is on `Nearby Stops`.
- `verify stored` shows no `favorites`, or an empty list, which is what stays after the last one is removed. If a bus is listed, remove it in the app.
- Recorded recipes start with their own `verify launch --recorded ...`. Go back with `verify launch`.

## Conventions

- **Tap `X`** means `tap` with `marker: "X"` and `read_screen: true`, then a `screenshot`.
- **Tap the row `X`** means `inspect` with `marker: "X"`, then `tap` the center of the frame, because the whole label changes.
- Bus services, times and loads depend on the time of day. If bus 7 is not running, use another service of the stop and say so.
- Stop names and codes come from the bundled `Network.sqlite`. A new snapshot can change them.

## Wide displays

The recipes describe an iPhone in portrait. An iPad and the inner display of iPhone Duo have room for two columns:

- The list stays on the left, and what was opened from it is on the right. There is nothing to go back to, and the open row is highlighted.
- `Nearby Stops` opens the nearest stop by itself, once. In recorded mode that stop makes the first request, so it takes the failure of `--failures 1`. Add `--at 1.296848,103.852536` to make `Hotel Grand Pacific` the nearest, or `--at 0,0` to have none.
- `Favorite Buses` and `Search` show `No Bus Selected` and `No Bus Stop Selected` on the right until something is opened.
- `tap` with `marker` can refuse a row on the left, because the list on the right reaches below it. Tap the center of its frame.
- Folding and unfolding iPhone Duo keeps the tab, the stop, the stops opened from a route and the search text. Check this after every change of navigation, in both directions.

## Reporting

- Name the sub-feature, the entry point and the mode (live or recorded) with every proof.
- Report a step that you could not do, with the reason. Do not count it as verified through another path.

## Shape of a feature file

An H1 and one paragraph, then `Sub-features`, `How to get to it (user POV)`, `Driving it with the simulator tool` and `Gotchas`. No implementation details.

## Features

- [Nearby stops](nearby-stops.md): the list around the user, and what it shows without a position.
- [Arrivals](arrivals.md): live times at a stop, loads, refresh, offline.
- [Favorites](favorites.md): add, find, keep and remove a bus.
- [Service details](service-details.md): facts and route of a bus, and going on to another stop.
- [Search](search.md): find a stop by name, road or code.

The remembered tab is covered by `Keep` in Favorites and the last gotcha in Search. Not mapped yet: the `More` menu (About, Share), landscape. `docs/parity-checklist.md` lists every behavior and its automated test.
