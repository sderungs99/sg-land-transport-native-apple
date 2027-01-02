---
name: verify-sglandtransport
description: Launch SG Land Transport (the SwiftUI bus arrivals app in src/) in its own iOS simulator, drive it as a user would, and save proof. Use after changing anything a user can see or tap, when asked to verify, try, run or screenshot the app, or to reproduce a bug in nearby stops, arrivals, favorites, service details or search.
---

# Verify SG Land Transport

The app is an iPhone and iPad app. There is no server. Each run gets its own simulator, build folder and evidence folder, so runs never share state with the user's simulators.

Run every command from the repository root. `V` stands for the helper:

```bash
V=.claude/skills/verify-sglandtransport/scripts/verify
```

## Launch

```bash
$V up
```

This creates a simulator named `SGLT Verify <run> <time>`, builds Debug, installs, allows location, sets the position to Bras Basah and launches the app on live data. It takes about a minute, so give the command a timeout of 5 minutes. It prints the simulator's UDID and the evidence folder.

- iPad: `$V up --device "iPad Pro 11-inch (M5)"`. It uses the newest installed iOS that supports the device.
- iPhone Duo: `$V up --device "iPhone Duo"`. See [iPhone Duo](#iphone-duo) for what is different.
- A second run next to the first: prefix every command with `VERIFY_RUN=<name>`. The default run is `main`. `up` refuses to touch a run that is already up. If you did not start that run, use another name.
- After a code change: `$V rebuild`. It keeps the stored favorites and the launch mode.

**Ready** means that content is on screen. `up` returning is not enough. Attach to the UDID, then `inspect` until this button exists:

```
Hotel Grand Pacific, 01012 | Victoria St, 52 m
```

After a later launch, the app opens the tab that was used last. On `Favorite Buses`, ready means `No Favorites` or a row with times.

### Live or recorded

| | Command | Use it for |
|---|---|---|
| Live | `$V launch` | The default. The real path: LTA DataMall, Core Location, the real clock, the app's own stored values |
| Recorded | `$V launch --recorded` | States that live data cannot produce on demand: offline, loading, no position, a service that is not in operation |

Recorded mode is `UITestScenario` in Debug builds. It replaces DataMall, Core Location and the clock (13:51:07 on 29 December 2026), and stores values separately. It has arrivals for stops 01012 and 14381 only. Each recorded launch starts with nothing stored, unless you add `--keep`. `$V launch --help` lists the options. A proof from recorded mode says nothing about the network, the key or location permission, so say which mode you used.

## Doctor

```bash
$V doctor
```

Run it first whenever something looks off. It changes nothing and exits with 1 if a check fails: the simulator is ours and booted, the app is running, the installed app is this run's build, the build matches the sources, and in live mode DataMall accepts the key.

- `build matches the sources` fails: `$V rebuild`.
- `app is running` fails: the app crashed or was closed. Look in `~/Library/Logs/DiagnosticReports` for a new `SGLandTransport` report before you launch again.
- No DataMall key: the user has to add it, see `docs/datamall-key.md`. Never print the key. Use recorded mode meanwhile and say so.

## Drive

Use the `mcp__Claude_Code_iOS_Simulator__control` tool and pass the UDID as `device` in every call.

1. `attach` once per run. It also shows the user the live panel.
2. `inspect` lists what is on screen, with labels and frames.
3. `tap` with `marker` set to the **whole** label and `read_screen: true`. The result lists the new screen.
4. `text` types into the focused field.

Rules that come from this app:

- Labels of arrival rows contain the countdown and change every 20 s, such as `Bus 7, to Bedok Int, 5 minutes, Standing available, ...`. Find the row with `inspect` and `marker: "Bus 7, to"`, then tap the center of its frame.
- Rows run on behind the tab bar. Before you tap by position, check that the point is above the `Tab Bar` group. If it is not, swipe up first.
- Coordinates in the recipes are for the default iPhone 18 Pro. On iPad the rows and tabs are elsewhere, so take positions from `inspect`.
- Send a `screenshot` in the same message after each tap. In auto mode, the permission check rejects a tap when there is no current screenshot. Several taps can go in one message if each is followed by its own `screenshot`.

[features/README.md](features/README.md) lists the features and the recipe for each.

### iPhone Duo

- `set_posture` with `closed`, `half_open` or `open` moves the hinge, and `rotate` turns the device. Wait 5 s after each before you take a screenshot. Put the posture and the rotation back when you are done.
- The closed device shows the iPhone layout, also in landscape. Half open and open show the wide one, see [features/README.md](features/README.md#wide-displays).
- `read_screen` does not work. Use `inspect` after each tap.
- Every pose has its own tap space, so take a new screenshot after each move.
- `shot` needs `--display 1` for the outer display or `--display 3` for the inner one. The picture of the inner display can be turned by 90 degrees.

### Without the simulator tool

The UI tests drive recorded data from a terminal. They replace a recipe only for the behavior that they assert:

```bash
UDID=$(python3 -c 'import json;print(json.load(open(".verify/runs/main/state.json"))["udid"])')
xcodebuild test -project src/SGLandTransport.xcodeproj -scheme SGLandTransport -destination "id=$UDID" \
  -derivedDataPath .verify/runs/main/DerivedData -only-testing:SGLandTransportUITests/FlowTests/testFavouriteRoundTrip
```

Do not use `idb`. With Xcode 27.3 it reads the screen, but its taps fail because it cannot find SimulatorKit.

## Evidence

```bash
$V shot favorite-added --proves "Tapping the heart adds bus 7 at 01012" --tree <<'EOF'
<the lines of the tap and inspect results that matter>
EOF
```

This writes `NN-favorite-added.png` and `.txt` to `.verify/evidence/<time>-<run>/`. The text file holds the launch mode, the claim, the values that the app has stored, and the lines from standard input. `run.json` next to it names the commit, the uncommitted files and the device. Git ignores `.verify/`.

A proof meets all of these:

- It uses the path a user takes: taps and typing. Do not write to the app's stored values.
- It shows the action and the result: one shot before and one after.
- It checks side effects too. For favorites, that is `$V stored` and a relaunch.
- You looked at the screenshot, not only at the labels. Labels do not show clipped text, colors or overlaps.
- It covers every entry point that the feature file lists, or names the ones it left out.

## Cleanup

```bash
$V down
```

This deletes the simulator and the build, which contains the DataMall key in plain text. Run it after failed runs too. The evidence stays. The helper only deletes the simulator that it created. Never shut down other simulators, and never quit Simulator or `xcodebuild` by name.
