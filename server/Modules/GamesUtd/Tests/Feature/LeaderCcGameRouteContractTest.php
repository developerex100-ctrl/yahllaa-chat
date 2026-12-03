<?php

namespace Modules\GamesUtd\Tests\Feature;

use Modules\GamesUtd\Support\ProviderFields;
use Modules\GamesUtd\Http\Middleware\VerifyLeaderCCMiddleWare;
use Modules\GamesUtd\Entities\GameProviderSetting;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

/**
 * Feature test: the individual-game (LeaderCC / UTD Games) wallet callbacks.
 *
 * These three endpoints move real coins for real players on a live client, and
 * they are reachable on TWO paths - /api/leader-cc-game/* and the bare
 * /leader-cc-game/* - because the provider's servers have been seen using both.
 * The declaration was duplicated (routes/game.php + an inline copy in
 * RouteServiceProvider) and has now been collapsed into routes/leader-cc-game.php
 * mounted twice. This test exists to prove that collapse changed nothing: same
 * actions, same middleware, same wire contract on both mounts.
 *
 * The contract is NOT Common::apiResponse. It is the provider's envelope:
 *   {"errorCode":0,"errorMsg":"success","data":{...}}
 * A response carrying code/status/msg instead would be a silent protocol break -
 * the provider reads errorCode and nothing else, so a shape change reads as
 * success and the two ledgers diverge.
 *
 * Everything here stops inside VerifyLeaderCCMiddleWare, before the controller
 * touches a wallet, so no test writes a balance. Provider config and token
 * resolution are primed into the cache (both are cache-first in production:
 * Common::getByCode uses rememberForever, findUserByToken a 60s remember).
 */
class LeaderCcGameRouteContractTest extends TestCase
{
    private const APP_KEY = 'qa-provider-key';

    /** Both paths the provider is known to call. */
    private const MOUNTS = ['api/leader-cc-game', 'leader-cc-game'];

    protected function setUp(): void
    {
        parent::setUp();

        Cache::flush();
    }

    /** Provider row as the middleware reads it, without touching the database. */
    private function primeProvider(bool $active = true, ?string $key = self::APP_KEY): void
    {
        $provider = new GameProviderSetting([
            'provider_code' => 'utd',
            'provider_name' => 'UTD Game',
            'app_key'       => $key,
            'is_active'     => $active,
        ]);

        Cache::forever('game_provider_utd', $provider);
    }

    /** Make $token resolve to $uid the way a live Sanctum lookup would. */
    private function primeToken(string $token, int $uid): void
    {
        Cache::forever(VerifyLeaderCCMiddleWare::tokenCacheKey($token), $uid);
    }

    private function sign(string $rawBase, string $key = self::APP_KEY): string
    {
        return md5($rawBase . $key);
    }

    /**
     * A change-balance payload that is valid in every respect except whatever
     * the individual test decides to break.
     */
    private function changeBalancePayload(array $override = []): array
    {
        $payload = array_merge([
            'orderId'    => 'qa-order-1',
            'gameId'     => '101',
            'roundId'    => 'qa-round-1',
            'uid'        => 77,
            'coin'       => 50,
            'type'       => 1,
            'rewardType' => 1,
            'token'      => 'qa-plain-token',
            'winId'      => '',
            ProviderFields::SESSION_REF => '9',
        ], $override);

        $payload['sign'] = $this->sign(
            $payload['orderId']
            . $payload['gameId']
            . $payload['roundId']
            . $payload['uid']
            . $payload['coin']
            . $payload['type']
            . $payload['rewardType']
            . $payload['token']
            . $payload['winId']
            . $payload[ProviderFields::SESSION_REF]
        );

        return $payload;
    }

    private function routeFor(string $uri): \Illuminate\Routing\Route
    {
        foreach (Route::getRoutes()->getRoutes() as $route) {
            if ($route->uri() === $uri && in_array('POST', $route->methods(), true)) {
                return $route;
            }
        }

        $this->fail("No POST route registered for [{$uri}] - a money callback lost its mount.");
    }

