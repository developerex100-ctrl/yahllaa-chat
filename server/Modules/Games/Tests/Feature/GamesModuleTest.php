<?php

namespace Modules\Games\Tests\Feature;

use App\Admin\Support\HandleActionPolicy;
use App\Admin\Support\HandleActionRegistry;
use App\Features\FeatureValidator;
use App\Features\FirstPartyCatalogue;
use Modules\Games\Entities\AllGame;
use Modules\Games\Entities\CoinGameUser;
use Modules\Games\Providers\GamesServiceProvider;
use Tests\TestCase;

/** The games are a module: the base no longer names their middleware, route files or panel entries */
final class GamesModuleTest extends TestCase
{
    protected function tearDown(): void
    {
        HandleActionRegistry::flush();
        parent::tearDown();
    }

    public function test_the_route_files_left_the_base(): void
    {
        $this->assertFileDoesNotExist(base_path('routes/game.php'));
        $this->assertFileDoesNotExist(base_path('routes/leader-cc-game.php'));
    }

    public function test_the_panel_entries_leave_the_base_and_come_back_from_the_provider_with_the_old_values(): void
    {
        foreach ([AllGame::class, CoinGameUser::class] as $model) {
            $this->assertArrayNotHasKey($model, HandleActionPolicy::DELETE_PERMISSIONS);
        }

        HandleActionRegistry::flush(); // the provider is not booted: nothing registered them
        $this->assertArrayNotHasKey(AllGame::class, HandleActionPolicy::deletePermissions());
        $this->assertArrayNotHasKey(CoinGameUser::class, HandleActionPolicy::deletePermissions());

        GamesServiceProvider::registerHandleActions();
        GamesServiceProvider::registerHandleActions();
        $this->assertSame('games', HandleActionPolicy::deletePermissions()[AllGame::class]);
        $this->assertSame('user-coin-report', HandleActionPolicy::deletePermissions()[CoinGameUser::class]);
    }

    public function test_the_manifest_is_valid_and_declares_what_the_provider_does(): void
    {
        $dir = base_path('Modules/Games');
        $manifest = json_decode((string) file_get_contents($dir . '/feature.json'), true, 64, JSON_THROW_ON_ERROR);

        $problems = (new FeatureValidator($dir, FirstPartyCatalogue::none(), false))->validate($manifest);
        $this->assertSame([], $problems);
        $this->assertSame('games', $manifest['slug']);
        $this->assertSame(
            ['all_game_delete', 'coin_game_user_delete'],
            array_column($manifest['slots']['handle_actions'], 'id')
        );
    }
}
