<?php

use App\Http\Controllers\QrisPayController;
use Illuminate\Support\Facades\Route;

/*
| The QRIS payment page the app opens: our own address, our own name. No auth — the coin_logs id
| in the path is the only key, and it grants nothing but a look at that one charge.
*/

Route::get('/pay/{id}', [QrisPayController::class, 'show'])->where('id', '[0-9]{1,18}');
Route::get('/pay/{id}/status', [QrisPayController::class, 'status'])->where('id', '[0-9]{1,18}');
