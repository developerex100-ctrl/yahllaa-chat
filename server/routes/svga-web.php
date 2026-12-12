<?php

use App\Http\Controllers\Web\SvgaToolController;

// Alat umum: gambar (png, jpg, webp, gif) jadi file .svga yang bisa diunduh.
Route::get('/svga', [SvgaToolController::class, 'form'])->name('svga.form');
Route::post('/svga', [SvgaToolController::class, 'convert'])->name('svga.convert');
