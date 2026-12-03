<?php

use Illuminate\Support\Facades\Route;
use Modules\Games\Http\Controllers\CoinGameArchiveReportController;

// Coin Game Archive Report
Route::middleware(['admin'])->get('/coin-game-archive-report', [CoinGameArchiveReportController::class, 'htmlReport'])->name('coin-game-archive-report');
