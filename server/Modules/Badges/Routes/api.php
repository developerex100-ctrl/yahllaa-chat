<?php

declare(strict_types=1);

use Illuminate\Support\Facades\Route;
use Modules\Badges\Http\Controllers\Api\BadgeController;

Route::middleware(['auth:sanctum', 'checkLatestToken', 'generalBan', 'update.last.seen'])
    ->prefix('v2/badges')
    ->group(function (): void {
        Route::get('/', [BadgeController::class, 'index']);
        Route::post('/wear', [BadgeController::class, 'wear']);
        Route::post('/buy', [BadgeController::class, 'buy']);
    });
