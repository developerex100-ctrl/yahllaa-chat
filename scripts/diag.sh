#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/we.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$loaded = array_filter(array_keys($app->getLoadedProviders()), fn ($p) => str_contains($p, "VoiceRooms"));
echo "provider VoiceRooms termuat: ".($loaded ? implode(",", $loaded) : "TIDAK").PHP_EOL;
echo "routesAreCached: ".var_export($app->routesAreCached(), true).PHP_EOL;
echo "berkas cache rute: ".implode(",", array_map("basename", glob("/app/bootstrap/cache/routes-*.php") ?: [])).PHP_EOL;
$all = app("router")->getRoutes();
$n = 0; $has = [];
foreach ($all as $r) { $n++; if (str_contains($r->uri(), "rooms") || str_contains($r->uri(), "check-room")) { $has[] = implode("|", $r->methods())." ".$r->uri(); } }
echo "total rute: ".$n.PHP_EOL;
echo "rute rooms: ".implode(" ;; ", array_slice($has, 0, 6)).PHP_EOL;
P
php /tmp/we.php 2>&1 | tail -6'
echo "DIAG_SELESAI"
