<?php

declare(strict_types=1);

use Illuminate\Support\Facades\Route;
use Modules\Badges\Http\Controllers\Api\BadgeController;

Route::middleware(['auth:sanctum', 'checkLatestToken', 'generalBan', 'update.last.seen'])
    ->prefix('v2/badges')
    ->group(function (): void {
        Route::get('/', [BadgeController::class, 'index']);
        // The badge each user on screen shows next to the name: one read for the identity rows (50 ids at most).
        Route::get('/identity', [BadgeController::class, 'identity']);
        Route::post('/wear', [BadgeController::class, 'wear']);
        Route::post('/buy', [BadgeController::class, 'buy']);
    });
