# Parity checklist

This lists what a user can see in the Flutter app (version 21.0.0, commit `66c8c9c`) and the check that proves the native app does the same.
Dart paths are relative to `lib/src/`. "Diff" means the Dart and Swift outputs on the same recorded input are compared by `tools/parity/run.sh`.

Status values: `todo`, `pass`, `gap`.

## Nearby stops

| ID | Behaviour | Dart source | Check | Status |
|---|---|---|---|---|
| N1 | Location permission is requested when the Nearby tab opens and has not been decided | `user_location/location_service.dart:28` | UI test `locationPrompt` | todo |
| N2 | With location denied or switched off, a message says so. Other tabs keep working | `features/bus_stops/presentation/bus_stop_list_nearby.dart:52` | UI test `locationDenied` | todo |
| N3 | Before the first position: "Looking for nearby bus stops..." | `features/bus_stops/presentation/bus_stop_list_loading.dart:28` | UI test `lookingForStops` | todo |
| N4 | First launch shows progress for stops, services and routes | `features/bus_stops/presentation/bus_stop_list_loading.dart:19`, `database/db_init_notifier.dart:20` | UI test `firstLaunchProgress` | todo |
| N5 | Stops within 500 m, inclusive, measured before rounding. Haversine with radius 6,378,137 m | `features/bus_stops/application/bus_stops_service.dart:39` | Diff `nearby` | todo |
| N6 | Distance rounds to the nearest metre and sorts ascending | `features/bus_stops/application/bus_stops_service.dart:41` | Diff `nearby` | todo |
| N7 | The last known position is used first, then each move of 5 m or more | `features/bus_stops/presentation/bus_stop_list_nearby.dart:34`, `user_location/location_service.dart:83` | Unit `nearbyFollowsPosition` | todo |
| N8 | Row: description, "code \| road", "N m", disclosure indicator | `features/bus_stops/presentation/bus_stop_card/bus_stop_card.dart:26` | UI test `nearbyToArrivals` | todo |
| N9 | Tapping a row opens arrivals for that stop | `features/bus_stops/presentation/bus_stop_card/bus_stop_card.dart:48` | UI test `nearbyToArrivals` | todo |
| N10 | No stops in range: empty list. Native shows a standard empty state | `features/bus_stops/presentation/bus_stop_list_nearby.dart:82` | UI test `noStopsNearby` | todo |
| N11 | Location updates stop when the list goes away | `features/bus_stops/presentation/bus_stop_list_nearby.dart:30` | Unit `locationStops`, Instruments | todo |

## Arrivals at a stop

| ID | Behaviour | Dart source | Check | Status |
|---|---|---|---|---|
| A1 | Header shows the stop's description, code and road | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list_screen.dart:29` | UI test `nearbyToArrivals` | todo |
| A2 | Legend: "Seats Avail.", "Standing Avail.", "Limited Standing" | `features/bus_arrivals/presentation/bus_stop/bus_load_legend.dart:26` | UI test `loadIsNotColourOnly` | todo |
| A3 | Fetch at once, then every 20 s | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:27`, `features/bus_arrivals/presentation/bus_arrival_config.dart:3` | Unit `pollsEveryTwentySeconds` | todo |
| A4 | Services sort by the digits in their number | `features/bus_arrivals/application/bus_arrivals_service.dart:49` | Diff `arrivals` | todo |
| A5 | Three times per service. Under 60 s, or in the past: "Arr". Otherwise whole minutes rounded down, "Nmin" | `features/bus_arrivals/domain/next_bus_model.dart:26` | Diff `arrivals`, unit `countdown` | todo |
| A6 | A missing bus shows "n/a" with no load | `features/bus_arrivals/domain/next_bus_model.dart:57`, `features/bus_arrivals/presentation/bus_arrival_card/bus_arrival_time.dart:17` | Diff `arrivals` | todo |
| A7 | Load colour green, amber or red. Native adds a symbol and a spoken label | `palette.dart:9`, `features/bus_arrivals/presentation/bus_arrival_card/bus_arrival_time.dart:22` | Diff `arrivals`, UI test `loadIsNotColourOnly` | todo |
| A8 | "to <destination>" from the first bus's destination code | `features/bus_arrivals/application/bus_arrivals_service.dart:102`, `features/bus_arrivals/presentation/bus_arrival_card/bus_arrival_card_header.dart:55` | Diff `arrivals` | todo |
| A9 | Services on the route table but absent from the response show "Not In Operation" and do not open details | `features/bus_arrivals/application/bus_arrivals_service.dart:63`, `features/bus_arrivals/presentation/bus_arrival_card/bus_arrival_card.dart:46` | Diff `arrivals`, UI test `notInOperation` | todo |
| A10 | Pull to refresh | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:109` | UI test `pullToRefresh` | todo |
| A11 | Spinner while loading | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:161` | Unit `arrivalsPhases` | todo |
| A12 | A failed request shows its message and Retry | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:162`, `custom_exception.dart:3` | UI test `offlineRetry`, unit `errorMessages` | todo |
| A13 | Tapping a service in operation opens its details | `features/bus_arrivals/presentation/bus_arrival_card/bus_arrival_card.dart:45` | UI test `serviceDetails` | todo |
| A14 | Heart toggles the favourite, and the state is kept | `features/bus_arrivals/presentation/bus_arrival_card/favorite_toggler.dart:33` | UI test `favouriteRoundTrip` | todo |
| A15 | Polling stops when the screen goes away | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:20` (auto-dispose) | Unit `pollingStops`, Instruments | todo |
| A16 | "Last Update: Today, HH:mm", only when Remote Config `show_last_refresh_time` is true. The default is false | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:92`, `features/firebase/remote_config_service.dart:25` | Depends on the Firebase decision | todo |

