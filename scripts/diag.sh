#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wn.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
echo "level: ".DB::table("f_vip__levels")->count()." | ware: ".DB::table("f_vip__wares")->count()." | privilege: ".DB::table("f_vip__privileges")->count().PHP_EOL;
$u = App\Models\User::query()->orderBy("id")->first();
$tok = $u->createToken("diag")->plainTextToken;
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
$req = Illuminate\Http\Request::create("/api/v1/vip/", "GET", [], [], [], ["HTTP_ACCEPT" => "application/json", "HTTP_AUTHORIZATION" => "Bearer ".$tok]);
$res = $kernel->handle($req);
$j = json_decode((string) $res->getContent(), true);
$levels = $j["data"]["levels"] ?? [];
echo "api vip -> HTTP ".$res->getStatusCode()." | level terkirim: ".count($levels).PHP_EOL;
if ($levels) { $l = $levels[0]; echo "contoh: VIP ".$l["level"]." ".$l["name"]." harga ".$l["price"]." identity ".count($l["identity"] ?? [])." assets ".count($l["assets"] ?? [])." privilege ".count($l["privileges"] ?? []).PHP_EOL; }
P
php /tmp/wn.php 2>&1 | tail -4'
echo "=== rute panel ==="
docker exec "$C" sh -c 'php artisan route:list --path=vip 2>/dev/null | grep -E "admin/vip-(levels|wares|privileges|settings|dedicate)" | head -6'
echo "DIAG_SELESAI"