    public function test_both_mounts_exist_and_point_at_the_same_controller_actions(): void
    {
        $endpoints = [
            'get-user-info'  => 'userInformation',
            'change-balance' => 'updateGameCoin',
            'make-up-orders' => 'makeUpOrders',
        ];

        foreach ($endpoints as $endpoint => $method) {
            $expected = \Modules\GamesUtd\Http\Controllers\LeaderCCgameController::class . '@' . $method;

            foreach (self::MOUNTS as $mount) {
                $this->assertSame(
                    $expected,
                    $this->routeFor("{$mount}/{$endpoint}")->getActionName(),
                    "{$mount}/{$endpoint} no longer resolves to {$expected}"
                );
            }
        }
    }

    public function test_both_mounts_run_an_identical_middleware_stack(): void
    {
        foreach (['get-user-info', 'change-balance', 'make-up-orders'] as $endpoint) {
            $prefixed = $this->routeFor("api/leader-cc-game/{$endpoint}");
            $bare     = $this->routeFor("leader-cc-game/{$endpoint}");

            $this->assertSame(
                $prefixed->gatherMiddleware(),
                $bare->gatherMiddleware(),
                "The two mounts of {$endpoint} disagree on middleware - one of them is unguarded."
            );

            $this->assertSame(
                $prefixed->excludedMiddleware(),
                $bare->excludedMiddleware(),
                "The two mounts of {$endpoint} disagree on excluded middleware."
            );

            $this->assertContains(
                'verify.game.signature',
                $prefixed->gatherMiddleware(),
                "{$endpoint} is not behind the signature check."
            );
        }
    }

    /**
     * The general guard (Youssef, W-104 P3-2): not the six known paths but EVERY route whose action is the wallet controller, so a
     * route added anywhere later that reaches it with no signature check fails here, naming the route, before any count does.
     */
    public function test_no_route_of_the_wallet_controller_is_left_without_the_signature_check(): void
    {
        $seen = 0;
        foreach (Route::getRoutes()->getRoutes() as $route) {
            if (! str_starts_with($route->getActionName(), \Modules\GamesUtd\Http\Controllers\LeaderCCgameController::class . '@')) {
                continue;
            }
            $seen++;
            $this->assertContains('verify.game.signature', $route->gatherMiddleware(), $route->uri() . ' reaches the wallet controller with no signature check');
            $this->assertNotContains('verify.game.signature', $route->excludedMiddleware(), $route->uri() . ' excludes the signature check');
        }
        $this->assertGreaterThanOrEqual(6, $seen, 'the loop found the wallet routes (two mounts of three callbacks)');
    }

    public function test_no_active_provider_answers_4005_on_both_mounts(): void
    {
        $this->primeProvider(active: false);

        foreach (self::MOUNTS as $mount) {
            $response = $this->postJson("/{$mount}/change-balance", $this->changeBalancePayload());

            $response->assertOk();
            $this->assertSame(4005, $response->json('errorCode'), "{$mount} should refuse when no provider is active");
        }
    }

    public function test_provider_with_an_empty_key_counts_as_inactive(): void
    {
        // A key-less row is how two clients are configured today. It must not
        // be treated as usable: md5($base . '') is forgeable by anyone.
        $this->primeProvider(active: true, key: null);

        $response = $this->postJson('/api/leader-cc-game/change-balance', $this->changeBalancePayload());

        $response->assertOk();
        $this->assertSame(4005, $response->json('errorCode'));
    }

    public function test_forged_signature_is_rejected_with_10004_on_both_mounts(): void
    {
        $this->primeProvider();
        $this->primeToken('qa-plain-token', 77);

        foreach (self::MOUNTS as $mount) {
            $payload = $this->changeBalancePayload();
            $payload['sign'] = str_repeat('a', 32);

            $response = $this->postJson("/{$mount}/change-balance", $payload);

            $response->assertOk();
            $this->assertSame(10004, $response->json('errorCode'), "{$mount} accepted a forged signature");
        }
    }

    public function test_a_signature_over_different_values_than_it_claims_is_rejected(): void
    {
        // Replaying a signature from a 50-coin order onto a 5000-coin order is
        // the attack the signature base exists to stop.
        $this->primeProvider();
        $this->primeToken('qa-plain-token', 77);

        $payload = $this->changeBalancePayload(['coin' => 50]);
        $payload['coin'] = 5000;

        $response = $this->postJson('/api/leader-cc-game/change-balance', $payload);

        $response->assertOk();
        $this->assertSame(10004, $response->json('errorCode'));
    }

