# Changelog: games_utd

## [2.1.26] - 2026-12-02
- Bundles games 1.5.17.
- UTD Games is a feature of its own (W-109, owner 12-02: «UTD Games is a package on its own»). It is no longer an add-on of the games feature: `kind` is `feature`, there is no `parent`, and the market page names no other feature (no `addon_of`, only Profile in `requires`, no «Games feature» text in any of the 12 languages; the page says the games appear on the home screen, in the profile and inside rooms, and that they come from Quantum Nexus). The games feature (`games`: the catalogue, the play log and the entries of the app) is an inner unit shipped inside UTD Games (`bundles: ["games"]` in `feature.json`; the package carries it under `bundled/games`); the dependency on it stays real (`requires: games@^1`, the tables are its), so a buyer who has only the base installs UTD Games from one package. `requires` gains `base:features@1` (a feature with `bundles` needs it: the page says the buyer needs the App Go base from 2026-12-02 or newer) and `profile@^2` (the bundled games unit asks for the Profile feature, free on the market); the market page says so in the 12 languages.
- Nothing moves and nothing is migrated: no migration, no change in the code of the wallet calls, the provider settings, the win marks or the world's purchase, no change in `games_world` (the world stays an add-on of games_utd) and none in the code of `games`: its only change, 1.5.17, is the new ASCII names of eleven pictures, the same bytes. A server that already has games and games_utd 2.1.25 upgrades in place; the switch row `games_utd` of such a server is never touched.
- One behaviour follows from having no parent: the platform keeps an add-on off while its parent is, so closing the `games` switch used to close the whole add-on at the route (404). It no longer does: the provider's settlement calls stay reachable (as the games-closed rule of #434 already wanted), a NEW world order is still refused with 4004 and nothing is charged, a repeat of an order already paid is still answered, and closing `games_utd`'s own switch closes everything with the platform's 404.
- **Mandatory before the virtual world comes back** (Youssef's review, W-109; card W-111): with `games` closed the world's own route stays open now, because nothing closes `games_world` any more when `games` is closed. `WorldController` (`status` and `launchToken`) must check `AppFeatureService::isEnable('games')` itself, with a test. `GamesWorld` is not touched in this release: the world is stopped by the owner and installed at no customer. The guard on the bet path (line 252: a new type 1 bet of any game, the world's included, is refused with 4004 when `games` is closed) is pinned by `GamesClosedRefusesBetsTest`.
- The app: `games_utd/feature.yaml` loses `of: games`, matching the server manifest.
- Tests: `GamesUtdIsAFeatureOfItsOwnTest` (the manifest, the world's parent, the market page in the 12 languages, no new migration, an old buyer's switch row left as it is).

## [2.1.25] - 2026-12-01
- The provider's name stays visible (owner 12-01: the provider will be advertised). The games provider of UTD Games is Quantum Nexus. The settings card (Third Party > Games) says «Game provider · Quantum Nexus», its section is titled «Paths Quantum Nexus calls on this server (reference only)» (Arabic and English), and it shows the three real wallet paths again (get-user-info, change-balance, make-up-orders), the ones Quantum Nexus calls. The translated titles of 2.1.24 stay. The card's title «UTD Games» is no longer translated in Arabic (a product name stays as it is in every language).
- The neutral alias of 2.1.24 is removed: the `utd-games/*` routes and `UtdGamesPathAlias`. 2.1.24 was never published, so no customer has the alias; the routes file is again exactly as it was before 2.1.24. The signature check and the bet and win code are not touched.
- Tests: `UtdGamesNeutralPathTest` and `YoussefW102AliasProbeTest` removed with the alias; `GamesCardNeutralPathsTest` is now `GamesCardProviderPathsTest` (the card names Quantum Nexus and shows the real paths in both languages, and never `utd-games`); the wallet route count is 6 again (`GamesUtdCallbacksStayOpenTest`); the route contract test checks that every route of the wallet controller carries the signature check.

## [2.1.24] - 2026-12-01
- The settings card (Third Party > Games) shows neutral wallet paths, `utd-games/get-user-info`, `utd-games/change-balance` and `utd-games/make-up-orders`, instead of the old ones (W-102, App Go request). The three titles are translated (Arabic and English; they were the raw words `get user info`, `change balance`, `make up orders`). The section is titled «Games paths on this server (reference only)» and the hint under it says these are this server's paths for reference and that only the base address above is handed over; it no longer says the other side adds them.
- The neutral path is the same route, not a copy: the routes file declares a second group, `utd-games`, with the same controller actions, the same exclusions (no log of the body, no throttle) and the same signature check. One class sits in front of it, `UtdGamesPathAlias`, which only names the request by the old path so the signature check picks the same fields to sign; it answers nothing itself, it keeps the base address of the request (a server in a sub-folder or reached through `/index.php`), and a path it does not know is refused by the signature check (4006). The old path (both mounts) is unchanged, so every customer already using it breaks nothing. `takeBet` and `payWin` are not touched.
- Tests: `UtdGamesNeutralPathTest` (both paths reach the same controller actions and pass the same signature check, the same signed call gives the same answer on both, an unsigned, wrongly signed or wrong-key call is refused on all four paths with the same code and moves nothing, and the world's own key is read on the neutral path), `YoussefW102AliasProbeTest` (the alias maps each neutral path to the old one only, keeps the base address, and a path it misses is refused before the controller), `GamesCardNeutralPathsTest` (the card opens for an admin, shows the three neutral paths and the translated titles in both languages, and names no provider).

## [2.1.23] - 2026-12-01
- A world purchase (game id `utd_world`) is charged through the wallet's keyed debit `wallet.charge_coins` under the reason `games-world-purchase` that games_world registers (key `gw:order:<orderId>`; the order id must be `W` + a uuid, a key that already holds another operation is refused with 4005), so it shows in the coin log as a world purchase instead of `coin_game`. A short balance, a world that is off and an order id the ledger key cannot hold are refused as before (4004 / 4005). The games' own bets and wins (`takeBet`, `payWin`) are unchanged. The world's amount is read before any cast and must be a whole positive number (else 4005). Tests in `WorldPurchaseTest`: the ledger type, a short balance (4004, nothing kept, order not claimed), bad amounts, the wallet key alone stopping a second charge (a replay is a success), no payout and no credit path.
- Youssef's wallet review of the world's purchase. The world signs with its own key (`games_world.key`, set per customer in `GAMES_WORLD_KEY`, at least 16 characters): the games provider's key no longer signs the world's game id, and the world's key signs nothing but the world's game id (`change-balance` with type 1 and `get-user-info`; `make-up-orders` and any other game id answer 10004 / 4006). The world's signature joins the fields with a bar and puts the key last (`md5(orderId|gameId|roundId|uid|coin|type|rewardType|token|winId|sessionRef|key)`; `get-user-info`: `gameId|uid|token|sessionRef|key`). The world's `uid` must be a plain whole number (no sign, no leading zero, no text).
- A repeat of a world order is a success only for the payer and the amount recorded on the world's own line (`f_games_utd__world_purchases`); another payer, another amount, or an order id claimed by nothing of the world's answers 4005 and moves nothing. A repeat of an order this player already paid for this amount needs no valid launch token (the signature, the uid and the order are enough, no second charge), and it is answered before the games switch is looked at. A new order still needs a live launch token (an empty one is no token).
- A world order is claimed in its own namespace (`world|<orderId>`), so a make-up order or another game can not take a world order id first.
- With games_world closed a world purchase is refused with 4004 (not a server error). The middleware no longer hands the exception text to the caller (it goes to the log).
- Ziad's review of W-101: on the world's game id the signature is checked first, and the launch token and the paid-order lookup only after it (a caller without the world's key gets 10004 and learns nothing about a token or an order); the provider's path, `takeBet` and `payWin` are unchanged. Tests: an empty or 15-character `GAMES_WORLD_KEY` is no key (a call signed with it is refused with 4005 and moves nothing, 16 characters works), and a wrong signature answers 10004 before the token and the paid-order lookup. The comment on the bar in the world's signature says what it does and does not guard. Youssef's `YoussefW101WorldKeyTest` (W-101 review): an empty, null, 1-character, 15-character or array key refuses both `change-balance` and `get-user-info` with 4005 and moves nothing, an empty world key does not fall back to the provider's key, 16 characters is the floor. The docblock of `worldOrderPaidBy` says what it does now (a paid repeat needs no token at all; looked up after the signature). Comment only, no code change.

## [2.1.22] - 2026-11-27
- Declares the migration `2026_11_26_100000` (the world launch token and purchase tables) in the module's migrations inventory; no code change.

## [2.1.21] - 2026-11-26
- The virtual world's purchases (game id `utd_world`, new `Support/WorldGame`) come through `change-balance`, the only call the world uses. They are read with the world's own launch token (new `Support/WorldLaunchToken`): 32 random bytes kept only as a sha256 in the new table `f_games_utd__world_launch_tokens`, the player's own, 10 minutes, replaced at every entry, checked in the database on every call (no cache) and valid for no Sanctum route. A session token, a Sanctum token (with any ability), an expired, replaced or removed token and another player's token all answer 10003 and move nothing; a launch token on any other game id answers 10003 too. The world only charges: `type` 2 on `utd_world` answers 4005, and `make-up-orders` refuses `utd_world` with a fixed 4005 `Invalid params` (the world never uses it). A world charge moves the wallet like a bet (type `coin_game`) but writes no row in `coin_game_users`, no win mark, no match-played event and no big-win banner, so it never reaches the games ranking or profit; it writes one line in the new table `f_games_utd__world_purchases` (the player and the order), written in the order's own transaction. A retry of an order that line says this same player paid is answered with the current balance and moves nothing, even when the launch token has expired since (the token must still exist and be this player's); a retry by another player is refused. When the games switch is closed the whole add-on is closed with it, the world included. Every other game id behaves exactly as before; `findUserByToken` is unchanged. Migration `2026_11_26_100000`. Tests: `WorldPurchaseTest`.

## [2.1.20] - 2026-11-23
- Arabic texts in standard Arabic: the callback setup page («هذا ما تسلّمه لـUTD»، «الصق هذا السطر فقط…»), the wins with no matching bet page and its limit texts («مكاسب دون رهان مقابل»، «يُعلَّم … ويظهر أولًا»), and the app's «الألعاب غير متاحة لك». No behaviour change

## [2.1.19] - 2026-11-23
- Server text "Smallest amount" in ar.json is "أصغر مبلغ" like the withdrawal feature (one key, one text: ModuleJsonKeyCollisionRatchetTest). No code change.

## [2.1.18] - 2026-11-21
- Arabic texts: "آيدي" (Player ID, Game ID) is now "ID" in `ar.json`, the same rule as 2.1.17: ID is never translated, not even spelled in Arabic letters. No behaviour change

## [2.1.17] - 2026-11-21
- Arabic texts: the general word "معرّف/معرف" is now ID in `ar.json` (round_id, transaction id, agency_id, receiver_id, owner_id, box_id, from_uid) and "آيدي الطلب" of Order ID is now "ID الطلب" like the games feature, by the owner's rule that ID is never translated. No behaviour change

## [2.1.16] - 2026-11-15
- Declares the two new migrations (`2026_11_15_100000`, `2026_11_15_110000`) in the module's migrations inventory; no code change.

## [2.1.15] - 2026-11-15
- The win mark's lookup in the games archive compares `game_id` and `round_id` as text, as the archive stores them (varchar): no `(int)` cast and no digits-only test, so a bet of round `12abc` no longer matches a win of round `12`, and a bet of round `R-12` is found. New index `(user_id, game_id, round_id)` on `coin_game_users_archive` (migration `2026_11_15_110000`, declared in `slots.data.alters`): the lookup of a player with 200 000 archived rounds of one game went from about 640 ms to an index lookup. FEATURE.md says the savepoint of the mark is tried on MySQL/MariaDB only. Tests: `UnmatchedWinMarkTest`.

## [2.1.14] - 2026-11-15
- Every win the provider pays (change-balance type 2 and make-up-orders) is described in the new table `f_games_utd__f_games_utd__game_win_marks`, written in the same transaction as the order claim: the player, the order, the game, the round, the `rewardType`, the amount, whether the same player had a bet in the same round of the same game (today's `coin_game_users`, or the daily archive once it moved), and whether the amount is above the alert limit. A win with no bet is paid exactly as before and marked "no bet" (the provider's documentation has wins with no bet: reward types 3 to 6, and make-up-orders for a bet this server never got); the balance, the answer to the provider and the error codes do not change, and a failure of the mark (its own savepoint) is logged and never fails the win. New page Games > Wins with no matching bet (`unmatched-game-wins`, permission `games_utd.browse-unmatched-wins`): filters by date, player, reward type and amount, the lines over the limit first, one read of 30 lines per page. New number on Games Settings, the alert limit (config `games_utd_unmatched_win_limit`, empty or 0 = no limit, the default). Tests: `UnmatchedWinMarkTest`.

## [2.1.13] - 2026-11-14
- The provider's bet is taken through the wallet's new `CoinDebit::chargeMerged` (the conditional debit, the history line and the coin ledger line written together in the caller's transaction) instead of `chargeWholeUnits` plus two hand-written lines: the controller no longer calls a raw balance door, so `NoCoinHelperWriteOutsideLedgerTest` is green with no baseline entry. No change in any balance, answer or error code (a balance that does not cover the bet is still 4004; a soft-deleted player too). The win stays on `CoinCredit::credit` with the `coin_game` type; `coin_game` is a merged ledger type, which cannot carry a per-row key, so its once-only guard is the order claim in the same transaction (unchanged). Tests: `LeaderCcLedgerTest` (one ledger line and one history line per bet, per win) and the wallet's `CoinDebitMergedTest`.

## [2.1.12] - 2026-11-14
- Corrects the 2.1.11 note. The coin ledger line of a provider bet or win is written inside the same transaction as the balance and the order claim; the `user_coin_logs` line of `coin_game` is a merged type and is still sent after the commit, as before. Behaviour that differs from before: a player who is soft-deleted now gets 10003 on a win and on make-up-orders (and nothing is claimed or written), and 4004 on a bet. A bet above the wallet per-call cap answers 4004 (not a server error the provider would retry). Tests: `LeaderCcLedgerTest`.

## [2.1.11] - 2026-11-14
- Every bet and win of the provider now moves coins through the wallet: the bet through `CoinDebit` (the conditional debit under the row lock) and the win (change-balance and make-up-orders) through `CoinCredit`, with the history line and the coin ledger line written inside the same transaction as the order claim. The history line is no longer written after the commit, so a request that dies in between cannot lose a movement, and no raw `coin_balance` write is left in this feature. Answers, error codes and replay behaviour are unchanged. Tests: `LeaderCcLedgerTest`, `LeaderCcOrderIdempotencyTest`.

## [2.1.10] - 2026-11-10
- Declares its secret in `slots.data.secrets.columns` (`game_provider_settings.app_key`, the provider key the model already stores as an encrypted payload), so `secrets:encrypt --apply` no longer lists GamesUtd as undeclared. No behaviour change.

## [2.1.9] - 2026-11-10
- Finish cleanup (11-10). The provider settings page uses the kit's save bar instead of a hand-made button. Declared `pusher` in `requires_services` (the win broadcast). No behaviour change.

## [2.1.8] - 2026-11-10
- Texts only: the keys the base defines in resources/lang and this feature carried again with the very same text (cleanup J-1110); this feature drops its legacy copies, identical to the base text, of Games. The panel and the API read the same texts from the base. No behaviour change

## [2.1.7] - 2026-11-09
- Wording only: a comment of the win banner job and its test use neutral words (no behaviour change).

## [2.1.6] - 2026-11-09
- The big-win banner on the public ticker channel carries only what it draws (event, name, picture, coins, game picture); the winner's internal user id no longer goes out.

## [2.1.5] - 2026-11-09
- Release housekeeping: 2.1.4 was signed before its last edit (the payload shape test also accepts a cut payload that begins {"iv":). Signed again on the final content. No behaviour change since 2.1.4.

## [2.1.4] - 2026-11-09
- A stored key is taken for an unreadable Crypt payload only when it has the payload's shape (base64 of a JSON object with iv, value and mac); a plain key that merely starts with the same letters is read as it is. Test: `GameProviderSecretTest`.

## [2.1.3] - 2026-11-09
- A provider's `app_key` that is a Crypt payload and does not open (APP_KEY changed, the text cut) reads null instead of the ciphertext, which the signature code used as the signing key. A plain-text key written before it was encrypted is still read as it is. Test: `GameProviderSecretTest`.

## [2.1.2] - 2026-11-08
- The games bar's smallest win (stored as game_map_win_coins, name kept) is registered on Games > Games Settings by this add-on, titled "Games bar: the smallest win shown" with its sentence; it left the visibility conditions card.

## [2.1.1] - 2026-11-06
- get-user-info takes the provider's session reference as optional (the provider's document: "0" or absent means no session); it stays in the signed string when sent, and the signature is checked either way. The app no longer sends it.

## [2.1.0] - 2026-11-06
- The add-on names no room (owner decision 2026-11-06): the provider's session reference keeps its own wire name in one mapping (Support/ProviderFields), the room texts of the lang files, the docs and the listing are removed, and the room-settings secret tests are gone with the rooms.
- App: the games panel inside a room (its two tools and the half-screen sheet) is removed with the room places; a game opens full screen from the games tab.

## [2.0.39] - 2026-11-06
- App only: the loading screen of a web game in the room panel paints from the roles of the look (the panel colours) instead of the fixed dark column, in light and dark.

## [2.0.38] - 2026-11-06
- The loading screen of a game: the Arabic of "Please wait" is the plain "يرجى الانتظار".

## [2.0.37] - 2026-11-05
- The provider's bet call (change-balance, type 1) raises the games.match_played activity once per order (a replay, a win payout and a refused bet raise nothing), so a daily task can ask for game rounds with no room; the useless user_rooms cache forget is gone.

## [2.0.36] - 2026-11-05
- API inventory (API-INVENTORY.md) and real-request tests of get-user-info, the gates and the bare-mount unknown path (LeaderCcProviderApiTest).

## [2.0.35] - 2026-11-05
- The app texts "Games" and "Please check your internet connection" have their Arabic.

## [2.0.34] - 2026-11-05
- The provider callback no longer sends the exception message back in the 500 answer and writes the class and the code to the log (FailureForLog).

## [2.0.33] - 2026-11-01
- The provider callbacks (leader-cc-game get-user-info, change-balance, make-up-orders) have no rate limit again (owner decision): throttle and throttle:api are excluded; the signature check stays.

## [2.0.32] - 2026-10-31
- The provider callbacks keep their own flood ceiling (throttle:6000,1): the route group dropped the bare `throttle` alias, which also removed the ceiling it adds.

## [2.0.31] - 2026-10-31
- Tests that need the rooms feature skip without it (RequiresFeatures).

## [2.0.30] - 2026-10-31
- Feature name and description have en/ar text (`games_utd::feature.*`), the namespace is loaded by the provider; the dropped mic-seat tables are declared.
- App texts have Arabic (`Resources/i18n/app/ar.json`).

## [2.0.29] - 2026-10-30
- Panel accounts have no username: the tests sign in and post an e-mail

## [2.0.28] - 2026-10-29
- Neutral wording and comment cleanup from the final base review; no behaviour change.

## [2.0.27] - 2026-10-29
- Base clean-up round 7: wording, helpers and wire keys the base owned, moved into the features

## [2.0.26] - 2026-10-28
- Base-clean: feature texts moved out of the base language files, small provider registrations

## [2.0.25] - 2026-10-27
- Base-clean round 5: schema baseline, replays, converge migrations, install fixes

## [2.0.24] - 2026-10-27
- Base-clean round 3: lang, scheduled commands, supervisor files, test names and base-only wording follow the features

## [2.0.23] - 2026-10-27
- Base clean final merge: the feature calls, slots and moved classes of the base clean-up waves (no behaviour change).

## [2.0.22] - 2026-10-27
- The big-win banner fires the base Ticker event; no channel mapper registration.
- Reads the base-clean ports from their owning features (new namespaces, optional link declared, inert stand-ins from the owner's Ports::fallbacks()); no behaviour change.

## [2.0.20] - 2026-10-27
- Tells the realtime mapper its public channel by full name.

## [2.0.19] - 2026-10-27
- The Hindi, Indonesian, Turkish and Urdu language files and texts were removed; the base ships Arabic and English only.

## [2.0.18] - 2026-10-27
- Users balances renamed with no alias: users.di is users.coin_balance, users.coins is users.diamond_balance.

## [2.0.17] - 2026-10-27
- clearAgencyCache is asked through the agencies feature call.

## [2.0.16] - 2026-10-27
- Reads the wallet's classes from their new home (Wallet module) and keeps its tests in its own Tests folder: same code, new namespaces.

## [2.0.15] - 2026-10-26
- The feature's tests moved from tests/ into Modules/GamesUtd/Tests (file names and test names identical; only the namespace and paths changed).

## [2.0.14] - 2026-10-27
- Tells the realtime mapper its big-win banner (ChannelMapper::registerBanner).

## [2.0.13] - 2026-10-27
- Re-signed after merging the uid codemod with the panel-on-the-kit views of this release (the views of this feature that moved onto the kit keep the uid wording); no behaviour change of its own.

## [2.0.12] - 2026-10-26
- Its own texts (Arabic and English) now live in this feature's lang files instead of the base's.

## [2.0.11] - 2026-10-26
- The picture of a user is asked of the avatar place (App\Support\Avatar::of) instead of reading the profile row; same picture when the profile feature is installed.

## [2.0.10] - 2026-10-26
- Re-signed after the base batches were merged together (the moved views, tests and places of this release); no behaviour change of its own.

## [2.0.9] - 2026-10-25
- Its tests moved into the module (Modules/GamesUtd/Tests) from the base's tests/ folder; same tests, no code change.

## [2.0.8] - 2026-10-25
- The refusal also covers a lone app_key (any one card field is enough), not only provider_code / provider_name.

## [2.0.7] - 2026-10-25
- A SettingsGuard rule refuses the card's own fields (provider_code, provider_name, app_key; any one of them) when they reach the generic app-settings save, so the provider key is never stored as a plain settings row.

## [2.0.6] - 2026-10-25
- The provider's card brings its own numbers (a view composer) and its health line joins the appgo:watch-disk report (WatchChecks); the base no longer asks the games add-on for the provider status or the settings save (those two contracts left the base). The dedicated game-provider-setting screen is the only save path.

## [2.0.5] - 2026-10-23
- Its replay wrappers load the replay helper from database/migrations/support/ by path (it ships with the migrations; a migration names no app code).

## [2.0.4] - 2026-10-23
- The translation keys only this feature's code uses moved from the base's resources/lang/<code>.json into this module's Resources/lang/<code>.json (same texts, every language): the translator reads them while the feature is enabled, and a base installed alone carries none of them.

## [2.0.3] - 2026-10-23
- Replays, on this feature's tables only, the base migrations of after its first create that touched those tables on a build with every module on (index fixes, user id widenings, double-to-decimal/bigint conversions, dead schema drops): a feature installed later on a base installed alone gets the same schema. A no-op on every server that already had the feature and on a build with every module on.

## [2.0.2] - 2026-10-23
- The provider's catch-all (`leader-cc-game/{any}` on the bare path, answering errorCode 4005 so the provider stops retrying an unknown path) moved here from the base routes/web.php; the base mounts this file through `slots.routes.provider_callbacks` instead of naming the module.
- Requires `wallet@^1`: the coin ledger (`user_coin_logs`, the company wallets, the credit/debit services) is the wallet feature's since 2026-10-23 (owner decision: the wallet is not the base); a base installed alone has no ledger.

## [2.0.1] - 2026-10-22
- The provider's settings card (`admin.settings.game`, shown on the Third Party settings page) moved from the base into this add-on (`games_utd::admin.settings.game`, registered by the provider). Same markup, same form (`admin/game-provider-setting`).

## [2.0.0] - 2026-10-21
Clean separation (owner, 2026-10-21): the mic-seat games cluster is removed (breaking: its uris are gone) and the add-on no longer names the rooms feature.
- Removed: `NewLeaderCCGameController` and `Routes/game.php` (`POST api/webhook/url-games`, `mic-seats`, `user-info`, `sit-down`, `stand-up`, `game-start`, `game-end`), the `verify.utdgames.webhook` middleware, `UtdGamesClient`, the entities `GameSeat`, `GameSession`, `RewardWinnerGame` and `GameProcessedOrder`, the `RewardWinnerGameObserver` and `WebhookGamesSeeder`. Measured 2026-10-21 on all five servers: the three tables had 0 rows, no request reached the routes, and no platform of the provider has mic-seat games on. The app never called `url-games` (it builds the game link itself).
- Dropped tables: `game_seats`, `game_sessions`, `reward_winner_games` (empty; a table that does have a row is left in place). Dropped columns of `game_provider_settings` that nothing reads (`app_id`, `app_secret`, `base_url`, `callback_url`, `channel`, `gsp`, `extra_settings`, `webhook_routes`, `webhook_sign_key_source`, `ip_allowlist`); their values are copied to `game_provider_settings_backup_20261021` first. `down()` brings the tables and columns back (empty).
- The big-win banner no longer goes through the rooms feature's job: it is its own job `BroadcastGameWin` firing the base `BannerEvent` (same event, same payload).
- To get the removed code back, check out commit `0102244e5` (the last commit that has it): `Modules/GamesUtd/Http/Controllers/NewLeaderCCGameController.php`, `Entities/GameSeat.php`, `GameSession.php`, `RewardWinnerGame.php`, `Services/UtdGamesClient.php`.
- Unchanged: the wallet callbacks `leader-cc-game/get-user-info`, `change-balance`, `make-up-orders` (both mounts), the settings card (`admin/game-provider-setting`).

## [1.0.1] - 2026-10-20
- Names the rooms' classes by their new place (the rooms feature moved them from `app/` into its modules; the old names still resolve, but a type-hint or a container key is read as written).
- Behaviour is unchanged.

## [1.0.0] - 2026-10-20
First version as an add-on of `games` (it was part of the games code in the base before).
- Moved into `Modules/GamesUtd`: the provider's wallet callbacks (`LeaderCCgameController`), the UTD webhooks and the launch link (`NewLeaderCCGameController`), the two signature middleware, the provider settings service and model, the seat, session, processed-order, reward-winner and percentage entities, the observers and 17 migrations (same names, same bytes).
- The route files moved with it; `RouteServiceProvider` mounts them from the add-on at the same spot (before `routes/web.php`), so the bare `/leader-cc-game/*` path still wins over the catch-all.
- The provider settings card posts to `GameProviderSettingController::save` (it was `AllGameController::gameSettings` on the catalogue controller); same uri `admin/game-provider-setting`, same permission `edit-games`.
- New switch row `app_features.games_utd`: created with the value of `games` the first time, never touched after.
- Behaviour with the add-on installed is unchanged: same uris, same middleware, same answers, same envelopes.
