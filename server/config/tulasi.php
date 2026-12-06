<?php

/*
 * Tulasi (grlive.in) — penyedia game pihak ketiga dengan API merchant sendiri.
 * Kunci tidak disimpan di database: dua berkas PEM di storage/app/tulasi/.
 * merchant_id 1000002 dan node Singapura diambil dari dashboard merchant.
 */
return [
    'merchant_id' => env('TULASI_MERCHANT_ID', '1000002'),
    'game_domain' => env('TULASI_GAME_DOMAIN', 'https://gamesp.tulasigame.com'),
    'private_key_path' => env('TULASI_PRIVATE_KEY_PATH', storage_path('app/tulasi/merchant_private.pem')),
    'public_key_path' => env('TULASI_PUBLIC_KEY_PATH', storage_path('app/tulasi/platform_public.pem')),
    'game_type' => 3,
];
