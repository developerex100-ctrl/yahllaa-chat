#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
docker exec "$C" sh -c 'php -r "\$s=json_decode(file_get_contents(\"/app/storage/app/modules_statuses.json\"),true); echo implode(\", \", array_slice(array_keys((array)\$s),0,40));" 2>&1 | head -3'
T=$(docker exec "$C" sh -c 'cat /tmp/tok.txt 2>/dev/null')
echo "=== GET /api/rooms dengan header ==="
docker exec "$C" sh -c "curl -s -i -m 20 -H 'Authorization: Bearer $T' -H 'Accept: application/json' 'http://127.0.0.1/api/rooms?page=1&filter=all' | head -12"
echo "=== log 3 baris terakhir ==="
docker exec "$C" sh -c 'tail -n 3 storage/logs/laravel.log 2>/dev/null | cut -c1-260'
echo "DIAG_SELESAI"
