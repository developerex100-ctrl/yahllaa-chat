<?php

namespace Modules\GamesUtd\Providers;

use App\Models\User;
use Illuminate\Support\ServiceProvider;
use Modules\GamesUtd\Entities\GameProviderSetting;
use Modules\GamesUtd\Entities\PercentageGameUsers;
use Modules\GamesUtd\Observers\GameProviderSettingObserver;

/**
 * UTD Games with coins (add-on of the games feature): the games' provider side.
 *
 * The route file (Routes/leader-cc-game.php) is mounted by the base's RouteServiceProvider, not here: a
 * module provider boots after that callback, so its routes would register behind routes/web.php's /leader-cc-game catch-all,
 * which answers 4005 and would shadow the wallet callbacks.
 */
class GamesUtdServiceProvider extends ServiceProvider
{
    public function register(): void
    {
    }

    public function boot(): void
    {
        $this->loadTranslationsFrom(module_path('GamesUtd', 'Resources/lang'), 'games_utd');
        $this->loadMigrationsFrom(module_path('GamesUtd', 'Database/Migrations'));
        $this->loadViewsFrom(module_path('GamesUtd', 'Resources/views'), 'games_utd');

        // the provider's per-user percentage (the "water" of get-user-info), the relation the base used to carry
        User::resolveRelationUsing('gamePercentage', fn (User $user) => $user->hasOne(PercentageGameUsers::class));

        // the provider's card on the Third Party settings page
        \App\Admin\Support\PanelSlots::register('settings.third_party', 'games', 'games_utd', ['label' => 'Games', 'icon' => 'fa-gamepad', 'view' => 'games_utd::admin.settings.game']);

        // the games bar's smallest win (the big-win banner the wallet callback sends): the number is read here, so it is registered here, on Games > Games Settings
        \Modules\Games\Support\SettingFields::register('game_bar', 'games_utd', [
            'config' => 'game_map_win_coins', // the stored name is kept as it is
            'default' => 10000,
            'min' => 1,
            'label' => 'Games bar: the smallest win shown',
            'hint' => 'When a player wins this amount or more in one round, the win appears in the games bar for all users.',
            'order' => 10,
        ]);

        // the limit of the page "Wins with no matching bet": a win above it is marked over the limit when it is recorded (empty or 0 = no limit)
        \Modules\Games\Support\SettingFields::register('unmatched_win_limit', 'games_utd', [
            'config' => \Modules\GamesUtd\Support\WinMarker::LIMIT_CONFIG,
            'default' => 0,
            'min' => 0,
            'label' => 'Alert limit for a win with no matching bet',
            'hint' => 'A win with no bet of the same player in the same round, above this amount, is marked and shown first on the page Wins with no matching bet. 0 means no limit.',
            'order' => 20,
        ]);

        // the card's own numbers (the page does not know them): whether the provider is on and a key is saved, never the key
        \Illuminate\Support\Facades\View::composer('games_utd::admin.settings.game', fn ($view) => $view->with('utdSettings', \Modules\GamesUtd\Support\ProviderStatus::utdProvider()));

        // a catalogue with no active provider is a games outage that a cached row hides: a line of the appgo:watch-disk report
        \App\Support\WatchChecks::register('game_providers', 'games_utd', fn (): array => \Modules\GamesUtd\Support\ProviderStatus::watchRows());

        // the card's fields never reach the generic settings saver (it would store the provider key as a plain row)
        \App\Support\SettingsGuard::register('games_utd', new \Modules\GamesUtd\Support\ProviderFormRule());

        self::registerMiddlewareAliases($this->app['router']);
        self::registerObservers();
    }

    /** cache invalidation of the add-on's own table (this was a row of config/feature_observers.php) */
    public static function registerObservers(): void
    {
        GameProviderSetting::observe(GameProviderSettingObserver::class);
    }

    public static function registerMiddlewareAliases($router): void
    {
        $router->aliasMiddleware('verify.game.signature', \Modules\GamesUtd\Http\Middleware\VerifyLeaderCCMiddleWare::class);
    }
}
