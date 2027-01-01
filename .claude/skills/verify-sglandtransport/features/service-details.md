# Service details

A bus's operator, category and frequency, and its route as a line from the stop the user came from. It is a sheet, except under `Favorite Buses` on a wide display, where it is next to the list.

## Sub-features

- `details-facts` shows operator, category and four frequency bands. The current one says `Now`. A band without buses shows `n/a`.
- `details-route` shows the number of previous stops, then the stops from here to the end. Stops at a train station have a train icon.
- `details-previous` lists the previous stops after a tap, and hides them after another.
- `details-open-stop` closes the sheet and opens another stop.
- `details-close` goes back to where the user was.

## How to get to it (user POV)

- Tap a bus on a stop's screen.
- Tap a bus under `Favorite Buses`.

## Driving it with the simulator tool

Preconditions: the baseline. Bus 7 is running.

- **Open from a stop.** Tap `Hotel Grand Pacific, 01012 | Victoria St, 52 m`, then tap the row `Bus 7, to`. The heading `Bus 7 Details` appears.
- **Facts.** `7  to Bedok Int, SBS Transit · Trunk` and `9–12, Morning, 06:30–08:30` appear. The band that covers the time in Singapore says `Now` in place of its name. From midnight to 06:30 none does.
- **No buses in a band.** Bus 12e at the same stop, if it is running, has `No service, Morning, 06:30–08:30`. The screen shows `n/a`.
- **Route.** `27 previous stops`, then `Hotel Grand Pacific, 01012 | Victoria St` as the first stop.
- **Previous stops.** Tap `27 previous stops`. The list starts with `Clementi Int, 17009 | Clementi Ave 3`. Tap `27 previous stops` again, and it is gone.
- **Go on.** Tap `Opp Bugis Stn Exit C, 01112 | Victoria St, Train station`. The sheet closes, and the header reads `Opp Bugis Stn Exit C` and `01112 | Victoria St` with that stop's buses.
- **Close.** Go back, open the details again and tap `Close`. The same stop is on screen. Its times can be newer, because they refresh at once.
- **Open from a favorite.** Add bus 7 as in [favorites.md](favorites.md), tap `Favorite Buses`, then tap the row `Bus 7, to`. The same sheet appears. Tap `Opp Bugis Stn Exit C, 01112 | Victoria St, Train station`. The stop opens inside the `Favorite Buses` tab, and going back leads to the favorites. Remove the favorite afterwards.
- **Open from a favorite on a wide display.** The details are next to the list, without `Close`, and the row is highlighted. Tap `Opp Bugis Stn Exit C, 01112 | Victoria St, Train station`. Its buses take the place of the details.
- **Fold.** On iPhone Duo, close the device while details are next to the favorites. They are now a sheet. Open the device. They are next to the favorites again.
- **Proof.** Shots of the sheet and of the stop that it leads to.

## Gotchas

- The train icon is part of a stop's label, as `, Train station` at the end. A tap with a `marker` needs the whole label. The header of the stop does not have it.
- A bus that is `Not In Operation` has no details. The row is text, not a button.
- Facts and stop counts come from the bundled data, until that is 30 days old. Then the app downloads newer data in live mode, and a difference from this file is not a bug by itself.
- After a new snapshot, compare with `sqlite3 src/SGLandTransport/Resources/Network.sqlite "select * from service where number='7'"`. It prints one row per direction. Bus 7 at 01012 is direction 2.
- The heart is outside the row's frame. Tap the center of the row, not its right end.
