<?php

namespace Modules\Games\Tests\Feature;

use Modules\Games\Http\Controllers\AllGameController as ApiAllGameController;
use App\Http\Controllers\Api\V1\HomeController;
use Modules\Games\Http\Controllers\Web\AllGameController as AdminAllGameController;
use Modules\Games\Http\Controllers\Web\GamesAccessSettingsController;
use App\Http\Middleware\AppFeatureEnable;
use App\Models\AppFeature;
use App\Models\User;
use App\Services\AppFeatureService;
use Database\Seeders\AppFeatureSeeder;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Route;
use Laravel\Sanctum\Sanctum;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Tests\TestCase;

/**
 * #434 (owner decision 2026-10-02): UTD Games is a feature with an
 * open/close switch (app_features.games), like mall and vips.
 *
 * Scope the owner fixed: the switch closes UTD Games only (coin games in the
 * app, their admin screens). The light in-chat games (dice, rock-paper-scissors,
 * lucky number) have no server route at all and must keep working while games is closed.
 *
 * Closing stops NEW starts. No provider callback carries a route gate (they
 * serve games already running). Settlement callbacks always complete, so a
 * closed switch never strands coins.
 */
class GamesFeatureSwitchTest extends TestCase
{
    use DatabaseTransactions;

    private const GAMES_CONTROLLERS = [
        ApiAllGameController::class,
        AdminAllGameController::class,
        GamesAccessSettingsController::class,
    ];

    private function setGames(bool $open): void
    {
        AppFeature::query()->updateOrCreate(['slug' => 'games'], ['status' => $open ? 1 : 0, 'name' => 'games']);
        Cache::forget('app_feature_status_games');
    }

    private function isGated($route): bool
    {
        foreach ($route->gatherMiddleware() as $middleware) {
            if (is_string($middleware)
                && preg_match('/^(?:' . preg_quote(AppFeatureEnable::class, '/') . '|appFeatureEnable):(.+)$/', $middleware, $m)
                && in_array('games', explode(',', $m[1]), true)) {
                return true;
            }
        }

        return false;
    }

    /** @return array<string, \Illuminate\Routing\Route> */
    private function routesOf(array $controllers): array
    {
        $found = [];
        foreach (Route::getRoutes() as $route) {
            // a route a feature registers through its panel manifest carries the class with a leading backslash
            $class = ltrim((string) $route->getControllerClass(), '\\');
            if ($class !== '' && in_array($class, $controllers, true)) {
                $found[implode('|', $route->methods()) . ' ' . $route->uri()] = $route;
            }
        }

        return $found;
    }

    /** The routes that must be closed when games is closed (API side, callable by a player). */
    private function apiGatedRoutes(): array
    {
        $routes = $this->routesOf([ApiAllGameController::class]);

        foreach (Route::getRoutes() as $route) {
            $action = $route->getActionName();
            // The player-facing list of who is playing.
            if ($action === \Modules\Games\Http\Controllers\PlayController::class . '@players') {
                $routes[implode('|', $route->methods()) . ' ' . $route->uri()] = $route;
            }
        }

        return $routes;
    }

    // ---- 1. every games route carries the gate (read off the loaded routes) ----

    public function test_every_utd_games_route_is_gated_by_games(): void
    {
        $api = $this->apiGatedRoutes();

        // Fails loudly if route discovery itself breaks, so the loop below can't pass on nothing.
        $this->assertGreaterThanOrEqual(3, count($api), 'API games routes not discovered: ' . implode(', ', array_keys($api)));

        $admin = $this->routesOf([AdminAllGameController::class, GamesAccessSettingsController::class]);
        $this->assertGreaterThanOrEqual(8, count($admin), 'admin games routes not discovered');

        $ungated = [];
        foreach ($api + $admin as $key => $route) {
            if (!$this->isGated($route)) {
                $ungated[] = $key;
            }
        }

        $this->assertSame([], $ungated, 'games routes without appFeatureEnable:games: ' . implode(', ', $ungated));
    }

    public function test_every_route_of_the_games_controllers_is_gated_or_deliberately_open(): void
    {
        // Completeness: a new route added to a games controller must be gated
        // (this fails until it is) — there is no allow-list for these classes.
        foreach ($this->routesOf(self::GAMES_CONTROLLERS) as $key => $route) {
            $this->assertTrue($this->isGated($route), "{$key} is a games route and is not behind games.");
        }
    }

    // ---- 2. closed refuses every player-facing API route, open restores it ----

