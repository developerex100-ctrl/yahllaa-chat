<?php

use App\Http\Controllers\Tulasi\TulasiController;
use Illuminate\Support\Facades\Route;

/*
 * Alamat merchant untuk platform Tulasi (grlive.in). Ketiganya POST dan berisi
 * payload terkunci: dibuka dengan kunci pribadi merchant, dibalas dengan kunci
 * publik platform. Isi URL ini di kolom "URL Panggilan Balik" dashboard Tulasi.
 */
Route::prefix('tulasi')->group(function () {
    Route::post('userInformation', [TulasiController::class, 'userInformation']);
    Route::post('updateBalance', [TulasiController::class, 'updateBalance']);
    Route::post('updateGameList', [TulasiController::class, 'updateGameList']);
    Route::get('ping', [TulasiController::class, 'ping']);
});
