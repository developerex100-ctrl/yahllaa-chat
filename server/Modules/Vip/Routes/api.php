<?php

use Illuminate\Support\Facades\Route;
use Modules\Vip\Http\Controllers\Api\VipController;

Route::prefix('api/v1/vip')->middleware(['api', 'auth:sanctum'])->group(function () {
    Route::get('/', [VipController::class, 'index']);
    Route::post('/buy', [VipController::class, 'buy']);
    Route::post('/gift', [VipController::class, 'gift']);
    Route::post('/wear', [VipController::class, 'wear']);
    Route::post('/switch', [VipController::class, 'switch']);
    Route::get('/gifts', [VipController::class, 'gifts']);
});
