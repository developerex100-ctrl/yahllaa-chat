<?php

use Illuminate\Support\Facades\Route;
use Modules\Vip\Http\Controllers\Api\VipController;

Route::prefix('api/v2/vip')->middleware(['api', 'auth:sanctum'])->group(function () {
    // the title (or name plate) each of these users shows next to their name, read in one call
    Route::get('/identity', [VipController::class, 'identity']);
});

Route::prefix('api/v1/vip')->middleware(['api', 'auth:sanctum'])->group(function () {
    Route::get('/', [VipController::class, 'index']);
    Route::post('/buy', [VipController::class, 'buy']);
    Route::post('/gift', [VipController::class, 'gift']);
    Route::post('/wear', [VipController::class, 'wear']);
    Route::post('/switch', [VipController::class, 'switch']);
    Route::get('/gifts', [VipController::class, 'gifts']);
    Route::get('/bag', [VipController::class, 'bag']);
    Route::get('/settings', [VipController::class, 'settings']);
});
