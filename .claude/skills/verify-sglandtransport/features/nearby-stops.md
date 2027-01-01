# Nearby stops

The first tab lists the bus stops within 500 m of the user, nearest first, and explains itself when there is no position.

## Sub-features

- `nearby-list` shows name, code, road and distance.
- `nearby-open` opens the arrivals of a stop.
- `nearby-nearest` opens the nearest stop by itself on a wide display.
- `nearby-move` follows the user to another place.
- `nearby-empty` says that no stop is within 500 m.
- `nearby-no-position` tells "still looking", "not found" and "location is off" apart.

## How to get to it (user POV)

- Open the app. It starts here, unless `Favorite Buses` was used last.
- Tap `Nearby Stops` in the tab bar.

## Driving it with the simulator tool

Preconditions: the baseline.

- **List.** `inspect`. The first buttons are `Bras Basah Cplx, 01019 | Victoria St, 16 m` and `Hotel Grand Pacific, 01012 | Victoria St, 52 m`. Distances ascend.
- **Open.** Tap `Hotel Grand Pacific, 01012 | Victoria St, 52 m`. The header reads `Hotel Grand Pacific` and `01012 | Victoria St`.
- **Nearest.** On iPad or an open iPhone Duo, launch. The arrivals of `Bras Basah Cplx` are next to the list without a tap. They stay when the position changes.
- **Move.** Go back to the list, then `xcrun simctl location <udid> set 1.3521,103.9448` without a relaunch. The Victoria St stops give way to others. Set `1.29685,103.853` afterwards.
- **Empty.** `verify launch --recorded --at 0,0`. The text `No Bus Stops Nearby` appears.
- **Looking.** `verify launch --recorded --stuck`. The text `Looking for nearby bus stops...` stays.
- **Not found.** `verify launch --recorded --location not-found`. The text `Can't Find Your Location` appears.
- **Off.** `verify launch --recorded --location off`. `Location Is Off` and the button `Open Settings` appear. The other tabs still work.
- **Proof.** One shot of the list and one after the change of place or state.

## Gotchas

- `verify up` allows location, so the permission prompt never appears. To see it, run `xcrun simctl privacy <udid> reset location com.saschaderungs.ltaDatamall`, then `verify launch`.
- Moves of less than 5 m are ignored on purpose.
- The skyline is behind the title of the list, in the top 40 % of the screen. On a wide display it is only as wide as the list, and lower. On an iPhone, about six stops are fully visible, and two in landscape.
- The skyline fades out within the first 150 points of scrolling. A plain title bar is right after that, and wrong at the top of the list.
