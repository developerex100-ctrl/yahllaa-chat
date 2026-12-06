<?php

/*
 * Wires the lucky gift into a running server without copying whole files over the ones already
 * there: appends the route file to routes/api.php and the listener to EventServiceProvider, each
 * only when it is missing, so running it twice changes nothing.
 *
 * Run inside the container: php /tmp/lucky/install-lucky.php
 */

$root = getenv('APP_ROOT') ?: '/app';
$done = 0;

$api = $root . '/routes/api.php';
if (is_file($api)) {
    $text = file_get_contents($api);
    if (! str_contains($text, 'lucky.php')) {
        $text = str_replace(
            "require __DIR__ . '/qris.php';",
            "require __DIR__ . '/qris.php';\nrequire __DIR__ . '/lucky.php';",
            $text
        );
        file_put_contents($api, $text);
        echo "routes/api.php: rute lucky dimuat\n";
        $done++;
    } else {
        echo "routes/api.php: sudah ada\n";
    }
} else {
    echo "routes/api.php: TIDAK DITEMUKAN\n";
}

$provider = $root . '/app/Providers/EventServiceProvider.php';
if (is_file($provider)) {
    $text = file_get_contents($provider);
    if (! str_contains($text, 'SettleLuckyGift')) {
        $needle = '\\App\\Events\\UserBanChanged::class => [';
        $position = strpos($text, $needle);
        if ($position === false) {
            echo "EventServiceProvider: jangkar tidak ditemukan, lewati\n";
        } else {
            $insert = "\\Modules\\Gifts\\Events\\GiftSent::class => [\n            \\App\\Listeners\\SettleLuckyGift::class,\n        ],\n        ";
            $text = substr($text, 0, $position) . $insert . substr($text, $position);
            file_put_contents($provider, $text);
            echo "EventServiceProvider: listener terdaftar\n";
            $done++;
        }
    } else {
        echo "EventServiceProvider: sudah ada\n";
    }
} else {
    echo "EventServiceProvider: TIDAK DITEMUKAN\n";
}

echo $done > 0 ? "selesai\n" : "tidak ada yang berubah\n";