## Service details

| ID | Behaviour | Dart source | Check | Status |
|---|---|---|---|---|
| D1 | Title "Bus N Details", shown as a modal | `features/bus_services/presentation/bus_service_screen.dart:23`, `routing/app_router.dart:44` | UI test `serviceDetails` | todo |
| D2 | Operator and category | `features/bus_services/presentation/bus_service_details.dart:51` | Diff `details` | todo |
| D3 | Four frequency bands, "N mins" | `features/bus_services/presentation/bus_service_details.dart:81` | Diff `details` | todo |
| D4 | Route from the current stop to the end, in order | `database/database.dart:390` | Diff `details` | todo |
| D5 | "N previous stops" first, unless this is the first stop | `features/bus_routes/application/bus_routes_service.dart:31` | Diff `details` | todo |
| D6 | Tapping a route stop closes details and opens that stop's arrivals | `features/bus_routes/presentation/bus_route_tile.dart:33` | UI test `routeStopOpensArrivals` | todo |
| D7 | Loading and error states | `features/bus_routes/presentation/bus_route.dart:87`, `features/bus_services/presentation/bus_service_details.dart:114` | Unit `detailsForUnknownDestination` | todo |

## Favourites

| ID | Behaviour | Dart source | Check | Status |
|---|---|---|---|---|
| F1 | Saved services are grouped under their stop with name, code, road and distance | `features/bus_arrivals/presentation/favorites/bus_arrival_list_favorites.dart:60` | Diff `favourites` | todo |
| F2 | Groups sort by distance when a position is known | `features/bus_arrivals/application/bus_arrivals_service.dart:285` | Diff `favourites` | todo |
| F3 | Services in a group sort naturally by number | `features/bus_arrivals/application/bus_arrivals_service.dart:179` | Diff `favourites` | todo |
| F4 | A service with no response shows "Not In Operation" | `features/bus_arrivals/application/bus_arrivals_service.dart:213` | Diff `favourites` | todo |
| F5 | Refresh at once, then every 20 s | `features/bus_arrivals/presentation/favorites/bus_arrival_list_favorites.dart:31` | Unit `pollsEveryTwentySeconds` | todo |
| F6 | "Looking for favorites..." while loading | `features/bus_arrivals/presentation/favorites/bus_arrival_list_favorites.dart:158` | Unit `favouritesPhases` | todo |
| F7 | Empty text explains how to add a favourite | `features/bus_arrivals/presentation/favorites/bus_arrival_list_favorites.dart:128` | UI test `emptyFavourites` | todo |
| F8 | Error shows its message and Retry | `features/bus_arrivals/presentation/favorites/bus_arrival_list_favorites.dart:137` | UI test `offlineRetry` | todo |
| F9 | Removing a favourite here removes the row | `features/bus_arrivals/presentation/bus_arrival_card/favorite_toggler_controller.dart:27` | UI test `favouriteRoundTrip` | todo |
| F10 | Old bus-stop favourites (`favouriteBusStopsKey`) become one favourite per service at the stop | `features/bus_arrivals/application/bus_arrivals_service.dart:293` | Diff `favourites`, unit `legacyStopFavourites` | todo |
| F11 | Favourites work without location, with no distance shown | `user_location/location_service.dart:123` | Diff `favourites` | todo |

## Search

