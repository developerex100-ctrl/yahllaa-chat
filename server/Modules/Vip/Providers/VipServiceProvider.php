<?php

namespace Modules\Vip\Providers;

use App\Support\FeatureCalls;
use Illuminate\Support\ServiceProvider;
use Modules\Vip\Console\DeleteExpiredVips;
use Modules\Vip\Services\VipService as V;

/** VIP owns every vip.* call. Other modules are never changed: VIP adapts to them. */
class VipServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        self::registerCalls();
    }

    public function boot(): void
    {
        $dir = dirname(__DIR__);
        $this->loadMigrationsFrom($dir . '/Database/Migrations');
        $this->loadRoutesFrom($dir . '/Routes/api.php');
        $this->loadRoutesFrom($dir . '/Routes/admin.php');
        $this->loadTranslationsFrom($dir . '/Resources/lang', 'vip');
        if ($this->app->runningInConsole()) {
            $this->commands([DeleteExpiredVips::class]);
        }
        $this->app->booted(function () {
            $this->app->make(\Illuminate\Console\Scheduling\Schedule::class)->command('vip:delete-expired')->hourly();
        });
    }

    public static function registerCalls(): void
    {
        $o = 'vip';
        FeatureCalls::register('vip.card', $o, fn ($default, string $what, $user, array $opts = []) => V::card($default, $what, $user, $opts));
        FeatureCalls::register('vip.privilege_has', $o, fn ($default, $user, $kind): bool => V::privilegeHas($user, $kind));
        FeatureCalls::register('vip.privilege_item', $o, fn ($default, $user, $kind) => V::privilegeItem($user, (int) $kind) ?? $default);
        FeatureCalls::register('vip.privilege_color', $o, fn ($default, $user) => V::privilegeColor($user) ?? $default);
        FeatureCalls::register('vip.holds_level', $o, fn ($default, $user, int $level = 1): bool => V::holdsLevel($user, $level));
        FeatureCalls::register('vip.user_vips', $o, fn ($default, $user): array => V::userVips($user));
        FeatureCalls::register('vip.valid_ids', $o, fn ($default = null): array => V::validIds());
        FeatureCalls::register('vip.valid_ids_query', $o, fn ($default = null) => V::validIdsQuery());
        FeatureCalls::register('vip.dedicate_level', $o, fn ($default, $model, $request, $user) => V::dedicateLevel($model, $request, $user) ?? $default);
        FeatureCalls::register('vip.never_activated', $o, fn ($default, $user, int $level): bool => V::neverActivated($user, $level));
        FeatureCalls::register('vip.activate_on_first_wear', $o, function ($default, $user, int $level) { V::activateOnFirstWear($user, $level); return true; });
        FeatureCalls::register('vip.delete_expired', $o, fn ($default = null): int => V::deleteExpired());
    }
}
