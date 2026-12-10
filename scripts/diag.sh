#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'php artisan route:list --path=api 2>/dev/null | grep -iE "v2|party|voice|live" | head -14'
docker exec "$C" sh -c 'cat > /tmp/w4.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
foreach (["rooms","voice_rooms","users"] as $t) {
  echo str_pad($t,14).": ".(Schema::hasTable($t) ? DB::table($t)->count()." baris" : "tabel tidak ada").PHP_EOL;
}
P
php /tmp/w4.php 2>&1 | tail -4'
echo "=== 6 baris log terakhir ==="
docker exec "$C" sh -c 'tail -n 6 storage/logs/laravel.log 2>/dev/null | cut -c1-200'
echo "DIAG_SELESAI"
