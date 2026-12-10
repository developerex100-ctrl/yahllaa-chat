#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/w5.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
$tok = $u->createToken("diag")->plainTextToken;
file_put_contents("/tmp/tok.txt", $tok);
echo "user: ".$u->id." token dibuat".PHP_EOL;
$st = json_decode(file_get_contents("/app/storage/app/modules_statuses.json") ?? "[]", true);
echo "voice_rooms: ".($st["voice_rooms"] ?? "tidak ada").PHP_EOL;
P
php /tmp/w5.php 2>&1 | tail -3'
T=$(docker exec "$C" sh -c 'cat /tmp/tok.txt')
echo "=== GET /api/rooms ==="
docker exec "$C" sh -c "curl -s -m 15 -H 'Authorization: Bearer $T' -H 'Accept: application/json' 'http://127.0.0.1/api/rooms?page=1&filter=all' | head -c 400; echo"
echo "DIAG_SELESAI"
