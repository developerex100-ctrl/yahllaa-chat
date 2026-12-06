<?php

use App\Http\Controllers\LuckyGiftAdminController;
use Illuminate\Support\Facades\Route;

/*
| The lucky gift's panel page, behind the same admin guard as the DANA orders page.
*/
Route::group([
    'prefix' => config('admin.route.prefix', 'admin'),
    'middleware' => ['web', 'admin', 'adminIp', 'multiLanguage'],
], function () {
    Route::get('lucky-gifts', [LuckyGiftAdminController::class, 'index']);
    Route::post('lucky-gifts/save', [LuckyGiftAdminController::class, 'save']);
    Route::post('lucky-gifts/pool', [LuckyGiftAdminController::class, 'pool']);
});
