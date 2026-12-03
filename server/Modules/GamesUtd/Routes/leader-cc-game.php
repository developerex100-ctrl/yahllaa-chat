<?php

use Modules\GamesUtd\Http\Controllers\LeaderCCgameController;

/**
 * The three provider-to-server wallet callbacks for individual
 * games, in one file because RouteServiceProvider mounts them TWICE: once under
 * /api (the documented path) and once on the bare path, which LeaderCC's
 * servers have been observed to call. They were previously declared twice, in
 * routes/game.php and inline in RouteServiceProvider, and two hand-maintained
 * copies of a money route drift — a parameter added to the signature base on
 * one mount and not the other would reject or, worse, accept the wrong calls.
 * One declaration cannot drift.
 *
 * LogApiRequestResponse is dropped because it serialises the whole request and
 * response body, and these carry player tokens.
 *
 * No rate limit at all on these three routes (owner decision 11-01: every player plays freely,
 * these apps have very many users). Both throttle:api and the bare `throttle` alias are excluded,
 * so no throttle middleware of any kind runs; every player of every client arrives from the
 * provider's one IP, so any per-IP ceiling would answer 429 to the whole platform and leave bets
 * unsettled. The gate is verify.game.signature (provider app key over the request fields) plus the
 * player-token lookup, both untouched.
 */
Route::prefix('leader-cc-game')
    ->withoutMiddleware([\App\Http\Middleware\LogApiRequestResponse::class, 'throttle:api', 'throttle'])
    ->middleware(['verify.game.signature', \Modules\GamesUtd\Http\Middleware\MeasureRequestTimeMiddleware::class])
    ->group(function () {

        Route::post('get-user-info', [LeaderCCgameController::class, 'userInformation']);
        Route::post('change-balance', [LeaderCCgameController::class, 'updateGameCoin']);
        Route::post('make-up-orders', [LeaderCCgameController::class, 'makeUpOrders']);
    });

/*
 * Performance fix: LeaderCC spam - 10.5% of all requests (1,047 out of 10K) hit /leader-cc-game/* without the /api/ prefix on a path
 * that is none of the three above. HTTP 200 stops the provider's retry storm, but the application code must be an ERROR: anything
 * landing here is an unknown path, and answering errorCode 0 would fake-success a wallet operation (balance divergence). Bare mount
 * only (it was routes/web.php's catch-all, the base's until 2026-10-23), after the three real callbacks so they always win.
 */
if (trim((string) Route::getLastGroupPrefix(), '/') === '') {
    Route::prefix('leader-cc-game')
        ->withoutMiddleware([\App\Http\Middleware\LogApiRequestResponse::class, 'throttle:api', 'throttle'])
        ->group(function () {
            Route::any('{any}', function () {
                return response()->json(['errorCode' => 4005, 'errorMsg' => 'unknown path', 'data' => []]);
            })->where('any', '.*');
        });
}
