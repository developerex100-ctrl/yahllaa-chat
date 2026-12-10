<?php

declare(strict_types=1);

use Illuminate\Support\Facades\Route;
use Modules\VipCenter\Http\Controllers\Api\VipController;

Route::middleware(['auth:sanctum', 'checkLatestToken', 'generalBan', 'update.last.seen'])
    ->prefix('v2/vip')
    ->group(function (): void {
        Route::get('/', [VipController::class, 'index']);
        Route::post('/buy', [VipController::class, 'buy']);
        Route::post('/activate', [VipController::class, 'activate']);
        Route::post('/stop', [VipController::class, 'stop']);
        Route::post('/gift', [VipController::class, 'gift']);
    });