| ID | Behaviour | Dart source | Check | Status |
|---|---|---|---|---|
| S1 | Prompt "Search for bus stops" | `features/search/application/custom_search_delegate.dart:23` | UI test `searchToArrivals` | todo |
| S2 | Matches description, code or road, anywhere, ignoring ASCII case, on each keystroke | `database/database.dart:263` | Diff `search` | todo |
| S3 | Results keep the dataset's order | `database/database.dart:268` | Diff `search` | todo |
| S4 | The matched text is highlighted | `features/bus_stops/presentation/bus_stop_card/bus_stop_card.dart:26` | Unit `highlight` | todo |
| S5 | Empty query shows nothing. No match: native shows the standard empty search state | `features/search/presentation/search_result.dart:20` | UI test `searchNoResults` | todo |
| S6 | A result opens arrivals | `features/search/presentation/search_result.dart:49` | UI test `searchToArrivals` | todo |

## App

| ID | Behaviour | Dart source | Check | Status |
|---|---|---|---|---|
| G1 | Two sections, "Nearby Stops" and "Favorite Buses". The last one used is restored | `features/home/presentation/dashboard_screen_controller.dart:11` | UI test `remembersTab`, unit `importsRememberedTab` | todo |
| G2 | Share sends "Check out SG Land Transport here: https://sglandtransport.app" with the subject "SG Land Transport" | `features/home/presentation/drawer.dart:39` | UI test `share` | todo |
| G3 | About shows name, version, "free \| ad-free \| open-source", the text and six links | `features/home/presentation/drawer.dart:26`, `features/about/presentation/about.dart:17` | UI test `about` | todo |
| G4 | About also offers open-source licences (from `AboutListTile`) | `features/home/presentation/drawer.dart:26` | UI test `about` | todo |
| G5 | Review prompt on a launch at least 7 days after the first and the 10th or later. Prompting resets both | `features/rate_app/application/rate_app_service.dart:17` | Unit `reviewPrompt*` | todo |
| G6 | Reference data refreshes after 30 days | `database/database.dart:64` | Unit `refreshesAfterThirtyDays` | todo |
| G7 | Animated city header behind the title | `features/home/presentation/dashboard_screen.dart:93` | Your decision | todo |
| G8 | "Buses" drawer row does nothing | `features/home/presentation/drawer.dart:21` | Not ported: it has no effect | todo |
| G9 | iPhone and iPad, all current orientations | `ios/Runner/Info.plist` | UI tests on both | todo |
| G10 | Analytics screen views and searches, Crashlytics, Performance | `routing/app_router.dart:18`, `main.dart:19` | Your decision | todo |

## Suspected Flutter bugs

| ID | Suspicion | Dart source | Reproduced | Native |
|---|---|---|---|---|
| B1 | DataMall sends `LSD` for limited standing. The palette has `LDS`, so the fullest buses look as empty as those with seats | `palette.dart:12` | todo | Fix |
| B2 | Missing services are only looked for when the route table has more rows than the response, so a short-working extra or a stop visited twice hides or skews the check | `features/bus_arrivals/application/bus_arrivals_service.dart:74` | todo | Fix: compare the sets |
| B3 | Paging stops at fixed offsets (stops 5000, services 500, routes 26000) | `database/database.dart:123`, `:164`, `:204` | todo | Fix: page until empty |
| B4 | Without a position every distance counts as 0, so groups follow table order | `features/bus_arrivals/application/bus_arrivals_service.dart:285` | todo | Sort by stop code |
| B5 | Details for a destination that is not in the service table show a raw `RangeError` | `features/bus_services/presentation/bus_service_details.dart:24`, `features/bus_routes/application/bus_routes_service.dart:31` | todo | Fix |
| B6 | A service in the response whose first bus is blank passes an empty destination to the router | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:131` | todo | Fix |
| B7 | A refresh deletes each table before downloading it, so a failed 30-day refresh leaves no offline data | `database/database.dart:121`, `:162`, `:202` | todo | Fix: replace in one step |
| B8 | One failed poll replaces good arrivals with a full-screen error | `features/bus_arrivals/presentation/bus_stop/bus_arrival_list.dart:162` | todo | Keep the last data and say it is stale |
| B9 | `%` and `_` in a search act as wildcards | `database/database.dart:271` | todo | Fix |
| B10 | A service number with no digits makes sorting throw | `features/bus_arrivals/application/bus_arrivals_service.dart:50` | todo | Fix |
| B11 | Legacy import adds a service twice when it calls at the stop twice. One tap then removes only one copy | `features/bus_arrivals/application/bus_arrivals_service.dart:313` | todo | Fix |
| B12 | The first-load error on Nearby has no Retry | `features/bus_stops/presentation/bus_stop_list_nearby.dart:86` | todo | Add Retry |
| B13 | The route starts at the first visit when a service calls at the stop twice | `database/database.dart:335` | todo | To decide on data |
