<?php

declare(strict_types=1);

namespace Modules\VipCenter\Providers;

use Illuminate\Support\ServiceProvider;
use Modules\VipCenter\Services\VipPurchase;
use Modules\VipCenter\Support\Vips;

class VipServiceProvider extends ServiceProvider
{
    public function boot(): void
    {
        $this->loadMigrationsFrom(__DIR__ . '/../Database/Migrations');
        $this->loadTranslationsFrom(__DIR__ . '/../Resources/lang', 'vip');
        $this->loadViewsFrom(__DIR__ . '/../Resources/views', 'vipcenter');

        // Another feature can hand a VIP to a user (a prize, a milestone, a role).
        \App\Support\FeatureCalls::register(
            'vip.award',
            'vipcenter',
            fn (int $userId, int $levelId, ?int $days = null, string $source = 'feature'): bool => Vips::award($userId, $levelId, $days, $source)
        );
        // Who holds which level, for a screen that draws a VIP badge beside a name.
        \App\Support\FeatureCalls::register(
            'vip.held',
            'vipcenter',
            fn (array $userIds): array => Vips::held($userIds)
        );
    }

    public function register(): void
    {
        $this->app->singleton(VipPurchase::class);
    }
}
