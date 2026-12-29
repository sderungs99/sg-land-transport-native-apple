# Search

Finds bus stops by name, road or code while the user types, without a network connection.

## Sub-features

- `search-match` finds text anywhere in name, road or code, in any case, and highlights it.
- `search-open` opens the arrivals of a result.
- `search-none` says that nothing matches.
- `search-prompt` explains what to enter.

## How to get to it (user POV)

- Tap `Search` in the tab bar, then the search field.

## Driving it with the simulator tool

Preconditions: the baseline.

- **Prompt.** Tap `Search`. `Enter a name, road or bus stop code.` appears.
- **Focus.** `inspect` with `match_key: "role"` and `marker: "TextField"`, then tap the center of its frame. The keyboard appears.
- **Name.** `text` with `grand pac`. The only result is `Hotel Grand Pacific, 01012 | Victoria St`, with `Grand Pac` highlighted in the screenshot.
- **Open.** Tap that result. The header reads `Hotel Grand Pacific` and buses appear.
- **Code.** Go back, tap the field, then `press_key` `select_all` and `text` with `01012`, which replaces the old text. The same stop appears.
- **Road.** Replace the text with `victoria st`. Stops with `Victoria St` in the second line appear.
- **None.** Replace the text with `%`. `No Results for “%”` appears. It is not a wildcard.
- **Proof.** Shots of the results with the highlight and of the stop that opened.

## Gotchas

- Do not tap the field by its label. The prompt in the middle of the screen has the same text.
- `text` adds to what is in the field, unless that is selected.
- The field moves to the top when it gets the focus, and `Close` appears next to it. Inspect again before you tap by position.
- The app does not return to `Search` after a relaunch. It opens the tab that was used before it.
