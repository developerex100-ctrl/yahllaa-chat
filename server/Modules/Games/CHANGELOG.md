# Changelog: games

## [1.5.17] - 2026-12-02
- The eleven pictures of the fish game in `Resources/public/images/game/` have ASCII names (`fish-gold.png`, `fish-yellow-blue-a.png`, `fish-clown.png`, `fish-blue.png`, `fish-orange.png`, `fish-shark.png`, `fish-purple.png`, `fish-yellow-blue-b.png`, `fish-starfish.png`, `fish-sea-background.png`, `fish-cannon.png`; they were named «العنوان», «العنوان (1)» to «(11)»): the same pictures, byte for byte. A package opened without UTF-8 file names wrote the Arabic names wrong, so the module no longer matched its signature. Nothing in the code, the views, the migrations or the translations named the pictures. Publishing only copies files, so a server that already has the old files keeps them. Test: `ModuleFilesAreAsciiNamedTest` (no file or folder of Games, GamesUtd or GamesWorld has a name outside ASCII).

## [1.5.16] - 2026-12-01
- The type column of the games catalogue (`admin/all-games`) is titled «Provider» (Arabic «المزوّد») and names the game's provider, read from the row's `provider_code`: `utd` is Quantum Nexus (`AllGame::PROVIDER_NAMES`), the one provider today, so every row says «Quantum Nexus» whatever type it was stored with. A code the catalogue does not know shows as it is stored, escaped. The «UTD Games» text of 1.5.15 (never published) is gone. The game form's type «UTD Game» reads «UTD Games» in Arabic too (a product name is not translated). Tests: GameTypeColumnTest.
- Dead code removed (W-104): `AllGame::TYPE_UTD_GAMES_LEGACY` (no code read it), the catalogue's `type=1` branch (the resource put the half link in `url` when the request said type 1, and its only caller forced type 0 first; the answer is unchanged), and unused imports in six files. Tests: GamesAppApiTest (a catalogue asked with `?type=1` answers the same rows), GameTypeIsLaunchableTest.

## [1.5.15] - 2026-12-01
- The type column of the games catalogue (`admin/all-games`) says «UTD Games» on every row (it showed an empty cell for a game stored with an older type): UTD Games is the only source the catalogue carries. The form is unchanged. Arabic and English text `UTD Games`. Tests: GameTypeColumnTest.

## [1.5.14] - 2026-12-01
- Dead provider leftovers removed (owner 12-01: UTD Games is the only games source). `AllGame::TYPE_WEBVIEW` (type 2) and the catalogue key `webView_config` are gone; the `gameCredentials()` hook and the `credentials` key of `getConfig` are gone, so the answer is `full` only (the app reads `full` only). The panel's JSON import accepts type 3 (UTD Games) only; any other `game_type` is refused with a translated message and nothing is written. Tests: ImportJsonOnlyUtdGamesTest, GamesAppApiTest.

## [1.5.13] - 2026-11-27
- The default picture of the games icon (`games.menu.icon`) is the yellow game-pad of the Naddy Star design, the same in every look; the old 3D picture is gone. The admin still swaps it from the icons page.

