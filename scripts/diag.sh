#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
docker exec "$C" sh -c 'cat > /tmp/oc.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$f = (new ReflectionClass(Modules\Mall\Services\EloquentWareCatalog::class))->getFileName();
echo "file kelas: ".$f.PHP_EOL;
echo "opcache.enable=".ini_get("opcache.enable")." enable_cli=".ini_get("opcache.enable_cli")." validate=".ini_get("opcache.validate_timestamps").PHP_EOL;
P
php /tmp/oc.php 2>&1 | tail -3'
docker exec "$C" sh -c 'php -r "var_dump(function_exists(\"opcache_reset\") ? opcache_reset() : \"no opcache\");" 2>&1 | tail -2'
docker exec "$C" sh -c 'php artisan octane:reload >/dev/null 2>&1; echo reload-ok'
docker exec "$C" sh -c 'cat > /tmp/st3.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$cat = app(Modules\Mall\Contracts\WareCatalog::class);
$q = $cat->onSale(4);
echo "sql: ".$q->toSql().PHP_EOL;
echo "id tampil: ".json_encode($q->pluck("id")->all()).PHP_EOL;
echo "#2 bisa dibeli: ".($cat->forSale(2) ? "ya" : "tidak").PHP_EOL;
P
php /tmp/st3.php 2>&1 | cut -c1-260 | tail -4'
echo "DIAG_SELESAI"
