<?php

use App\Http\Controllers\LuckyGiftController;
use Illuminate\Support\Facades\Route;

/*
| The lucky gift's two reads. The round itself is written by the GiftSent listener, inside the
| send, so nothing here can pay anybody.
*/
Route::middleware(['auth:sanctum', 'checkLatestToken', 'generalBan'])->group(function () {
    Route::get('lucky/gifts', [LuckyGiftController::class, 'gifts']);
    Route::get('lucky/last', [LuckyGiftController::class, 'last']);
});
