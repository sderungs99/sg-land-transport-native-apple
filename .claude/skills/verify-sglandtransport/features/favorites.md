# Favorites

A heart next to each bus saves it. The `Favorite Buses` tab shows the saved buses under their stops with live times.

## Sub-features

- `favorite-add` saves a bus at a stop.
- `favorite-list` shows it under its stop, with the distance. The nearest stop comes first.
- `favorite-offline` explains a failure and offers `Retry`.
- `favorite-keep` survives closing the app.
- `favorite-remove` removes it from either screen.
- `favorite-empty` explains how to add one.
- `favorite-import` takes over the favorites of the old Flutter app.

## How to get to it (user POV)

- Tap the heart next to a bus on a stop's screen.
- Tap `Favorite Buses` in the tab bar.
- Tap the heart next to a bus there to remove it.

## Driving it with the simulator tool

Preconditions: the baseline, with `favorites` missing or empty in `verify stored`.

- **Empty.** Tap `Favorite Buses`. `No Favorites` and `Tap the favorites icon on any bus arrival to add a bus to your favorites` appear. Tap `Nearby Stops`.
- **Add.** Tap `Hotel Grand Pacific, 01012 | Victoria St, 52 m`, then `Add bus 7 to favorites`. The label becomes `Remove bus 7 from favorites` and the heart is filled.
- **Stored.** `verify stored` lists `01012~7` under `favorites`.
- **List.** Tap `Favorite Buses`. `Hotel Grand Pacific`, `52 m` and a row that starts with `Bus 7, to Bedok Int` appear.
- **Keep.** Stay on `Favorite Buses`, then `verify launch`. The app opens there with the same row. It opens the tab that was used last, so from `Nearby Stops` it opens that.
- **Remove.** Tap `Remove bus 7 from favorites`. `No Favorites` appears, and `verify stored` shows an empty `favorites`.
- **Remove at the stop.** Add the bus again, then tap `Remove bus 7 from favorites` on the stop's screen. The label goes back to `Add bus 7 to favorites`.
- **Import.** `verify launch --recorded --flutter-favorite 01012~7 --flutter-favorite 14381~123`, tap `Favorite Buses`. Bus 7 is under `Hotel Grand Pacific`, and bus 123 has two rows, one per direction. The stop with bus 123 is second and shows its distance in meters, `3967 m`.
- **Nearest first.** Repeat the import with `--at 1.27413,103.82554`, which is at the stop of bus 123. `Blk 109` with `0 m` is now first, and `Hotel Grand Pacific` with `3927 m` second. At Bras Basah, the order by distance is the same as by code, so it proves nothing.
- **Two directions, one favorite.** Tap the heart of either bus 123 row by position, because both have the same label. Both rows disappear. `verify launch --recorded --keep` does not import them again.
- **No position.** `verify launch --recorded --location off --flutter-favorite 14381~123 --flutter-favorite 01012~7 --flutter-favorite 01012~12e`, tap `Favorite Buses`. The stops have no distance and are sorted by code. `Bus 12e, Not In Operation` is listed with a heart, and is not a button.
- **Offline.** `verify launch --recorded --failures 1 --flutter-favorite 01012~7`, tap `Favorite Buses`. `Can't Load Arrivals` and `No Internet connectivity` appear instead of the saved buses. Tap `Retry` within 20 s. Bus 7 appears.
- **Proof.** Shots of the heart before and after, of the list after the relaunch, and of the empty list. `verify shot` adds the stored values.

## Gotchas

- Do not read the app's `.plist` file. After quick changes it is up to 10 s old. `verify stored` asks the service that the app writes to, and is current.
- On a wide display, the offline recipe needs `--at 0,0`. Otherwise the nearest stop takes the failure.
- The list refreshes every 20 s while a bus's details are next to it, and pauses while their sheet covers it.
- A filled heart alone is no proof. The relaunch is.
- A favorite is a bus **at one stop**. Bus 7 at the next stop still has an empty heart.
- Live and recorded launches store separately. A favorite from one is missing in the other.
