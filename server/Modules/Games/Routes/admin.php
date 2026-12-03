<?php

use Illuminate\Support\Facades\Route;

// The user profile's "can play" switch (until 2026-10-23 in the base app/Admin/routes.php): same uri, name and middleware.
Route::group([
    'prefix' => 'admin',
    'middleware' => ['web', 'admin', 'admin.rbac'],
], function () {
    Route::post('users/{id}/toggle-can-play', \Modules\Games\Http\Controllers\Web\CanPlaySwitchController::class)->name('users.toggle-can-play');
});

// The URLs of this feature's dashboard cards (until 2026-10-27 rows of the base config/portal_screens.php): same uris, names and middleware.
\App\Admin\Support\DashboardCardRoutes::register([
    ['statistics/game-summary', 'gameSummary'],
    ['statistics/game-top-games', 'gameTopGames'],
    ['statistics/game-top-users', 'gameTopUsers'],
]);
