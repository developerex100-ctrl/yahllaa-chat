<?php

use App\Http\Controllers\MiniGame\MiniGameController;
use Illuminate\Support\Facades\Route;

/*
 * Game milik sendiri (tanpa penyedia UTD). App membuka halaman game lewat katalog
 * All Games (tipe UTD Game) dan menambahkan ?uid=&token=&lang= ke URL-nya, jadi
 * token pengguna yang sama dipakai halaman ini untuk memotong dan membayar koin.
 */
Route::get('game/{slug}', [MiniGameController::class, 'page']);
Route::get('game/{slug}/me', [MiniGameController::class, 'me'])->middleware('throttle:120,1');
Route::post('game/{slug}/bet', [MiniGameController::class, 'bet'])->middleware('throttle:120,1');
