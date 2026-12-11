#!/usr/bin/env bash
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== cache bootstrap ==="
docker exec "$C" sh -c 'ls -1 bootstrap/cache | head -8'
echo "=== prefix panel ==="
docker exec "$C" sh -c 'php artisan tinker --execute="echo config(\"admin.route.prefix\");" 2>/dev/null | tail -2'
echo "=== rute admin vip di worker http ==="
docker exec "$C" sh -c 'php artisan route:list --path=admin/vip-levels 2>/dev/null | tail -3'
echo "=== uji internal 127.0.0.1:8000 ==="
docker exec "$C" sh -c 'curl -s -o /dev/null -w "%{http_code}\n" -m 5 http://127.0.0.1:8000/admin/vip-levels || echo gagal'
docker exec "$C" sh -c 'curl -s -o /dev/null -w "%{http_code}\n" -m 5 http://127.0.0.1:8000/admin/badges || echo gagal'
echo "DIAG_SELESAI"
