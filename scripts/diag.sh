#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wd.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
$tok = $u->createToken("diag")->plainTextToken;
$kernel = $app->make(Illuminate\Contracts\Http\Kernel::class);
$req = Illuminate\Http\Request::create("/api/rooms?page=1&filter=all", "GET", [], [], [], [
  "HTTP_ACCEPT" => "application/json",
  "HTTP_AUTHORIZATION" => "Bearer ".$tok,
]);
$res = $kernel->handle($req);
echo "GET /api/rooms -> HTTP ".$res->getStatusCode().PHP_EOL;
echo "isi: ".substr((string) $res->getContent(), 0, 320).PHP_EOL;
echo "kolom rooms: ".implode(",", Schema::getColumnListing("rooms")).PHP_EOL;
P
php /tmp/wd.php 2>&1 | tail -8'
echo "DIAG_SELESAI"
