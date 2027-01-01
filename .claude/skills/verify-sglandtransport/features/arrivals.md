# Arrivals

A stop's screen lists its bus services with the next three arrivals and how full each bus is. It refreshes itself every 20 s.

## Sub-features

- `arrivals-times` shows up to three times per service: `Arr`, minutes or `n/a`.
- `arrivals-load` shows the load as a three-bar meter, a color and a spoken label, with a legend: one green bar for `Seats available`, two orange for `Standing available`, three red for `Limited standing`.
- `arrivals-refresh` updates every 20 s and on pull.
- `arrivals-not-running` marks services without buses as `Not In Operation`.
- `arrivals-offline` explains a failure and offers `Retry`.

## How to get to it (user POV)

- Tap a stop under `Nearby Stops`.
- Tap a stop in the results of `Search`.
- Tap a stop on the route in a bus's details.

## Driving it with the simulator tool

Preconditions: the baseline.

- **Open.** Tap `Hotel Grand Pacific, 01012 | Victoria St, 52 m`. Rows such as `Bus 7, to Bedok Int, 5 minutes, Standing available, 15 minutes, Seats available, ...` appear, sorted by number.
- **Compare with LTA.** `verify doctor` prints how many services are on the road at 01012. The same number of rows do not say `Not In Operation`.
- **Automatic refresh.** Take a shot, wait 60 s without touching the app, take another. At least one time has changed.
- **Legend.** Swipe up twice from (360, 1200) to (360, 500). `Seats available`, `Standing available` and `Limited standing` appear below the last row.
- **Not running.** `verify launch --recorded`, open the same stop. A text `Bus 12e, Not In Operation` appears. It is not a button.
- **Offline.** `verify launch --recorded --failures 1`, open the same stop. `Can't Load Arrivals`, `No Internet connectivity` and `Retry` appear.
- **Retry.** Tap `Retry` within 20 s. The rows appear.
- **Pull to refresh.** Repeat the offline launch. Swipe from (360, 500) to (360, 1200) within 20 s. The rows appear.
- **Proof.** Shots before and after the refresh or the retry.

## Gotchas

- The automatic refresh also recovers from the recorded failure after 20 s. If you are slower than that, `Retry` and pull prove nothing. Launch again.
- In recorded mode the clock stands still, so times never change.
- Recorded mode has buses for 01012 and 14381 only. Every other stop shows all its services as `Not In Operation`.
- Refreshing pauses while a bus's details are open.
- On a wide display, the offline recipe needs `--at 1.296848,103.852536`. The stop is then open from the start, with the failure.
- The label of the back button is either the name of the previous screen or `Back`, and can stay `Back`. Tap it by position, at (68, 150).
- `inspect` gives the spoken text, the screen a shorter one: `Arriving` is `Arr`, `5 minutes` is `5 min`, `No estimate` is `n/a`.
- When a refresh fails after times have loaded, the rows stay under a notice with `Showing times from` and `Retry`. No recipe reaches it: `--failures` only fails the first requests. Report it as not covered.
