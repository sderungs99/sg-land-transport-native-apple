---
name: verify-refresh-order
description: Check that an older refresh of live bus arrivals never overrides the times of a newer one, by running the real LiveData.refresh through every order of overlapping refreshes. Use after changing LiveData, poll, whileVisible, the Retry button, pull to refresh, or how ArrivalsScreen or FavoritesScreen load arrivals, and when arrival times jump back, a favorite vanishes from the list, or a connection error shows over current times.
---

# Verify the order of refreshes

**Property:** an older refresh never overrides the times that a newer one put on screen, neither with its own times nor with its error.

**Harm:** someone waiting for a bus sees older times presented as current, sees an error over times that are fine, or loses a favorite from the list until the next refresh.

A screen can have several refreshes under way: the 20 s timer, pull to refresh and Retry all call the same `LiveData.refresh`. On a slow network, the answers can arrive in any order.

## Does a change need this check?

Yes, if it touches a file in [Coverage](#coverage), or adds another caller of `LiveData.refresh`:

```bash
grep -rnE "LiveData<|\.refresh\(|refreshable|RetryButton" src/SGLandTransport
```

## Run

From the repository root. It takes about 10 seconds and needs only Xcode. It was written with Xcode 27.3 (Swift 6.4.4), and runs on the Mac without a simulator.

```bash
.claude/skills/verify-refresh-order/scripts/check
```

It compiles the working tree's `LiveData.swift` with `scripts/RefreshOrders.swift`, holds every request open, and answers them in every possible order.

| Exit code | Meaning |
|---|---|
| 0 | Every rule holds |
| 3 | Only known findings: rules listed in `KNOWN` in `check` |
| 1 | `NEW BREAK`: a rule that used to hold is broken |
| 2 | The check could not run, or no longer fits the code |

| Rule | In plain words | Status |
|---|---|---|
| `newestTimesShown` | The times of an older refresh never replace those of a newer one | Holds |
| `noOutdatedFailure` | The failure of an older refresh is never shown over newer times | Holds |
| `failureKeepsTimes` | Once times were loaded, a failed refresh never removes them | Holds |
| `leavingIsSilent` | A refresh that was cancelled by leaving the screen never shows a failure | Holds |

## Findings

None are open. The check first found that `LiveData.refresh` applied every answer, no matter when its refresh started. An older refresh could replace newer times, hide a favorite that was just added, or show its error over newer times. `LiveData` now numbers each refresh and ignores results older than `value`. `LiveUpdateTests.anOlderRefreshNeverOverridesANewerOne` covers an older refresh that loads and one that fails.

If a new break cannot be fixed now, add its rule to `KNOWN` in `check` and describe it here. Do not change a rule to hide it.

## Read a break

The check prints the shortest order of steps that breaks the rule, and what is on screen after each step. "Times from refresh 2" means the value that refresh 2 loaded.

Follow the steps in the app's code:

- **Every step can happen in the app:** it is a real bug, because the result comes from the real `LiveData`. Report the steps. Do not loosen the rule.
- **A step cannot happen:** the explorer allows too much. Correct `Screen.steps` or `Screen.take` in `RefreshOrders.swift`, and name the code that rules the step out.
- **`did not send its request at once` or `did not end after its answer`:** `LiveData.refresh` now waits somewhere else, for example for an earlier refresh. The two steps per refresh no longer describe it. Add the new step to the explorer.
- **`Does not compile`:** the interface of `LiveData` changed, or the build settings did. Compare `FLAGS` in `check` with `SWIFT_VERSION`, `SWIFT_DEFAULT_ACTOR_ISOLATION` and `SWIFT_APPROACHABLE_CONCURRENCY` in `src/SGLandTransport.xcodeproj/project.xcproj`.

## Coverage

Sync commit: `37132161250319db22391595d2b258f9ba85ed00`

The check lists the covered files that changed since this commit.

| Code | How it is covered |
|---|---|
| `LiveData.refresh` in `src/SGLandTransport/Model/LiveData.swift` | Runs for real |
| `poll` and `WhileVisible` in `src/SGLandTransport/Model/LiveData.swift` | Described by `Step.open`, `.timer` and `.leave`: refresh at once, one at a time, cancel when hidden |
| `LiveRows`, `StaleNotice` and `RetryButton` in `src/SGLandTransport/Features/Arrivals/LiveRows.swift` | Described by `Step.retry`: only while a failure is shown, in a task that nobody cancels |
| `.refreshable`, `.whileVisible` and `refresh()` in `src/SGLandTransport/Features/Arrivals/ArrivalsScreen.swift` | Described by `Step.pull`, `.open` and `.leave` |
| `.refreshable`, `.whileVisible` and `refresh()` in `src/SGLandTransport/Features/Favorites/FavoritesScreen.swift` | The same |

**Bounds:** every order of up to 4 refreshes with 1 visit elsewhere, and of up to 3 refreshes with 2 visits. A visit elsewhere is another tab, the details sheet or the background. A break that needs more than that is not found.

**Assumptions**

- `LiveData` is on the main actor, so a refresh runs without interruption from its start to the `await` on `load`, and from the answer to its end.
- The refresh that started last has the best answer. For favorites this is certain, because it asked for the current ones. For times, DataMall could in theory answer an older request with newer times.
- iOS runs one pull to refresh at a time, and may or may not cancel it when the user leaves. Both are tried.
- A cancelled request can still end at any later time, with times or an error.

**Not covered:** an older refresh that ends after a newer one failed (if it loads, its times replace the newer error, and if it fails, its error does), the SwiftUI views themselves, `DataMallClient`, whether `poll` keeps its 20 s (`LiveUpdateTests.pollsEveryTwentySeconds`), whether a failure is always shown, whether `loadedAt` and `checkedAt` are right (`LiveUpdateTests.aFailedRefreshKeepsTheLastArrivals`), and the animation in `BusQueue`.

## Update

After an intended change to covered code:

1. Compare each changed file with its row in the table. Correct `Step`, `Screen.steps` and `Screen.take` if the callers changed, and the table with them.
2. If a finding is fixed, remove its rule from `KNOWN` in `check` and update Findings. If the text of `LiveData.refresh` changed, adjust `BREAKS` in `check` to it.
3. Show that the rules can still fail. This breaks a temporary copy of `LiveData.swift` once per rule, and takes about 25 seconds:

   ```bash
   .claude/skills/verify-refresh-order/scripts/check --self-test
   ```

4. Run `check` again.
5. Move the sync commit to the commit that holds the change, but only after you confirmed that the table and the explorer describe the code at that commit.
