# Service details

A sheet with a bus's operator, category and frequency, and the rest of its route from the stop the user came from.

## Sub-features

- `details-facts` shows operator, category and four frequency bands.
- `details-route` shows the number of previous stops, then the stops from here to the end.
- `details-open-stop` closes the sheet and opens another stop.
- `details-close` goes back to where the user was.

## How to get to it (user POV)

- Tap a bus on a stop's screen.
- Tap a bus under `Favorite Buses`.

## Driving it with the simulator tool

Preconditions: the baseline. Bus 7 is running.

- **Open from a stop.** Tap `Hotel Grand Pacific, 01012 | Victoria St, 52 m`, then tap the row `Bus 7, to`. The heading `Bus 7 Details` appears.
- **Facts.** `Operator, SBST`, `Category, TRUNK` and `From 06:30 to 08:30, 09-12 mins` appear.
- **Route.** `27 previous stops`, then `Hotel Grand Pacific, 01012 | Victoria St` as the first stop.
- **Go on.** Tap `Opp Bugis Stn Exit C, 01112 | Victoria St`. The sheet closes, and the header reads `Opp Bugis Stn Exit C` and `01112 | Victoria St` with that stop's buses.
- **Close.** Go back, open the details again and tap `Close`. The same stop is on screen. Its times can be newer, because they refresh at once.
- **Open from a favorite.** Add bus 7 as in [favorites.md](favorites.md), tap `Favorite Buses`, then tap the row `Bus 7, to`. The same sheet appears. Tap `Opp Bugis Stn Exit C, 01112 | Victoria St`. The stop opens inside the `Favorite Buses` tab, and going back leads to the favorites. Remove the favorite afterwards.
- **Proof.** Shots of the sheet and of the stop that it leads to.

## Gotchas

- A bus that is `Not In Operation` has no details. The row is text, not a button.
- Facts and stop counts come from the bundled data, until that is 30 days old. Then the app downloads newer data in live mode, and a difference from this file is not a bug by itself.
- After a new snapshot, compare with `sqlite3 src/SGLandTransport/Resources/Network.sqlite "select * from service where number='7'"`. It prints one row per direction. Bus 7 at 01012 is direction 2.
- The heart is outside the row's frame. Tap the center of the row, not its right end.