    private function actAsPlayer(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $this->withoutMiddleware([
            \App\Http\Middleware\CheckLatestToken::class,
            \App\Http\Middleware\GeneralBanMiddleware::class,
            \App\Http\Middleware\UpdateLastSeen::class,
        ]);
    }

    private function hit($route): \Illuminate\Testing\TestResponse
    {
        $uri = '/' . ltrim(preg_replace('/\{[^}]+\??\}/', '1', $route->uri()), '/');
        $method = in_array('GET', $route->methods(), true) ? 'GET' : 'POST';

        return $this->json($method, $uri, []);
    }

    /** a switched-off feature is as if its code were not there (FeatureSwitch): its routes answer 404, not the 403 of the old per-route gate */
    public function test_closing_games_refuses_every_api_games_route(): void
    {
        $this->setGames(false);
        $this->actAsPlayer();
        Http::fake();

        $routes = $this->apiGatedRoutes();
        $this->assertNotEmpty($routes);

        foreach ($routes as $key => $route) {
            $response = $this->hit($route);
            $this->assertSame(404, $response->getStatusCode(), "{$key} answered {$response->getStatusCode()} while games is closed");
        }
    }

    public function test_opening_games_restores_every_api_games_route(): void
    {
        $this->setGames(false);
        $this->setGames(true);
        $this->actAsPlayer();
        Http::fake();

        foreach ($this->apiGatedRoutes() as $key => $route) {
            $status = $this->hit($route)->getStatusCode();
            $this->assertNotContains($status, [403, 404], "{$key} still refused after reopening games");
        }
    }

    public function test_games_is_open_by_default_with_no_row_and_with_the_seeded_row(): void
    {
        AppFeature::where('slug', 'games')->delete();
        Cache::forget('app_feature_status_games');
        $this->assertTrue(AppFeatureService::isEnable('games'), 'a missing row must read as open');

        // the games row is the feature's own now: its migration (2026_10_02_120000, in Modules/Games) plants it open
        (require base_path('Modules/Games/Database/Migrations/2026_10_02_120000_seed_games_app_feature_row.php'))->up();
        Cache::forget('app_feature_status_games');
        $row = AppFeature::where('slug', 'games')->first();
        $this->assertNotNull($row, 'the games migration must create the games row so the owner sees a card');
        $this->assertSame(1, (int) $row->status);
        $this->assertTrue(AppFeatureService::isEnable('games'));
    }

    // ---- 3. admin screens ----

    public function test_admin_games_screens_are_refused_with_games_closed_and_pass_when_open(): void
    {
        $middleware = new AppFeatureEnable();
        $next = fn () => response('ok', 200);
        $request = Request::create('/admin/all-games', 'GET');

        $this->setGames(false);
        try {
            $middleware->handle($request, $next, 'games');
            $this->fail('admin games screen was not refused while games is closed');
        } catch (HttpException $e) {
            $this->assertSame(403, $e->getStatusCode());
        }

        $this->setGames(true);
        $this->assertSame(200, $middleware->handle($request, $next, 'games')->getStatusCode());
    }

    public function test_the_features_page_that_flips_the_switch_is_not_behind_games(): void
    {
        foreach (Route::getRoutes() as $route) {
            if (str_contains($route->uri(), 'app-features')) {
                $this->assertFalse($this->isGated($route), $route->uri() . ' must stay reachable to reopen games.');
            }
        }
    }

    // ---- 4. the open check the app reads ----

    /** @dataProvider states */
    public function test_app_check_reports_is_games_active(bool $open): void
    {
        $this->setGames($open);

        $response = $this->postJson('/api/config/app-check', ['version' => 1, 'OS' => 'Android'])->assertOk();

        // closed = the feature's answers are not there; the app reads a missing is_games_active as on (its default) and hides every entry on the missing game_available
        $open ? $response->assertJsonPath('is_games_active', true) : $response->assertJsonMissingPath('is_games_active');
    }

    public static function states(): array
    {
        return ['open' => [true], 'closed' => [false]];
    }

    // ---- 5. the light in-chat games are not part of the switch ----

    public function test_no_light_game_or_chat_route_is_behind_games(): void
    {
        $leaks = [];
        foreach (Route::getRoutes() as $route) {
            $uri = $route->uri();
            if ($this->isGated($route)
                && preg_match('#dice|rps|rock|paper|scissor|lucky-?number|chat|message#i', $uri)) {
                $leaks[] = $uri;
            }
        }

        $this->assertSame([], $leaks, 'light games / chat must not depend on the games switch');
    }
}
