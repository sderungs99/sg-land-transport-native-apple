# Conversion results

Measured on 29 December 2026 against live LTA DataMall data. Behaviour by behaviour, see [parity-checklist.md](parity-checklist.md).

## Decisions

| Question | Decision | By |
|---|---|---|
| Minimum iOS | iOS 26 | Sascha |
| Firebase Analytics, Crashlytics, Performance, Remote Config | Removed | Sascha |
| iCloud and push capabilities | Removed | Sascha |
| Animated city header | Rebuilt with Core Animation, no dependency | Sascha |
| API key | Login keychain on a Mac, secret variable in Xcode Cloud. See [datamall-key.md](datamall-key.md) | Sascha |
| Storage | SQLite | Prototype below |
| First launch | Data ships inside the app and is refreshed after 30 days | Prototype below |
| Favourites refresh | One request per stop, at most 4 at a time | Prototype below |

## Prototypes

### Storage

Full dataset, release build on a Mac, median of 5 runs.

| | SwiftData | SQLite | Property list in memory |
|---|---|---|---|
| Import | 1,654 ms | 57 ms | 141 ms |
| Extra memory at peak | 25.7 MB | 1.9 MB | 11.4 MB |
| Open | 11 ms | 4 ms | 110 ms |
| Nearby query | 0.41 ms | 0.10 ms | 0.14 ms |
| Search query | 5.65 ms | 1.18 ms | 13.8 ms |
| Route query | 1.03 ms | 0.02 ms | under 0.01 ms |
| Size on disk | 3.6 MB | 1.6 MB | 1.0 MB |

The app later changed to read the 1.5 MB SQLite file into memory. SQLite refuses to read a file that is replaced while open, which is what a refresh does.

### First launch

| | Stops ready | Everything ready |
|---|---|---|
| Sequential, as in Flutter | 0.4 to 0.8 s | 5.6 to 6.1 s |
| 4 at a time | 0.2 to 0.4 s | 1.8 to 3.5 s |
| 8 at a time | failed in 4 of 5 runs | |
| 16 at a time | failed in 5 of 5 runs | |
| Sequential, 150 ms added delay | 2.3 to 2.4 s | 16.6 to 17.5 s |
| 4 at a time, 150 ms added delay | 0.7 to 0.8 s | 4.8 to 5.0 s |
| Bundled data | about 4 ms, also offline | the same |

DataMall rejects bursts, which is why 8 and 16 fail. Bundled data adds 1.5 MB to the app (0.6 MB compressed).
Killed after 5,000 route rows, the Flutter app deleted everything and started again. The native app keeps the old file until the new one is complete.

### Favourites refresh

| | 12 favourites | 6 favourites, 150 ms added delay |
|---|---|---|
| Sequential | 488 to 688 ms | 1,190 to 1,318 ms |
| All at once | 94 to 120 ms | 210 to 274 ms |
| One request per stop | 76 to 221 ms | 197 to 226 ms |

One request per stop is as fast as all at once and needs half the requests.

## Same input, same output

`tools/parity/run.sh` runs recorded responses through the Dart and the Swift code with a fixed clock: 179 stops, 44 positions, 14 searches, 738 details and 6 sets of favourites.
There are no unexplained differences. The explained ones are:

| Area | Cases | Reason |
|---|---|---|
| Arrivals | 5 | A service without buses was hidden (B2) |
| Arrivals | 4 | Route rows that Flutter never downloads (B3) |
| Arrivals | 5 | Same services. Ties such as 7 and 7A now have a fixed order |
| Counts | 1 | 26,500 route rows in Flutter, 26,950 in the native app (B3) |
| Details | 13 | Flutter shows a RangeError (B5) |
| Route | 81 | Flutter counts gaps as previous stops (B15) |
| Route | 11 | Missing route rows (B3) |
| Route | 13 | Flutter shows a RangeError (B5) |
| Favourites | 2 | Only one of two directions was shown (B14) |
| Favourites | 2 | A service was stored twice (B11) |
| Search | 2 | `%` and `_` were wildcards (B9) |

## Completeness

The app's own download, paged until an empty page, gives 5,212 stops, 803 services and 26,950 route calls in 3.5 s. The bundled file has the same totals.

## Upgrade

Flutter 21.0.0 was built, installed in an iOS 27.3 simulator, and given two favourites by tapping. The native app was installed over it and launched twice.

- Both favourites, the last used section, the first launch date and the launch count carried over.
- The second launch added nothing twice.
- The old preferences and `db.sqlite` were unchanged (same checksum).
- The old bus-stop key was seeded by hand, because version 21 no longer writes it. That is weaker evidence. It became one favourite per service, once.

## Accessibility

Apple's audit runs on five screens in light mode, dark mode and at the largest text size, and on Search in light mode. The test ignores four kinds of finding, and writes each one to the test log:

- Findings without an element. They point at system bars and at the dimmed screen behind a sheet.
- Anything inside the system search field, such as its small clear button.
- Contrast of rows that fade out behind the tab bar, the navigation bar or the end of a sheet. The test scrolls and audits contrast a second time.
- Contrast that the test measures as at least 4.5:1 from the pixels, and text size for labels that `testTextGrows` proves to grow.

At the largest text size, iOS shortens the large title "Favorite Buses".

## Performance

Release build, iOS 27.3 simulator.

- Launch: 1.94 s, against 1.51 s for an empty list app measured the same way. Most of it is the simulator. In Instruments, decoding the city header is the largest launch cost in the app's own code, at about 65 ms.
- Scrolling: 0.38 s of CPU time for a 2.6 s scroll. The simulator does not report hitches.
- Polling: a request every 21 s (20 s plus the request) while arrivals are visible. None in 40 to 45 s behind the details sheet, on another tab or in the background. One at once on return.
- Location: updates end when arrivals cover the nearby list and when the app goes to the background.

## Tests

- 39 unit tests, on iPhone with iOS 27.3. The first 36 also passed on iOS 26.5.
- 22 flow tests, on iPhone (iOS 26.5) and iPad (iOS 27.3). `testLocationNotFound` came later and ran on iPhone (iOS 27.3) only. `testSkylineLeavesAndReturns` came later and ran on both, and on iPhone with iOS 27.3.
- 5 accessibility tests: light on iPad, dark and Search on iPhone and iPad, largest text and text growth on iPhone.

`testDark` needs a device in dark mode: `xcrun simctl ui <device> appearance dark`.

## Open gaps

- Nothing has run on a real device. Launch time, scrolling hitches and battery use are only known from the simulator.
- Stored values can read as missing when iOS starts an app before the device is first unlocked. The app now loads favourites only when its first screen appears, but this cannot be reproduced in a simulator.
- `LSD`, the code for limited standing, comes from LTA's guide. It did not appear in the recorded responses, which were not taken in the evening peak.
- Service 358 towards 77009 can show the wrong direction, because both directions end there (B16).
- Upgrading was tested with a local debug build of Flutter 21.0.0, not with the App Store build.

## Before a release

- Archive with a DataMall key, see [datamall-key.md](datamall-key.md). Without one, the archive fails. A well-formed key that DataMall rejects is not detected.
- Decide on the app icon. The three circles in this project are not the map pin of the current app.
- Run `tools/build_snapshot.py` so that the bundled data is recent.
- Update the App Store privacy label, because Firebase is gone.
- The DataMall key can be extracted from the app, as it could from the Flutter version.
- Check that LTA's terms allow shipping its data inside the app, and the attribution they ask for.
