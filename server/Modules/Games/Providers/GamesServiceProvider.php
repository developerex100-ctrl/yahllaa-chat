<?php

namespace Modules\Games\Providers;

use App\Admin\Support\HandleActionRegistry;
use App\Admin\Support\PanelSlots;
use Modules\Games\Services\CoinReportGames;
use Modules\Games\Services\GamesDashboardCards;
use App\Models\User;
use Modules\Wallet\Support\ProfitSources\ProfitSources;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\ServiceProvider;
use Modules\Games\Console\AggregateCoinGameUsers;
use Modules\Games\Console\AggregateOldCoinGameUsers;
use Modules\Games\Console\ArchiveCoinGameUsers;
use Modules\Games\Console\BackfillGamesUnlocks;
use Modules\Games\Entities\AllGame;
use Modules\Games\Entities\CoinGameUser;
use Modules\Games\Support\CoinGameProfitSource;

/**
 * The games' own side of the base: who may see the games, the ranking and profit feeds, the cache observer of the play log, the app routes, and what the games' panel screens may delete. The provider's side (the wallet callbacks, the
 * webhooks, the provider settings) is the games_utd add-on, Modules/GamesUtd.
 */
class GamesServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(\Modules\Games\Ports\GameTopGamers::class, \Modules\Games\Support\TopGamers::class);
        // the coins won, told to the ranking when it rebuilds a board (the live side is RankingFeed::gamePlayed)
        $this->callAfterResolving(\Modules\Ranking\Ports\ScoreHistories::class, fn (\Modules\Ranking\Ports\ScoreHistories $histories) => $histories->register(new \Modules\Games\Support\GamesScoreHistory()));
    }

    public function boot(): void
    {
        $this->loadTranslationsFrom(module_path('Games', 'Resources/lang'), 'games');
        // the home top-avatars block asks this by name (no list of the winners' classes): the same rows the GameTopGamers port gives
        \App\Support\FeatureCalls::register('games.top_gamers', 'games', fn (): array => app(\Modules\Games\Support\TopGamers::class)->topGamers());
        // the coins BET in the games over a window (today's rows and the archive together): a user's total, and the users over a
        // threshold page by page (the Game welfare event asks both by name; Games/FEATURE.md "للمطورين")
        \App\Support\FeatureCalls::register('games.bet_total', 'games', fn (int $userId, \Carbon\CarbonInterface $from, \Carbon\CarbonInterface $to): int => app(\Modules\Games\Support\BetTotals::class)->forUser($userId, $from, $to));
        \App\Support\FeatureCalls::register('games.bettors_over', 'games', fn (\Carbon\CarbonInterface $from, \Carbon\CarbonInterface $to, int $min, int $afterUserId, int $limit): array => app(\Modules\Games\Support\BetTotals::class)->usersOver($from, $to, $min, $afterUserId, $limit));
        // the switched-on games as pictures for another feature's page (name, icon url, order; cached, dropped when a game is saved or deleted)
        \App\Support\FeatureCalls::register('games.enabled_icons', 'games', fn (int $limit = \Modules\Games\Support\EnabledIcons::DEFAULT_LIMIT): array => app(\Modules\Games\Support\EnabledIcons::class)->list($limit));
        \Modules\Games\Entities\AllGame::saved(fn () => \Modules\Games\Support\EnabledIcons::forget());
        \Modules\Games\Entities\AllGame::deleted(fn () => \Modules\Games\Support\EnabledIcons::forget());
        // a daily task may ask for game rounds: the activity kind is declared here, the round-played event is raised by the provider's settle call (GamesUtd)
        \App\Events\Users\UserActivity::registerKind('games.match_played', 'Play a game round', 'games');
        // the columns and relations of the platform admin's users list that this feature's cells and buttons read
        \App\Admin\Support\PanelSlots::register('users.scope', 'users_list_games', 'games', [
            'apply' => function (object $model): void {
                $model->addSelect(['can_play']);
            },
            'screens' => ['users'],
        ]);
        // the app sends its games-image time as `games_image_time`; the check answers `images` (was read as the non-existent `images_time`, so it never matched and force-refetched every cold start)
        \App\Support\VersionPayload::register('images', 'games', fn (array $ctx): bool => app(\App\Http\Controllers\VersionController::class)->isUpdated('images_updated_at', @$ctx['request']->games_image_time));
        \App\Support\VersionPayload::register('is_games_active', 'games', fn (): bool => (bool) \App\Services\AppFeatureService::isEnable('games'));

        // the feature's panel routes that are not registry screens (closures, legacy aliases), moved out of the base route files
        $this->loadRoutesFrom(module_path('Games', 'Routes/admin.php'));

        $this->loadMigrationsFrom(module_path('Games', 'Database/Migrations'));
        $this->loadViewsFrom(module_path('Games', 'Resources/views'), 'games');

        if (! $this->app->routesAreCached()) {
            Route::prefix('api')->middleware('api')->group(module_path('Games', 'Routes/api.php'));
            Route::middleware('web')->group(module_path('Games', 'Routes/web.php'));
        }

        // the relations the base used to carry: a user's game and a user's coin-game rows (the base asks the UserGameStats
        // port, never these)
        User::resolveRelationUsing('nowGame', fn (User $user) => $user->belongsTo(AllGame::class, 'game_id'));
        User::resolveRelationUsing('coinGameUser', fn (User $user) => $user->hasMany(CoinGameUser::class));

        // the flag the app reads to show the games: in the me answer as game_available, in a user card as game_available too (the base's answers carry it only with this feature)
        \App\Support\UserPayload::extend('my_data', 'games', fn (User $user) => ['game_available' => $this->app->make(\Modules\Games\Services\GamesVisibility::class)->visible($user)]);
        \App\Support\UserPayload::extend('show_user', 'games', fn (User $user) => ['game_available' => $this->app->make(\Modules\Games\Services\GamesVisibility::class)->seen($user) ? 1 : 0]);

        // the English translation of a game's name is also written to the old `name_en` column while a reader of it has not moved to the translation system (legacy mirror)
        \App\Support\I18n\TranslatableRegistry::writer('all_games', 'name', function (int $id, string $language, string $text): void {
            if ($language === 'en' && \Illuminate\Support\Facades\Schema::hasColumn('all_games', 'name_en')) {
                \Illuminate\Support\Facades\DB::table('all_games')->where('id', $id)->update(['name_en' => $text === '' ? null : $text]);
            }
        });

        // the users' and hosts' "can play" button is this feature's (it was drawn by the base's users grid)
        if (! class_exists('App\Admin\Actions\CanPlaySwitchAction', false)) {
            class_alias(\Modules\Games\Admin\Actions\CanPlaySwitchAction::class, 'App\Admin\Actions\CanPlaySwitchAction');
        }
        // the coin games' numbers on the user statistics screen: the won / lost rows of its totals and the two cards
        $stats = fn () => $this->app->make(\Modules\Games\Services\EloquentUserGameStats::class);
        PanelSlots::register(\App\Admin\Support\UserStatisticParts::ROW, 'coin_games.earned', 'games', ['side' => 'earned', 'key' => 'coin_games', 'label' => 'coin_games', 'value' => fn (User $u) => $stats()->coinsWon($u)]);
        PanelSlots::register(\App\Admin\Support\UserStatisticParts::ROW, 'coin_games.losed', 'games', ['side' => 'losed', 'key' => 'coin_games', 'label' => 'coin_games', 'value' => fn (User $u) => $stats()->coinsLost($u)]);
        PanelSlots::register(\App\Admin\Support\UserStatisticParts::CARD, 'game_winnings', 'games', ['label' => 'Game Winnings', 'icon' => 'fa-gamepad', 'tone' => 'success', 'order' => 70, 'value' => fn (User $u) => (float) $stats()->coinsWon($u), 'sub' => fn (User $u) => $stats()->rounds($u) . ' ' . trans('rounds')]);
        PanelSlots::register(\App\Admin\Support\UserStatisticParts::CARD, 'game_losses', 'games', ['label' => 'Game Losses', 'icon' => 'fa-gamepad', 'tone' => 'danger', 'order' => 71, 'value' => fn (User $u) => (float) $stats()->coinsLost($u)]);

        // the "can play" switch of the users' and hosts' forms: the games draw it in the place the forms leave for the features
        PanelSlots::register(\App\Admin\Support\UserFormFields::PLACE, 'can_play', 'games', [
            'apply' => fn (\Encore\Admin\Form $form, string $screen) => \Modules\Games\Admin\Support\CanPlayFormField::apply($form),
            'screens' => ['shared-users', 'agency-users'],
            'order' => 30,
        ]);
        \App\Admin\Support\UserRowActions::register('can-play-switch', 'games', fn ($row) => new \Modules\Games\Admin\Actions\CanPlaySwitchAction(), 'can-Play-switch', 15, null, ['users', 'hosts']);

        $this->commands([AggregateCoinGameUsers::class, AggregateOldCoinGameUsers::class, ArchiveCoinGameUsers::class, BackfillGamesUnlocks::class]);
        $this->callAfterResolving(Schedule::class, function (Schedule $schedule) {
            $schedule->command('coin_game:archive')
                ->dailyAt('07:00')
                ->withoutOverlapping()
                ->runInBackground();

            $schedule->command('coin-game:aggregate')
                ->dailyAt('07:00')
                ->withoutOverlapping()
                ->runInBackground();
        });

        // the pieces the feature adds to base panel screens (the screens ask PanelSlots, they never name the games)
        PanelSlots::register('dashboard.tab', 'game', 'games', ['label' => 'Game', 'icon' => 'fa-gamepad', 'view' => 'games::dashboard.game_tab', 'platform_profit' => true]);
        foreach ([
            'gameSummary' => ['statistics/game-summary', 'summary'],
            'gameTopGames' => ['statistics/game-top-games', 'topGames'],
            'gameTopUsers' => ['statistics/game-top-users', 'topUsers'],
        ] as $action => [$uri, $method]) {
            PanelSlots::register('dashboard.card', $action, 'games', [
                'uri' => $uri,
                'handler' => fn (\Illuminate\Http\Request $r, \App\Admin\Support\DashboardCardScope $scope) => GamesDashboardCards::$method($r, $scope),
                'permission' => 'browse-games',
                'portals' => ['admin'],
            ]);
        }
        PanelSlots::register('coin_report.tab', 'games', 'games', [
            'label' => 'Games',
            'grid' => fn () => CoinReportGames::grid(),
            'cards' => fn () => CoinReportGames::cards(),
        ]);
        PanelSlots::register('default_screen.option', 'game', 'games', [
            'label' => 'Game',
            // the slot of the app's bottom bar this screen sits in (the icons of the app appearance page)
            'nav_tab' => 2,
            'nav_label' => 'استكشاف / Explore (or Games)',
            'enabled' => fn () => (\App\Helpers\Common::getSettingValue('game_status') ?? 1) == 1,
        ]);

        // the Game board of the ranking prizes (tab, filter, payout): this feature fills it, so a server without it has none
        if (class_exists(\Modules\RankingReward\Support\RewardBoards::class)) {
            \Modules\RankingReward\Support\RewardBoards::register('game', 'game', (new \Modules\Games\Support\GamesRewardBoard())->__invoke(...));
        }

        self::registerHandleActions();
        self::registerObservers();
        $this->app->make(ProfitSources::class)->register(new CoinGameProfitSource());
    }

    /** cache invalidation of the play log (this was a row of config/feature_observers.php) */
    public static function registerObservers(): void
    {
    }

    public static function registerHandleActions(): void
    {
        HandleActionRegistry::register('games', [
            'actions' => [
                \Modules\Games\Admin\Actions\CanPlaySwitchAction::class => ['models' => [User::class], 'permissions' => ['can-Play-switch-users', 'can-Play-switch-hosts']],
            ],
            'deletePermissions' => [
                AllGame::class => 'games',
                CoinGameUser::class => 'user-coin-report',
            ],
        ]);
    }
}
