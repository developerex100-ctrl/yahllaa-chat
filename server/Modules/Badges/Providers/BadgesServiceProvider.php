<?php

declare(strict_types=1);

namespace Modules\Badges\Providers;

use Illuminate\Support\ServiceProvider;
use Modules\Badges\Services\BadgeAwarder;
use Modules\Badges\Support\Badges;

class BadgesServiceProvider extends ServiceProvider
{
    public function boot(): void
    {
        $this->loadMigrationsFrom(__DIR__ . '/../Database/Migrations');
        $this->loadTranslationsFrom(__DIR__ . '/../Resources/lang', 'badges');
        // Routes are mounted by RouteServiceProvider (api under /api, panel under the admin prefix).

        // Any feature with a reward form can pay a badge through this call.
        \App\Support\FeatureCalls::register(
            'badges.award',
            'badges',
            fn (int $userId, int $badgeId, ?int $days = null, string $source = 'feature'): bool => Badges::award($userId, $badgeId, $days, $source)
        );
        // The reward forms of every feature (daily prize, ranking, role rewards, milestones, levels, the super package)
        // offer a badge as soon as this module is on, and pay it with the days the form names.
        $this->callAfterResolving(
            \App\Rewards\RewardKinds::class,
            fn (\App\Rewards\RewardKinds $kinds) => $kinds->register(new \Modules\Badges\Services\BadgeRewardKind())
        );

        \App\Support\FeatureCalls::register(
            'badges.held',
            'badges',
            fn (array $userIds): array => Badges::held($userIds)
        );
    }

    public function register(): void
    {
        $this->app->singleton(BadgeAwarder::class);
    }
}
