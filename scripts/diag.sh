#!/usr/bin/env bash
# Baca-saja: kenapa module VIP tidak menjawab.
set -u
C=$(docker ps --format '{{.Names}}' | grep -E 'appgo.*app' | grep -v caddy | grep -v jobs | head -1)
echo "container: $C"
echo "=== module:list (vip) ==="
docker exec "$C" sh -c 'php artisan module:list 2>&1 | grep -i vip'
echo "=== migrasi vip ==="
docker exec "$C" sh -c 'php artisan migrate:status 2>&1 | grep -i vip'
echo "=== tabel vip di mysql ==="
docker exec "$C" sh -c 'php artisan tinker --execute="foreach([\"vip_levels\",\"user_vips\"] as \$t){ echo \$t.\": \".(Schema::hasTable(\$t)?\"ada\":\"TIDAK ADA\").PHP_EOL; }" 2>&1 | tail -5'
echo "=== route vip ==="
docker exec "$C" sh -c 'php artisan route:list 2>&1 | grep -i vip | head -10'
echo "=== panggil dari dalam container ==="
docker exec "$C" sh -c 'curl -s -o /tmp/vip.out -w "api/v2/vip -> %{http_code}\n" --max-time 20 http://127.0.0.1/api/v2/vip; head -c 200 /tmp/vip.out; echo; curl -s -o /tmp/vipa.out -w "admin/vip-levels -> %{http_code}\n" --max-time 20 http://127.0.0.1/admin/vip-levels'
echo "=== log container (vip/fatal) ==="
docker logs "$C" --tail 400 2>&1 | grep -iE "vip|fatal|uncaught|exception" | tail -15
echo "=== log terakhir ==="
docker logs "$C" --tail 15 2>&1
echo "DIAG_SELESAI"