    public function test_token_belonging_to_another_uid_is_rejected_with_10003_on_both_mounts(): void
    {
        $this->primeProvider();
        // The token is valid, but it is player 999's - not the uid being charged.
        $this->primeToken('qa-plain-token', 999);

        foreach (self::MOUNTS as $mount) {
            $response = $this->postJson("/{$mount}/change-balance", $this->changeBalancePayload(['uid' => 77]));

            $response->assertOk();
            $this->assertSame(10003, $response->json('errorCode'), "{$mount} charged a uid its token does not own");
        }
    }

    public function test_an_unresolvable_token_is_rejected_with_10003(): void
    {
        $this->primeProvider();
        // Sentinel 0 is how findUserByToken caches "no such token".
        Cache::forever(VerifyLeaderCCMiddleWare::tokenCacheKey('qa-plain-token'), 0);

        $response = $this->postJson('/api/leader-cc-game/change-balance', $this->changeBalancePayload());

        $response->assertOk();
        $this->assertSame(10003, $response->json('errorCode'));
    }

    public function test_a_missing_signature_parameter_answers_4005_not_a_500(): void
    {
        $this->primeProvider();
        $this->primeToken('qa-plain-token', 77);

        $payload = $this->changeBalancePayload();
        unset($payload['roundId']);

        $response = $this->postJson('/api/leader-cc-game/change-balance', $payload);

        $response->assertOk();
        $this->assertSame(4005, $response->json('errorCode'));
    }

    public function test_responses_use_the_provider_envelope_and_not_the_app_one(): void
    {
        $this->primeProvider();
        $this->primeToken('qa-plain-token', 999);

        $body = $this->postJson('/api/leader-cc-game/change-balance', $this->changeBalancePayload(['uid' => 77]))
            ->json();

        $this->assertArrayHasKey('errorCode', $body);
        $this->assertArrayHasKey('errorMsg', $body);

        foreach (['code', 'status', 'msg', 'success', 'message'] as $foreignKey) {
            $this->assertArrayNotHasKey(
                $foreignKey,
                $body,
                "The provider envelope leaked an app-shaped key [{$foreignKey}] - the provider only reads errorCode."
            );
        }
    }

    public function test_an_unknown_bare_path_answers_4005_and_never_fakes_success(): void
    {
        // routes/web.php answers HTTP 200 on the bare prefix to stop the
        // provider's retry storm. The status is the concession; the body must
        // still be an error, or a mistyped wallet path reads as money moved.
        $response = $this->post('/leader-cc-game/no-such-endpoint', ['anything' => 1]);

        $response->assertOk();
        $this->assertSame(4005, $response->json('errorCode'));
    }

    /**
     * voice-room/meow-live-backend#4: get-user-info reads
     * $user->gamePercentage->percentageGame->percentage_game
     * (LeaderCCgameController::userInformation()), which needs the
     * `percentage_games` table to exist even for a user with no row in it.
     * Before 2026_09_30_100000_restore_percentage_games_table, a database
     * missing that table (the demo, per #4's schema diff) made this query
     * throw and the endpoint answer a bare errorCode 500 for every call.
     */
    public function test_get_user_info_answers_the_provider_envelope_not_a_500_with_an_empty_percentage_games_table(): void
    {
        $this->assertTrue(
            \Illuminate\Support\Facades\Schema::hasTable('percentage_games'),
            'the migration this test guards did not create the table'
        );
        $this->assertSame(
            0,
            \Illuminate\Support\Facades\DB::table('percentage_games')->count(),
            'this test only proves the empty-table path; seed nothing here'
        );

        $this->primeProvider();

        $user = \App\Models\User::factory()->create();
        $this->primeToken('qa-plain-token', $user->id);
        \Illuminate\Support\Facades\DB::table('profiles')->insert([
            'user_id' => $user->id,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $payload = [
            'gameId' => '101',
            'uid'    => $user->id,
            'token'  => 'qa-plain-token',
            ProviderFields::SESSION_REF => '9',
        ];
        $payload['sign'] = $this->sign($payload['gameId'] . $payload['uid'] . $payload['token'] . $payload[ProviderFields::SESSION_REF]);

        $response = $this->postJson('/api/leader-cc-game/get-user-info', $payload);

        $response->assertOk();
        $this->assertSame(0, $response->json('errorCode'),
            'expected the success envelope, got: ' . json_encode($response->json()));
        $this->assertEquals(2.00, $response->json('data.water'),
            'a user with no percentage_game_users row must fall back to the 2.00 default, not 500');
    }
}
