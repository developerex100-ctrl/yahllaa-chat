# games: API inventory

Every route the feature registers. App routes live in `Routes/api.php` (mounted under `/api`, middleware `auth:sanctum`, `checkLatestToken`, `generalBan`, `update.last.seen`); panel routes are the registry screens and `Routes/admin.php`. Tests: `Tests/Feature/GamesAppApiTest.php` (one real request per app route, with a bearer token), the app side in the app repo `test/features/games/games_calls_test.dart` (path, page parameter, the keys it reads, a failed call ends as an error value).

## App API

| Method and path | Switch gate | Parameters | Answer the app reads | App caller | Test |
|---|---|---|---|---|---|
| GET `/api/all-games1/v2/catalogue` | `appFeatureEnable:games` | none | `data.full[]` (id, custom_id, name, image, url, high, screen_mode, mini_url, type) | `GamesRemoteDataSoursImp.fetchGames('outer')` | `test_the_catalogue_answers_the_games_with_a_url...` |
| POST `/api/all-games1/update-game` | `appFeatureEnable:games` | `game_id` | `success` (true / false), `message`, `data` (200 / 404) | `openGame(id)` reads `success` | `test_update_game_sets...`, `test_update_game_refuses...` |
| GET `/api/users/play` | `appFeatureEnable:games` | `page` | `data[]` of users (`id`, `profile.image`), `paginates.meta.current_page` / `last_page` | `fetchGamers(page)` | `test_users_play_lists_the_online_players...` |
| GET `/api/users/stop-play` | none | none | `message` | `stopGamers()` | `test_update_game_sets...` (second half) |

Every route refuses a visitor with no token (`test_every_app_api_refuses_a_visitor_with_no_token`); the three gated ones refuse while the games switch is closed (`test_the_closed_switch_stops...`).

## Panel routes (permission `admin`)

| Method and path | Screen |
|---|---|
| GET `admin/all-games`, `/create`, `/{id}`, `/{id}/edit`; POST `admin/all-games`; PUT/PATCH and DELETE `admin/all-games/{id}`; POST `admin/all-games/import-json` | the games catalogue (Tests: `AllGamesGridImageUrlTest`, `RequiredFieldsAreRequiredOnCreateTest`, `GamesFeatureSwitchTest`) |
| GET and POST `admin/games-access-settings` | Game Conditions (`GamesFeatureSwitchTest`, `GamesVisibilityRuleTest`) |
| GET `admin/coin-game-users-reports`, `coin-game-users/ajax`, `/details`, `/details-ajax`, `/round-orders`, `/show` | Player Reports (`GamesPanelSlotsTest`, `GameCellsTest`) |
| GET `coin-game-archive-report` | the archive report (`admin` middleware) |
| POST `admin/users/{id}/toggle-can-play` | the can-play switch (`CanPlayFormFieldTest`, `TestChargeRouteBypassesRechargeGateTest`) |

The provider callbacks (`/api/leader-cc-game/*` and the bare mount) belong to the add-on: see `Modules/GamesUtd/API-INVENTORY.md`.

The `questions` table is left in place on purpose: the questions screen and the two app routes that read it are gone (11-10), the table and its migration stay so no data is dropped.
