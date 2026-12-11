#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
T=$(docker exec "$C" sh -c 'cat /tmp/tok.txt 2>/dev/null')
echo "=== badges/identity ==="
docker exec "$C" sh -c "curl -s -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer $T' -H 'Accept: application/json' 'http://127.0.0.1:8000/api/v2/badges/identity?ids=1'"
echo
docker exec "$C" sh -c "curl -s -H 'Authorization: Bearer $T' -H 'Accept: application/json' 'http://127.0.0.1:8000/api/v2/badges/identity?ids=1' | head -c 300"
echo
echo "=== rute panel vip (jumlah) ==="
docker exec "$C" sh -c 'php artisan route:list --path=admin 2>/dev/null | grep -c "vip-"'
echo "DIAG_SELESAI"
