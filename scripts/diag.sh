#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'cat > /tmp/wq.php <<"P"
<?php
require "/app/vendor/autoload.php";
$app = require "/app/bootstrap/app.php";
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$u = App\Models\User::query()->orderBy("id")->first();
$t = $u->createToken("diag-identity")->plainTextToken;
file_put_contents("/tmp/tok2.txt", $t);
echo "user ".$u->id.PHP_EOL;
P
php /tmp/wq.php'
T=$(docker exec "$C" sh -c 'cat /tmp/tok2.txt')
echo "=== identity ids=1 ==="
docker exec "$C" sh -c "curl -s -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer $T' -H 'Accept: application/json' 'http://127.0.0.1:8000/api/v2/badges/identity?ids=1'"
echo
docker exec "$C" sh -c "curl -s -H 'Authorization: Bearer $T' -H 'Accept: application/json' 'http://127.0.0.1:8000/api/v2/badges/identity?ids=1' | head -c 260"
echo
echo "DIAG_SELESAI"
