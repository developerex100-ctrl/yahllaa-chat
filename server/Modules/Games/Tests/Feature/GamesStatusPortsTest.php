<?php

namespace Modules\Games\Tests\Feature;

use Illuminate\Support\Facades\Artisan;
use Tests\TestCase;

/** The games rank has its own backfill command, which hands the period to the ranking (the provider's status and watch line: GamesUtdProviderStatusTest) */
final class GamesStatusPortsTest extends TestCase
{
    use \Modules\Games\Tests\Support\RequiresFeatures;

    public function test_the_ranking_backfill_command_hands_the_games_section_to_the_ranking_service(): void
    {
        $this->requireFeatures('Ranking');
        $service = \Mockery::mock(\Modules\Ranking\Services\GameRankingService::class);
        $service->shouldReceive('backfillFromDB')->once()->with('weekly')->andReturn(5);
        $this->app->instance(\Modules\Ranking\Services\GameRankingService::class, $service);

        // ranking:backfill rebuilds every section from the ScoreHistory port into Redis (it needs a Redis); the games rank has its own command, which
        // hands the period to GameRankingService, so this one needs no Redis
        Artisan::call('game:backfill-ranking', ['--type' => 'weekly']);
        $this->assertStringContainsString('→ 5 users loaded into Redis', Artisan::output());
    }
}