## [1.5.12] - 2026-11-24
- Feature call `games.enabled_icons(int $limit = 8)` for another feature's page (the Game welfare hero): the switched-on games with a link and a picture, by catalogue order (id), at most `$limit` (capped at 50), as `[id, name (reader's language), icon (the picture's url as the base serves it, getImagePath), order]`. One read of all_games and one of the names' translations, cached 10 minutes per language and size; saving or deleting a game drops every cached list. Documented in FEATURE.md «للمطورين». Tests: GamesEnabledIconsTest.

## [1.5.11] - 2026-11-23
- Two feature calls for the features that need the coins BET in the games (the Game welfare event): `games.bet_total(int $userId, $from, $to)` (a user's total, `int`) and `games.bettors_over($from, $to, int $min, int $afterUserId, int $limit)` (`userId => total` of the users at `$min` or more, by id, one page). Bets only (`type = 0`, never the wins); `$from` in, `$to` out, any time zone; today's table and the archive read together in one statement (a UTC+3 day spans two UTC days and `coin_game:archive` moves yesterday at 07:00). Time limits 5 s / 60 s. Documented in FEATURE.md «للمطورين». Tests: GamesBetTotalCallsTest.

## [1.5.10] - 2026-11-23
- Arabic texts: coins are «الكوينز» everywhere (`Total Coins` was «مجموع الكوينات»; the coin game reports, deducted/added coins, `Profit Coins` «الأرباح (كوينز)», `coin_games`), the app's games page texts are in standard Arabic («لا توجد ألعاب متاحة»، «حاول مرة أخرى»), and three spelling fixes (`hight`, `hight_image`, `canPlay`). The five texts of the games picker sheet are left as they are (the app's games_picker_test holds them as the owner's). No behaviour change

## [1.5.9] - 2026-11-23
- The catalogue answers `mini_url` for each game: the link the app plays in its mini sheet (mini game mode, owner 2026-11-23: a game opened over another screen plays in a sheet a little over half the screen). It is the link the panel's screen mode picks, Half Screen the half link and HD Half Screen the HD half link, each falling back on the other; empty for Full Screen (the app opens the game on a page, the exception a provider asks for) and when neither link is set. `url` is unchanged (the games page and older apps read it).

## [1.5.8] - 2026-11-21
- Arabic texts of the games picker sheet (the app's `games.picker` place): its own empty and error texts and retry button, five new keys, so the games page keeps its own. No behaviour change on the server

## [1.5.7] - 2026-11-21
- Arabic texts: the general word "معرّف/معرف" is now ID in `ar.json` (custom_id, round_id, Order ID, User UID, receiver_id), by the owner's rule that ID is never translated. No behaviour change

## [1.5.6] - 2026-11-14
- Tests only: the score-history producers test no longer assumes gift id 1 exists; it creates its own normal gift, so a lucky gift cannot take id 1 on a clean database (the old lucky engine is gone). No behaviour change

## [1.5.5] - 2026-11-14
- Removed the `core_wallet` slot registrations (`game_wallet`, `chinese_games`, `games`): the app wallet screen and its tables are gone. Games profit and loss show on the profit page from `coin_game_users` and the ledger. Nothing else changes.

## [1.5.4] - 2026-11-13
- App side of the one games icon: the bottom-bar games tab now draws the icon from `games.menu.icon` too (it no longer reads the panel's positional nav list), and the floating home button keeps a touch target of at least 48 px on small screens. Same key, same default file; nothing changes on the server except the version and the signature (the app kit moved).

## [1.5.3] - 2026-11-13
- One games icon, one key. The 3D icon (green pad in a gold ring) is the default of `games.menu.icon` (`app-icons/games/menu_icon.webp`, 192 px webp) and the key is the only one: the app draws the profile row, the floating home button in the rooms (every home look), the games tab and the loading screen from it. The second key `games.home.button` and its default file are removed (the old purple and the green circles drawn by the home looks are gone). Its label is now "Games icon (shown everywhere in the app)". An upload the admin made under `games.home.button` is no longer read; upload under `games.menu.icon`.

## [1.5.2] - 2026-11-12
- The home games button declares its picture (`games.home.button`, `slots.app_icons`, one colour): the admin can swap it from Settings > App icons, and every home look (classic, bar_games, slim) draws the uploaded picture in its own colour inside its own frame; without an upload each look keeps its bundled picture. The default published is the classic look picture (`app-icons/games/home_button.png`).

## [1.5.1] - 2026-11-12
- The games row of the profile menu declares its icon (`games.menu.icon`, `slots.app_icons`): the admin can swap it from Settings > App icons; the picture bundled in the app stays the default (same file published as `app-icons/games/menu_icon.webp`).

## [1.5.0] - 2026-11-10
- Finish cleanup (11-10). Removed what nothing used: the bare app route `GET api/all-games1` (the app reads `/v2/catalogue` and `update-game`), `GET api/questions` and `POST api/send-mail-to-customer-service` (customer service is its own feature), the questions panel screen with its controller, model, permissions (`*-questions`) and translation keys, the customer-service mail and its config key, and the unused `CoinGameUserAggregated` model. The `questions` table is left in place on purpose (no drop; its migration stays). Panel: settings pages use the kit's save bar and buttons, the games table drops the laravel-admin Box and InfoBox widgets for kit cards, the import modal's Cancel is translated. Declared `pusher` in `requires_services` (the can-play switch broadcasts the user's status). The tests of the removed routes went with them.

## [1.4.14] - 2026-11-10
- Migration hygiene: the fold-the-game-names migration reads the default language the way the Language model does, skipping deleted languages (`deleted_at`). A permanent test keeps the migration as it was before the edit as a fixture and compares every row it writes with the one now (NFC, origin, key status and source, deleted languages, the app-locale fallback). No behaviour change

## [1.4.13] - 2026-11-10
- Migration hygiene (migrations must not depend on application code): the fold-the-game-names migration no longer calls the application (ContentKeys, TranslationText, Language); the same logic is written out inside it. Same rows and values on a fresh database, checked old against new; a database where it already ran is untouched. No behaviour change

## [1.4.12] - 2026-11-10
- Migration hygiene (migrations must not depend on application code): the fold-the-game-names migration writes the translation origin as the plain value 2 (what `TranslationValue::ORIGIN_MANUAL` is) instead of reading the constant of a model. Same rows and values on a fresh database; a database where it already ran is untouched. No behaviour change

## [1.4.11] - 2026-11-10
- Texts only: the keys the base defines in resources/lang and this feature carried again with another text: the base text is the one shown now (cleanup K-1110); this feature drops its copy of User ID, Enabled. The panel and the API read the same texts from the base. No behaviour change

## [1.4.10] - 2026-11-10
- Texts only: the keys the base defines in resources/lang and this feature carried again with the very same text (cleanup J-1110); this feature drops its legacy copies, identical to the base text, of start, Details, Error, Back, Games, User ID, Enabled. The panel and the API read the same texts from the base. No behaviour change

## [1.4.9] - 2026-11-10
- Texts only: the keys that several features carried with the same text (and the same spelling mistakes) are defined once, right, in the base (resources/lang); this feature drops its copy of get_type, lose. The panel and the API read the same texts from the base. No behaviour change

## [1.4.8] - 2026-11-08
- Release housekeeping: the migrations added since the last release are recorded in `Database/migrations.inventory.json` (the migration inventory guard). No behaviour change.

## [1.4.7] - 2026-11-08
- Panel: all the games pages are one section, Games: the pages, Game Visibility Conditions, and Games Settings last. A clean install had planted the settings page alone at the top of the menu, unrecorded; 2026_11_08_100000 puts it in the section and records it.
- Visibility rule (owner 2026-11-08): the games are hidden by default and open for good the first time a user meets any condition (table f_games__unlocks); losing the condition later does not close them; can_play 2 / 3 still wins. The games no longer read another feature's tables: every installed feature registers its condition in the place games.unlock_conditions (Modules/Games/Support/UnlockConditions) and the games loop over them. Until the features register theirs, only can_play opens the games. One-off for the existing users: php artisan games:unlock-backfill (--dry-run first).
- Two pages: Game Visibility Conditions (a switch and a number per registered condition, the rule explained) and Games Settings (the numbers registered in games.settings_field; the games bar's smallest win is registered by games_utd, the stored name game_map_win_coins is kept).
- Tests: GamesUnlockRuleTest replaces GamesVisibilityRuleTest and the recharge-gate regression (their conditions belong to the features that register them); the install trial counts 3 catalogue routes (the 4th went with the rooms in 1.4.0).

## [1.4.6] - 2026-11-07
- App only: on the light look the games page draws its back arrow and the avatar frame in the text ink (they were white on the light page) and the balance pill darker, so the balance reads at 4.5:1 or more.

## [1.4.5] - 2026-11-07
- The games page has a row in the Me menu (app: the games module registers it with profileMenuEntries, titled with the Games text). The feature no longer puts a block in the home Discover tab, and its app texts no longer carry the Discover tab's key.

## [1.4.4] - 2026-11-06
- Tests only: GamesDropOldScreenFlagGuardsTest holds the three guards of the drop migration (a copy that is not equal, a table without screen_mode, the fallback from INSTANT to the plain drop).

## [1.4.3] - 2026-11-06
- The drop migration of the old catalogue column is named all_games_drops_the_old_screen_flag_column (it was not released under the first name; same behaviour).

## [1.4.2] - 2026-11-06
- The old all_games.in_room column is dropped (the code reads screen_mode only since 1.4.0). The migration checks that every value was copied to screen_mode, copies the rows that hold a value to f_games__screen_flag_backup_20261106 and counts them, then drops the column (ALGORITHM=INSTANT, the plain drop when the server cannot). A database without the column is left as it is; a value not copied stops the drop with an error in the log.

## [1.4.1] - 2026-11-06
- feature:upgrade can run the screen_mode migration: the rename of all_games.in_room (refused as destructive) is replaced by an additive one that adds screen_mode when missing and copies the in_room values into it (a database with both columns or with screen_mode only is left as it is). The old in_room column stays for a migration of its own.

## [1.4.0] - 2026-11-06
- The feature names no room (owner decision 2026-11-06): the catalogue route for the games tab is GET /api/all-games1/v2/catalogue (it replaces the out-of-room one) and the panel list of the half-screen games inside a room is gone with its resource and its service method.
- The column all_games.in_room is all_games.screen_mode (a rename migration, same values), in the API answer, the panel form and its texts.
- The rooms' light-games pictures (the images?type=2 answer), the room texts of the app strings and of the lang files, the room words of the docs and the listing are removed; a guard test (GamesKnowNoRoomTest) holds it.

## [1.3.65] - 2026-11-06
- The game form refuses to save only when the name of the default language is empty (DefaultLanguageText::rules for name and name_en); the other language comes from the translation page.

## [1.3.64] - 2026-11-06
- The discover tab's key Discover has its Arabic in the app texts of the feature (it was only in the chat channels' server file), same text as the other features: اكتشف.

## [1.3.63] - 2026-11-06
- Test only: GameCellsTest flushes FeatureSwitch after it writes the profile row of app_features, so it no longer fails when another feature (Vip) has already memoised the switch map.

## [1.3.62] - 2026-11-06
- App only: the web game loading screen paints from the roles of the look (the panel colours) instead of the fixed dark column, in light and dark.

## [1.3.61] - 2026-11-06
- The games tab says a refusal once (with a message of its own, Arabic included) and the light page has no video band; the provider's comment about the rooms' light-game pictures is corrected (they are the rooms', section C of the deferred list).

## [1.3.60] - 2026-11-05
- The Player Reports page no longer answers 500: the user cell takes the real user (GameCells::user(?User)) so the Profile feature's picture is asked of a real model, not of a hand-built object.
- Who sees games no longer asks the payment gateways: the trust mark of a charge agency is a mark only (owner 2026-11-05), so GamesVisibility does not call ChargeAgencyGrants; a member of a type 2 agency stays a charge-agency host.
- The tab's quick-game pill (my room / a popular room / create a room) is the rooms' part and is drawn only when the room feature answers room.enter (app); games open from the catalogue with no rooms.
- A game round is a daily-task activity: the kind games.match_played ("Play a game round") is declared here and raised by the provider's bet call (GamesUtd), once per order.
- Six panel texts of the player reports have their Arabic; Request::$type is no longer a dynamic property (AllGameService); the useless user_rooms cache forget of the settle calls is gone.

## [1.3.59] - 2026-11-05
- API inventory (API-INVENTORY.md) and one real-request test per app route (GamesAppApiTest).

## [1.3.58] - 2026-11-05
- The app text "Games" (the tab label) has its Arabic.

## [1.3.57] - 2026-11-05
- The Game board of the ranking prizes is registered by this feature (RewardBoards::register('game', ...), the coins each player won in the period the payout asks, best first); ranking_rewards is an optional dependency.
- The company wallets game_wallet, games and chinese_games are registered with the core_wallet slot.
- The report screens draw with the panel kit (badge, avatar, user cell, alert): no style attribute, no colour in the code; UserGamePresenter is gone (its only used method is the kit's user cell).
- Four log lines wrote the exception message; they write the class and the code (FailureForLog).
- The tab icon is the 3D games image. The Game Conditions page is the last leaf of the Games menu.

## [1.3.56] - 2026-11-03
- Code only: the optional dependency charge_agency is now payment_gateways, and the charge agency class it names moved to Modules\PaymentGateways (renamed, same behaviour)

## [1.3.55] - 2026-11-01
- Requires profile@^2: the profile 2.0.0 holds the personal data, the follow graph and the UID.

## [1.3.54] - 2026-10-31
- Four test files saved with LF line endings, so the signed hash is the same in a clean clone.

## [1.3.53] - 2026-10-31
- The install trial builds its empty server without the games' `questions` table and `users.game_id`, and runs on the status file of the run.

## [1.3.52] - 2026-10-31
- Optional features declared (wallet, ranking, charge_agency); tests of other features' data skip without them (RequiresFeatures); the stale room-game port test and the stand-alone test follow the declared links; the detail page shows the picture with its address.

## [1.3.51] - 2026-10-31
- New feature call `games.top_gamers` (the home top-avatars block asks it by name; same rows as the GameTopGamers port).
- Feature name and description have en/ar text (`games::feature.*`); glossary wording (ID, ميزة) in the lang files.
- The player reports and the dashboard game tab run on plain JavaScript (no Admin::script, no jQuery) and carry no hard-coded text; dead creates of dropped tables declared.
- App texts have Arabic (`Resources/i18n/app/ar.json`).

## [1.3.50] - 2026-10-30
- Panel preview removed: tests follow it (no is_preview fixtures, no preview-surface tests)

## [1.3.49] - 2026-10-30
- Panel accounts have no username: the tests sign in and post an e-mail

## [1.3.48] - 2026-10-30
- The customer-service address is the module's own config (games.customer_service_address); no behaviour change.

## [1.3.47] - 2026-10-29
- Language keys usd/withdrawal owned by the module; neutral comments and wording; no behaviour change.

## [1.3.46] - 2026-10-29
- Base clean-up round 7: wording, helpers and wire keys the base owned, moved into the features

## [1.3.45] - 2026-10-28
- The profiles table belongs to this feature (created here, skipped where a server already has it); the features that read or alter it require profile; Chat reads the picture through the base avatar slot

## [1.3.44] - 2026-10-28
- Base-clean: feature texts moved out of the base language files, small provider registrations

## [1.3.43] - 2026-10-27
- Base-clean round 5: schema baseline, replays, converge migrations, install fixes

## [1.3.42] - 2026-10-27
- Base-clean round 3: lang, scheduled commands, supervisor files, test names and base-only wording follow the features

## [1.3.41] - 2026-10-27
- Base-clean final pass: feature code and words that lived in the base moved to the features; lang, docs and fixtures follow

## [1.3.40] - 2026-10-27
- Base-clean integration: lang groups, users columns, portal vocabulary and config seams moved into the features

## [1.3.39] - 2026-10-27
- Base clean final: public files, lang keys and helpers of the feature moved here from the base (no behaviour change).

## [1.3.38] - 2026-10-27
- Base clean final: views, scripts and comments swept of names that are not this feature's (no behaviour change).

## [1.3.37] - 2026-10-27
- Base clean final: test and baseline files moved next to their feature (no behaviour change).

## [1.3.36] - 2026-10-27
- Base clean final merge: the feature calls, slots and moved classes of the base clean-up waves (no behaviour change).

## [1.3.35] - 2026-10-27
- Asks agency.live_type and agency.owns_charge_agency with their defaults; agencies is an optional feature.
- Base clean-up (group B): the ports, events and resources of this feature that sat in the base now live here, and the features that read them take their inert stand-ins from this feature's Ports::fallbacks(); no behaviour change.
- User hub cleanup 10-27: macros, statistics, rooms tab and list slots moved to their features; call sites and tests follow
- Setting the user's game no longer goes through the base user repository.
- Base clean wave A: ports, helpers and exceptions that only this feature used moved here from the base (namespaces and references updated).

## [1.3.29] - 2026-10-27
- The empty-http_path guard test for this module's bare admin routes now lives in its own Tests folder (moved from the base tests).

## [1.3.28] - 2026-10-27
- The Hindi, Indonesian, Turkish and Urdu language files and texts were removed; the base ships Arabic and English only.

## [1.3.27] - 2026-10-27
- Its users columns now live in its own Database/users-columns.json. Its dashboard card URLs are registered here.

## [1.3.26] - 2026-10-27
- Users balances renamed with no alias: users.di is users.coin_balance, users.coins is users.diamond_balance.

## [1.3.25] - 2026-10-27
- Its words (lang keys) moved here from the base language files.

## [1.3.24] - 2026-10-27
- Reads the wallet's classes from their new home (Wallet module) and keeps its tests in its own Tests folder: same code, new namespaces.

## [1.3.23] - 2026-10-26
- The feature's tests moved from tests/ into Modules/Games/Tests (file names and test names identical; only the namespace and paths changed).

## [1.3.22] - 2026-10-26
- The feature's tests moved from tests/ into Modules/Games/Tests (file names and test names identical; only the namespace and paths changed).

## [1.3.21] - 2026-10-26
- The API replies carry uid and id only (public_id / base_id are gone); the draw of the UID belongs to the UID add-on.

## [1.3.20] - 2026-10-27
- Merge of parallel releases of this feature; the notes below are kept as written.

## [1.3.19] - 2026-10-27
- (merged)

## [1.3.18] - 2026-10-27
- The admin screens, registrations and commands of this feature follow the panel kit and the nav_tab / observer / command moves (re-signed after the uid rename).
- Re-signed after merging the uid codemod with the panel-on-the-kit views of this release (the views of this feature that moved onto the kit keep the uid wording); no behaviour change of its own.

## [1.3.17] - 2026-10-27
- The public number of a user is uid (users.uuid renamed by the rollout migration 2026_10_28_000000); names, keys and texts that said uuid follow; no other change.

## [1.3.16] - 2026-10-26
- Its own texts (Arabic and English) now live in this feature's lang files instead of the base's.

## [1.3.15] - 2026-10-27
- Merge of two parallel releases (the move of base files into this feature and a second change); the notes below are kept as written.

## [1.3.14] - 2026-10-26
- More readers of the user's picture (nullsafe chains) ask the avatar place (App\Support\Avatar::of).

## [1.3.13] - 2026-10-25
- Reads the coin-log, exchange-log and coin-report classes from the wallet (moved in from the base, same code).
- The picture of a user is asked of the avatar place (App\Support\Avatar::of) instead of reading the profile row; same picture when the profile feature is installed.

## [1.3.12] - 2026-10-25
- The base no longer asks the games through the GamesAccess and UserGameStats contracts: the games add game_available / can_play (UserPayload), the can-play switch of the user forms (users.form_field) and their numbers on the user statistics (user.statistic.row / card) themselves; the contracts, their Null and the UserHandling methods left the base.

## [1.3.11] - 2026-10-26
- The texts only this feature uses live in its own language files (moved from the base language files, wording unchanged).

## [1.3.10] - 2026-10-25
- Its tests moved into the module (Modules/Games/Tests) from the base's tests/ folder; same tests, no code change.

## [1.3.9] - 2026-10-26
- Re-signed after the base batches were merged together (the moved views, tests and places of this release); no behaviour change of its own.

## [1.3.8] - 2026-10-26
- game_available (the me answer) and can_play (a user card) are added here through UserPayload (screens my_data and show_user) instead of the base's resources asking the games rule; the keys are not in those answers without this feature.

## [1.3.7] - 2026-10-25
- The app-check flag of the games switch (is_games_active) is its own VersionPayload part instead of the base naming the switch.

## [1.3.6] - 2026-10-24
- Translation keys only this feature uses moved here from the base's resources/lang/<code>.json; same texts.

## [1.3.5] - 2026-10-24
- The users' and hosts' "can play" row action is this feature's: `CanPlaySwitchAction` moved here from the base (`Modules\Games\Admin\Actions`; the old class name stays an alias), registered as UserRowActions 'can-play-switch' (users, hosts; `can-Play-switch-<screen>`) and in HandleActionRegistry. A base without games draws no such button (owner 10-24 item 16). Its confirm is the panel kit's. Behaviour is unchanged.

## [1.3.4] - 2026-10-23
- Its replay wrappers load the replay helper from database/migrations/support/ by path (it ships with the migrations; a migration names no app code).

## [1.3.3] - 2026-10-23
- The translation keys only this feature's code uses moved from the base's resources/lang/<code>.json into this module's Resources/lang/<code>.json (same texts, every language): the translator reads them while the feature is enabled, and a base installed alone carries none of them.

## [1.3.2] - 2026-10-23
- Drops the replay of the base's `add_app_profit_coins_to_multiple_tables` added in the previous version: this feature's own `2025_06_30_105806_add_app_profit_coins_to_coin_game_users_for_install` already does it (the replay failed on the duplicate column).

## [1.3.1] - 2026-10-23
- Replays, on this feature's tables only, the base migrations of after its first create that touched those tables on a build with every module on (index fixes, user id widenings, double-to-decimal/bigint conversions, dead schema drops): a feature installed later on a base installed alone gets the same schema. A no-op on every server that already had the feature and on a build with every module on.

## [1.3.0] - 2026-10-23
- The questions screen (`questions`, `QuestionController`, model `Question`, table `questions`, permissions `*-questions`) and the app endpoints `GET api/questions` and `POST api/send-mail-to-customer-service` (with the `SendCustomerService` mail) moved in from the base: same uris, names, verbs, middleware and gates. The table migration `2024_09_01_064539_create_questions_table` moved with the same name and bytes (`legacy_migrations`): a server that ran it does not run it again; a fresh install creates the table when the feature is installed.
- The user profile's can-play switch (`users/{id}/toggle-can-play`, gate `can-Play-switch-users`) is this feature's own controller (`CanPlaySwitchController`, `Routes/admin.php`) instead of a method of the base users screen; same uri, name, gate, broadcast and answer. Its permission `can-Play-switch-users` is declared by this feature (`panel_permissions`) instead of being seeded by the base.
- Two base migrations that also touch the games' tables (the index fixes, the duplicate index drop) are replayed on a base installed alone right after the games' creates (`BaseMigrationReplay`, a no-op everywhere else): a games installed later on such a base gets the same schema as a build with every module on.
- New migration `2026_10_23_100000` rewrites the sixth reporting view, `coin_game_users_merged`, with SQL SECURITY INVOKER, which `2026_10_22_100100` left out (on a build with every module on the base's sweep did it; a games installed later on a base installed alone kept it DEFINER). Left alone where it is already INVOKER or missing.

## [1.2.4] - 2026-10-22
- The Game tab defines `window.dashboardTabInit.game` (what the base's generic tab switcher calls when the tab is shown); it runs the same `updateGameStats`.

## [1.2.3] - 2026-10-22
- The dashboard's Game tab body moved from the base (`admin.dashboard.widgets.game_tab`) to `games::dashboard.game_tab` (the `dashboard.tab` slot names it). Same markup and script.

## [1.2.2] - 2026-10-22
Files of this feature that lived in the base now live here (the base serves only itself).
- Moved from the base: the Player Reports totals strip (`admin/info_boxes` is now `games::admin.info_boxes`) and its box widget (`App\Admin\Widgets\CustomInfoBox` is now `Modules\Games\Support\CustomInfoBox`, view `games::admin.widgets.custom-info-box`). Same markup, same answers.
- The five reporting views (`coin_game_users_aggregated_current`, `_aggregated_archive`, `_aggregated`, `_all`, `_merged_monthly`) are rewritten with SQL SECURITY INVOKER by a migration of this feature (new `2026_10_22_100100`), which the base's schema-wide sweep used to do. A view that is missing, already INVOKER or reads a table the server does not have is left alone.
- Removed the dead `pay-switch-dashboard` permission ("charge games" under Dashboard): nothing checked it. The base seeder no longer plants it; migration `2026_10_22_100000` deletes the row (and its type rows and role grants) on a server that has it.

## [1.2.1] - 2026-10-21
- The dashboard's "Game" tab numbers (`statistics/game-summary`, `game-top-games`, `game-top-users`) are now registered by this feature's provider as `dashboard.card` slots and answered by `Services/GamesDashboardCards` (moved as they were: same scope, cache and answers). A server without the feature has neither the endpoints nor a query on a games table.

## [1.2.0] - 2026-10-21
Clean separation (owner, 2026-10-21): the feature names no other feature and carries nothing dead.
- No other feature's class is used any more: `GamesVisibility` asks the `AgencyDirectory` port (new `liveType()` and `ownsChargeAgency()`) and the `ChargeAgencyGrants` port (it named the agencies feature's `ChargeAgents` class and read the `agencies` table); the top-gamers block builds its rows itself (it used the ranking feature's resource); the ranking rebuild is asked of the ranking feature's own service (the `GameRankingBackfill` port and its adapter are gone); the presenter no longer imports the levels feature.
- Removed, because nothing calls it: `GET rooms/game-rooms` (a game room, mode 4, was never built; the app has no caller), the `game` relation on a room and the `RoomGame` binding (the room payload keeps the Null answer, `{}`), the `AllGameController` panel-API methods without a route (`utdGame*`, `showGame`) with their service and repository methods, the `hight` / `hight_image` aliases of `AllGame`, `AllGame::coinGameUser`, the `AllGameObserver` (it only cleared a cache the removed webhook launch read), the `game:user-calc` and `game:user-calc-weekly` commands with their two stored-procedure files, the seeder `FillNullGameIdSeeder`, the archive-era `*0` methods of `CoinGameUserService`, and the unused imports.
- Dropped tables (nothing reads or writes them; a table with rows is copied to `<table>_backup_20261021` first): `record_room_game_answer_rounds`, `record_room_game_rounds`, `record_room_game_users`, `record_room_games`, `room_games`, `user_game_challanges`, `game_wallets`, `game_charge_histories`, `games`. `down()` replays the old migrations and puts the backed-up rows back.
- No change to the app's answers: `all-games1/*`, `users/play`, `users/stop-play` are as they were.
- Reports the coins won per user to the ranking through its history port, replacing the old rebuild contract; owns the top-gamers response resource; the cache-clearing observer for ranking snapshots nothing wrote is gone. Behaviour is unchanged.

## [1.1.4] - 2026-10-21
- Round 2 gate: the changelog listed a 1.0.0 that was never signed or released (the first release is 1.1.0); its notes are kept below and the entry is gone. Behaviour is unchanged.
- First release as a module of its own: the provider, the route files and the manifest (G1).

## [1.1.3] - 2026-10-21
- Round 2 gate: stale class names fixed.
- Names the classes it uses by their new place (the agencies, inventory and rooms classes moved out of `app/`; the old names still resolve through an alias, but a type-hint, a `use` or a `::class` is read as written). Behaviour is unchanged.
- Migrations that altered this module's tables moved in from the base (same names, same bytes, listed in `legacy_migrations`): a base-only migrate stopped on them. The base columns they also added are back in the base as one guarded migration. Behaviour is unchanged.

## [1.1.1] - 2026-10-20
- Names the rooms' classes by their new place (the rooms feature moved them from `app/` into its modules; the old names still resolve, but a type-hint or a container key is read as written).
- Behaviour is unchanged.

## [1.1.0] - 2026-10-20
The server side is closed as a module; the provider side is the new add-on `games_utd`.
- Moved into `Modules/Games`: the catalogue and play-log entities, the app and panel controllers, the resources, the services (`GamesVisibility`, `AllGameService`, `CoinGameUserService`), the repositories, the observers, the console commands, the panel views (`games::`) and 51 migrations (same names, same bytes, so every database keeps them as Ran).
- The base no longer names the games: two new ports, `RoomGame` (the room payload's `game` key and the relation the room queries load) and `UserGameStats` (a user's coin-game numbers in the panel statistics), with Null defaults (`{}` / zeros). `Room::game`, `User::nowGame` and `User::coinGameUser` are registered by the provider.
- The three small app routes that lived in the room and user controllers (`rooms/game-rooms`, `users/play`, `users/stop-play`) and the catalogue routes moved to `Routes/api.php`; same uris, same middleware, same answers. `/coin-game-archive-report` moved to `Routes/web.php`.
- Panel: screens, menu (section Games after Families) and the 14 permissions are declared in `feature.json`; one migration records the rows an older server already has, one settles the `games` switch row (closed on a fresh install, open where games were live).
- Removed: `InteractiveGameController` and `interactive-game/*` (the app never called them), the unused `Game` model, and the «تعارف» screen's server calls from the app.
- `coin_game:archive` and `coin-game:aggregate` are scheduled by the provider (same 07:00 slots).
