#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/w6.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
Laravel\Sanctum\Sanctum::actingAs($u, ["*"]);
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
foreach (["/api/rooms?page=1&filter=all", "/api/v2/badges"] as $uri) {
  try {
    $req = Illuminate\Http\Request::create($uri, "GET", [], [], [], ["HTTP_ACCEPT" => "application/json"]);
    $res = $kernel->handle($req);
    echo $uri." -> HTTP ".$res->getStatusCode()." | ".substr((string) $res->getContent(), 0, 220).PHP_EOL;
  } catch (Throwable $e) {
    echo $uri." -> GAGAL ".get_class($e).": ".substr($e->getMessage(), 0, 160).PHP_EOL;
  }
}
P
php /tmp/w6.php 2>&1 | tail -6'
echo "DIAG_SELESAI"
