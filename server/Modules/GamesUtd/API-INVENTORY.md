# games_utd: API inventory

The provider (UTD Games) calls the server; the app does not call these routes. They are declared once in `Routes/leader-cc-game.php` and mounted twice, under `/api` and on the bare path. No rate limit (owner decision 11-01). The gate is `verify.game.signature`: the provider key over the request fields, and for `get-user-info` / `change-balance` the player token must belong to `uid` (else 10003).

| Method and path (both mounts) | Fields (signed in this order, then the app key) | Answer | Test |
|---|---|---|---|
| POST `leader-cc-game/get-user-info` | gameId, uid, token, session reference (the provider's name is in Support/ProviderFields), sign | `errorCode` 0 and `data` (uid, nickname, avatar, coin, vipLevel, water); 4005 missing parameter or provider not active; 10003 token and uid differ or unknown user | `LeaderCcProviderApiTest` |
| POST `leader-cc-game/change-balance` | orderId, gameId, roundId, uid, coin, type (1 bet, 2 win), rewardType, token, winId, session reference (the provider's name is in Support/ProviderFields), sign | 0 with `data.coins`; a replay of a processed order answers 0 with the current balance; 4005 for a bad type or missing field | `LeaderCcOrderIdempotencyTest`, `LeaderCcCallbackThrottleTest` |
| POST `leader-cc-game/make-up-orders` | orderId, gameId, roundId, uid, coin, rewardType, winId, session reference (the provider's name is in Support/ProviderFields), sign | same as above, once per order | `LeaderCcOrderIdempotencyTest` |
| ANY `leader-cc-game/{any}` (bare mount only) | none | 4005 `unknown path`, never a success | `LeaderCcProviderApiTest::test_an_unknown_path...` |

A callback that throws answers `500` with the text `Server error` and logs only the class and the code (`LeaderCcFailureAnswerTest`). Route list and middleware are pinned by `LeaderCcGameRouteContractTest`.

Panel: POST `admin/game-provider-setting` (the provider settings form, `EngineSecretsHiddenTest`).
