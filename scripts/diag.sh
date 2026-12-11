#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== migrate ==="
docker exec "$C" sh -c 'php artisan migrate --force 2>&1 | tail -12'
echo "=== kolom vip_wares ==="
docker exec "$C" sh -c 'php -r "require \"/app/vendor/autoload.php\"; \$a=require \"/app/bootstrap/app.php\"; \$a->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap(); echo implode(\",\", Schema::getColumnListing(\"vip_wares\")).PHP_EOL;" 2>&1 | tail -2'
echo "=== api vip ==="
docker exec "$C" sh -c 'cat > /tmp/wm.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
$tok = $u->createToken("diag")->plainTextToken;
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
$req = Illuminate\Http\Request::create("/api/v2/vip", "GET", [], [], [], ["HTTP_ACCEPT" => "application/json", "HTTP_AUTHORIZATION" => "Bearer ".$tok]);
$res = $kernel->handle($req);
$j = json_decode((string) $res->getContent(), true);
echo "api vip -> HTTP ".$res->getStatusCode()." | level: ".count($j["data"]["levels"] ?? [])." | wares_by_level kunci: ".implode(",", array_keys($j["data"]["wares_by_level"] ?? [])).PHP_EOL;
P
php /tmp/wm.php 2>&1 | tail -3'
echo "DIAG_SELESAI"
