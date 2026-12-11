#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== error 20 terakhir (jam:pesan) ==="
docker exec "$C" sh -c 'f=storage/logs/laravel-$(date +%Y-%m-%d).log; grep -h "production.ERROR" "$f" 2>/dev/null | tail -4 | cut -c1-190'
echo "=== /api/rooms ==="
docker exec "$C" sh -c 'cat > /tmp/wq.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::find(1);
$t = $u->createToken("diag")->plainTextToken;
$k = $app->make(Illuminate\Contracts\Http\Kernel::class);
$r = Illuminate\Http\Request::create("/api/rooms?page=1&filter=all","GET");
$r->headers->set("Authorization","Bearer ".$t);
$r->headers->set("Accept","application/json");
$res = $k->handle($r);
echo $res->getStatusCode()." | ".substr($res->getContent(),0,200).PHP_EOL;
P
php /tmp/wq.php'
echo "DIAG_SELESAI"
