# Search

Finds bus stops by name, road or code while the user types, without a network connection.

## Sub-features

- `search-match` finds text anywhere in name, road or code, in any case, and highlights it.
- `search-open` opens the arrivals of a result.
- `search-none` says that nothing matches.
- `search-prompt` explains what to enter.

## How to get to it (user POV)

- iPhone: tap the round `Search` button next to the tab bar. The keyboard opens. `Close` returns to the tab before it.
- iPad: tap the round `Search` button at the bottom right, then the search field.
- iPhone Duo: as on iPhone, in every pose.

## Driving it with the simulator tool

Preconditions: the baseline.

- **Prompt.** Tap `Search`. `Enter a name, road or bus stop code.` appears.
- **Focus.** On iPhone the field has the focus and the keyboard is open. On iPad no keyboard opens, so `inspect` with `match_key: "role"` and `marker: "TextField"`, then tap the center of its frame. The keyboard appears.
- **Name.** `text` with `grand pac`. The only result is `Hotel Grand Pacific, 01012 | Victoria St`, with `Grand Pac` highlighted in the screenshot.
- **Open.** Tap that result. The header reads `Hotel Grand Pacific` and buses appear.
- **Open on a wide display.** The results stay on the left, the buses appear on the right and the keyboard closes.
- **Code.** Go back, tap the field, then `press_key` `select_all` and `text` with `01012`, which replaces the old text. The same stop appears.
- **Road.** Replace the text with `victoria st`. Stops with `Victoria St` in the second line appear.
- **None.** Replace the text with `%`. `No Results for “%”` appears. It is not a wildcard.
- **Proof.** Shots of the results with the highlight and of the stop that opened.

## Gotchas

- Do not tap the field by its label. The prompt in the middle of the screen has the same text.
- `text` adds to what is in the field, unless that is selected.
- On iPhone the field sits above the keyboard, with `Close` next to it. On iPad it moves to the top when it gets the focus. Inspect again before you tap by position.
- `press_key` hides the keyboard of the simulator, and it stays hidden after a relaunch. On iPhone the field is then at the bottom of the screen. Use `set_keyboard` with `state: "show"` before you check that the keyboard opens.
- The app does not return to `Search` after a relaunch. It opens the tab that was used before it.
