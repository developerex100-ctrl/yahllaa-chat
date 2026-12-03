<?php

use Illuminate\Support\Facades\Route;
use Modules\Games\Http\Controllers\AllGameController;
use Modules\Games\Http\Controllers\PlayController;

/*
 * The games' app API (mounted under /api by GamesServiceProvider): the catalogue and who is playing now.
 * The provider side (wallet callbacks, webhooks) is the games_utd add-on's.
 */

Route::middleware(['auth:sanctum', 'checkLatestToken', 'generalBan', 'update.last.seen'])->group(
    function () {
        Route::get('users/play', [PlayController::class, 'players'])->middleware('appFeatureEnable:games');
        Route::get('users/stop-play', [PlayController::class, 'stopPlay']);


        Route::prefix('all-games1')->middleware(['appFeatureEnable:games'])->group(function () {
            Route::get('/v2/catalogue', [AllGameController::class, 'catalogue']);
            Route::post('update-game', [AllGameController::class, 'updateGame']);
        });
    }
);
