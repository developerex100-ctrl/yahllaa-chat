<?php

/*
 * Tulasi (grlive.in) — penyedia game pihak ketiga dengan API merchant sendiri.
 * Kunci tidak disimpan di database: dua berkas PEM di storage/app/tulasi/.
 */
return [
    'merchant_id' => env('TULASI_MERCHANT_ID', '1000002'),
    'private_key_path' => env('TULASI_PRIVATE_KEY_PATH', storage_path('app/tulasi/merchant_private.pem')),
    'public_key_path' => env('TULASI_PUBLIC_KEY_PATH', storage_path('app/tulasi/platform_public.pem')),
    'game_type' => 3,
];
